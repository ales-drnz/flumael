part of 'metadata_extractor.dart';

// ─── MP3 (ID3v2) ──────────────────────────────────────────────────────────

Future<bool> _isId3(_Reader read, int fileSize) async {
  if (fileSize < 10) return false;
  final h = await read(0, 3);
  return h.length == 3 && h[0] == 0x49 && h[1] == 0x44 && h[2] == 0x33;
}

/// `.aac` is either an MP4 container (Jellyfin) or raw ADTS (a Plex
/// transcode, a ripped stream), and ADTS carries its tags as a leading
/// ID3v2 block. ADTS has no length header, so there is no duration.
Future<AudioMetadata> _extractAac(_Reader read, int fileSize) async {
  if (!await _isId3(read, fileSize)) return _extractM4a(read, fileSize);
  final header = await read(0, 10);
  final tagSize = _readSynchsafe(header, 6);
  if (tagSize <= 0 || tagSize + 10 > fileSize) return const AudioMetadata();
  final readSize = tagSize > 524288 ? 524288 : tagSize;
  final meta = _parseId3v2(await read(10, readSize), header[3], header[5]);

  int? sampleRate, channels;
  final frameOffset = 10 + tagSize;
  if (frameOffset + 7 <= fileSize) {
    final h = await read(frameOffset, 7);
    // ADTS syncword 0xFFF, layer 00.
    if (h.length == 7 && h[0] == 0xFF && (h[1] & 0xF6) == 0xF0) {
      const rates = [
        96000, 88200, 64000, 48000, 44100, 32000, 24000, //
        22050, 16000, 12000, 11025, 8000, 7350,
      ];
      final srIndex = (h[2] >> 2) & 0x0F;
      if (srIndex < rates.length) sampleRate = rates[srIndex];
      final channelConfig = ((h[2] & 0x01) << 2) | (h[3] >> 6);
      if (channelConfig > 0) {
        channels = channelConfig == 7 ? 8 : channelConfig;
      }
    }
  }
  return meta.withStream(sampleRate: sampleRate, channels: channels);
}

Future<AudioMetadata> _extractMp3(_Reader read, int fileSize) async {
  if (fileSize < 4) return const AudioMetadata();
  final header = await read(0, fileSize < 10 ? fileSize : 10);

  var meta = const AudioMetadata();
  var frameOffset = 0;
  if (header.length == 10 &&
      header[0] == 0x49 &&
      header[1] == 0x44 &&
      header[2] == 0x33) {
    final majorVersion = header[3];
    final tagSize = _readSynchsafe(header, 6);
    if (tagSize <= 0 || tagSize + 10 > fileSize) return const AudioMetadata();

    // Cap at 512KB — text frames (incl. lyrics) are virtually always within
    // this range even with large APIC artwork.
    final readSize = tagSize > 524288 ? 524288 : tagSize;
    meta = _parseId3v2(await read(10, readSize), majorVersion, header[5]);

    // Audio starts after the full tag (not after readSize), and after the
    // v2.4 footer when the header says there is one.
    final hasFooter = majorVersion == 4 && (header[5] & 0x10) != 0;
    frameOffset = 10 + tagSize + (hasFooter ? 10 : 0);
  }

  final stream = await _readMp3Stream(read, frameOffset, fileSize);
  if (stream == null) return meta;
  return meta.withStream(
    durationMs: stream.durationMs,
    sampleRate: stream.sampleRate,
    channels: stream.channels,
    bitrate: stream.bitrate,
  );
}

/// One MPEG audio frame header, decoded.
typedef _Mp3Frame = ({
  int versionBits,
  int sampleRate,
  int channels,
  int bitrate, // bits/s; 0 for free format
  int frameLength, // bytes, header included; 0 when unknown (free format)
  int samplesPerFrame,
});

/// The stream's values: sample rate and channels from the first frame, the
/// duration and the bitrate from the best source the file offers.
///
/// - **Xing** (a VBR file, written by LAME and most encoders) or **VBRI**
///   (Fraunhofer): the frame count gives the exact duration, and the byte
///   count over it the *average* bitrate. The header frame is not audio, so
///   its length is left out of the bytes.
/// - **Info** (LAME's CBR spelling of the same header): the exact duration
///   from the frame count, and the bitrate of the first *audio* frame — the
///   Info frame itself may be written at another bitrate than the stream
///   (LAME needs room for its tag).
/// - **Neither** (CBR without a header): the first frame's bitrate, and a
///   duration estimated from the file size.
Future<({int sampleRate, int channels, int bitrate, int? durationMs})?>
_readMp3Stream(_Reader read, int offset, int fileSize) async {
  if (offset + 4 > fileSize) return null;
  final available = fileSize - offset;
  // Header + side info + the Xing/VBRI fields fit in 64 bytes.
  final head = await read(offset, available < 64 ? available : 64);
  final first = _parseMp3FrameHeader(head);
  if (first == null) return null;

  int? durationOf(int frames) => frames > 0
      ? frames * first.samplesPerFrame * 1000 ~/ first.sampleRate
      : null;

  // The average over [frames]: the stream's bytes, the header frame left out.
  int? averageOf(int frames, int? bytes) {
    if (frames <= 0) return null;
    final audioBytes = bytes != null && bytes > first.frameLength
        ? bytes - first.frameLength
        : fileSize - offset - first.frameLength;
    if (audioBytes <= 0) return null;
    return audioBytes *
        8 *
        first.sampleRate ~/
        (frames * first.samplesPerFrame);
  }

  int? estimateOf(int bitrate) =>
      bitrate > 0 ? (fileSize - offset) * 8 * 1000 ~/ bitrate : null;

  final vbr = _readMp3VbrHeader(head, first);
  if (vbr == null) {
    if (first.bitrate <= 0) return null;
    return (
      sampleRate: first.sampleRate,
      channels: first.channels,
      bitrate: first.bitrate,
      durationMs: estimateOf(first.bitrate),
    );
  }

  if (vbr.isInfo) {
    // CBR: the next frame's bitrate is the stream's.
    var bitrate = first.bitrate;
    final next = offset + first.frameLength;
    if (first.frameLength > 0 && next + 4 <= fileSize) {
      final audio = _parseMp3FrameHeader(await read(next, 4));
      if (audio != null && audio.bitrate > 0) bitrate = audio.bitrate;
    }
    if (bitrate <= 0) return null;
    return (
      sampleRate: first.sampleRate,
      channels: first.channels,
      bitrate: bitrate,
      durationMs: durationOf(vbr.frames ?? 0) ?? estimateOf(bitrate),
    );
  }

  final frames = vbr.frames ?? 0;
  final bitrate = averageOf(frames, vbr.bytes) ?? first.bitrate;
  if (bitrate <= 0) return null;
  return (
    sampleRate: first.sampleRate,
    channels: first.channels,
    bitrate: bitrate,
    durationMs: durationOf(frames) ?? estimateOf(bitrate),
  );
}

/// The Xing / Info header (after the side info) or the VBRI header (32 bytes
/// after the frame header) of the first frame, when there is one.
({bool isInfo, int? frames, int? bytes})? _readMp3VbrHeader(
  Uint8List head,
  _Mp3Frame frame,
) {
  String magicAt(int at) =>
      at + 4 <= head.length ? String.fromCharCodes(head, at, at + 4) : '';

  final mono = frame.channels == 1;
  final sideInfo = frame.versionBits == 3 ? (mono ? 17 : 32) : (mono ? 9 : 17);
  final xing = 4 + sideInfo;
  final magic = magicAt(xing);
  if (magic == 'Xing' || magic == 'Info') {
    if (xing + 8 > head.length) return null;
    final flags = readUint32(head, xing + 4);
    var at = xing + 8;
    int? frames, bytes;
    if (flags & 0x01 != 0 && at + 4 <= head.length) {
      frames = readUint32(head, at);
      at += 4;
    }
    if (flags & 0x02 != 0 && at + 4 <= head.length) {
      bytes = readUint32(head, at);
    }
    return (isInfo: magic == 'Info', frames: frames, bytes: bytes);
  }

  // VBRI: magic, version (2), delay (2), quality (2), bytes (4), frames (4).
  const vbri = 4 + 32;
  if (magicAt(vbri) == 'VBRI' && vbri + 18 <= head.length) {
    return (
      isInfo: false,
      frames: readUint32(head, vbri + 14),
      bytes: readUint32(head, vbri + 10),
    );
  }
  return null;
}

_Mp3Frame? _parseMp3FrameHeader(Uint8List h) {
  if (h.length < 4) return null;
  if (h[0] != 0xFF || (h[1] & 0xE0) != 0xE0) return null;

  final versionBits = (h[1] >> 3) & 0x03; // 3 MPEG1, 2 MPEG2, 0 MPEG2.5
  final layerBits = (h[1] >> 1) & 0x03; // 3 Layer I, 2 II, 1 III
  final bitrateIndex = (h[2] >> 4) & 0x0F;
  final srIndex = (h[2] >> 2) & 0x03;
  final padding = (h[2] >> 1) & 0x01;
  final channelMode = (h[3] >> 6) & 0x03;

  if (versionBits == 1 || layerBits == 0) return null; // reserved
  if (bitrateIndex == 0x0F || srIndex == 0x03) return null;

  const bitrateTable = <int, List<List<int>>>{
    3: [
      // MPEG1: [LayerI, LayerII, LayerIII]
      [0, 32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448],
      [0, 32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384],
      [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320],
    ],
    2: [
      // MPEG2/2.5: [LayerI, LayerII/III]
      [0, 32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256],
      [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160],
    ],
  };

  const sampleRateTable = <int, List<int>>{
    3: [44100, 48000, 32000],
    2: [22050, 24000, 16000],
    0: [11025, 12000, 8000],
  };

  final sampleRate = sampleRateTable[versionBits]![srIndex];
  final layer = 4 - layerBits;
  final mpeg1 = versionBits == 3;
  final bitrate = mpeg1
      ? bitrateTable[3]![layer - 1][bitrateIndex] * 1000
      : bitrateTable[2]![layer == 1 ? 0 : 1][bitrateIndex] * 1000;

  final samplesPerFrame = switch (layer) {
    1 => 384,
    2 => 1152,
    _ => mpeg1 ? 1152 : 576,
  };
  final frameLength = bitrate == 0
      ? 0
      : layer == 1
      ? (12 * bitrate ~/ sampleRate + padding) * 4
      : samplesPerFrame ~/ 8 * bitrate ~/ sampleRate + padding;

  return (
    versionBits: versionBits,
    sampleRate: sampleRate,
    channels: channelMode == 3 ? 1 : 2,
    bitrate: bitrate,
    frameLength: frameLength,
    samplesPerFrame: samplesPerFrame,
  );
}

/// Parse ID3v2 tag data into metadata fields.
AudioMetadata _parseId3v2(Uint8List data, int version, int flags) {
  String? title, artist, albumArtist, album, genre, yearStr, lyrics, composer;
  int? trackNumber, discNumber;
  var compilation = false;

  for (final (frameId, frameData) in id3Frames(
    data,
    version: version,
    flags: flags,
  )) {
    switch (frameId) {
      case 'TIT2' || 'TT2':
        title = _decodeId3String(frameData);
      case 'TPE1' || 'TP1':
        artist = _decodeId3String(frameData);
      case 'TPE2' || 'TP2':
        albumArtist = _decodeId3String(frameData);
      case 'TALB' || 'TAL':
        album = _decodeId3String(frameData);
      case 'TCOM' || 'TCM':
        composer = _decodeId3String(frameData);
      case 'TCON' || 'TCO':
        genre = _decodeId3String(frameData);
        if (genre != null) genre = _cleanId3Genre(genre);
      case 'TDRC' || 'TYER' || 'TYE':
        yearStr = _decodeId3String(frameData);
      case 'TRCK' || 'TRK':
        final s = _decodeId3String(frameData);
        if (s != null) trackNumber = _parseTrackDisc(s);
      case 'TPOS' || 'TPA':
        final s = _decodeId3String(frameData);
        if (s != null) discNumber = _parseTrackDisc(s);
      case 'TCMP' || 'TCP':
        compilation = _saysYes(_decodeId3String(frameData));
      case 'USLT' || 'ULT':
        lyrics = _decodeUsltFrame(frameData);
    }
  }

  return AudioMetadata(
    title: title,
    artist: artist,
    albumArtist: albumArtist,
    album: album,
    genre: genre,
    year: yearStr != null ? _parseYear(yearStr) : null,
    releaseDate: _parseDate(yearStr),
    composer: composer,
    trackNumber: trackNumber,
    discNumber: discNumber,
    lyrics: lyrics,
    compilation: compilation,
  );
}

/// MP3 lyrics-only: scan ID3v2 for USLT/ULT.
Future<String?> _extractMp3Lyrics(_Reader read, int fileSize) async {
  if (fileSize < 10) return null;
  final header = await read(0, 10);
  if (header[0] != 0x49 || header[1] != 0x44 || header[2] != 0x33) {
    return null;
  }

  final majorVersion = header[3];
  final tagSize = _readSynchsafe(header, 6);
  if (tagSize <= 0 || tagSize + 10 > fileSize) return null;

  final tagData = await read(10, tagSize);
  for (final (id, data) in id3Frames(
    tagData,
    version: majorVersion,
    flags: header[5],
  )) {
    if (id == 'USLT' || id == 'ULT') return _decodeUsltFrame(data);
  }
  return null;
}

/// Decode an ID3v2 USLT/ULT frame.
String? _decodeUsltFrame(Uint8List data) {
  if (data.length < 5) return null;
  final encoding = data[0];
  int offset = 4; // skip encoding + 3-byte language

  // Skip null-terminated content descriptor
  if (encoding == 1 || encoding == 2) {
    while (offset + 1 < data.length) {
      if (data[offset] == 0x00 && data[offset + 1] == 0x00) {
        offset += 2;
        break;
      }
      offset += 2;
    }
  } else {
    while (offset < data.length) {
      if (data[offset] == 0x00) {
        offset += 1;
        break;
      }
      offset++;
    }
  }

  if (offset >= data.length) return null;
  return _trimNulls(_decodeByEncoding(data.sublist(offset), encoding));
}

/// Decode an ID3v2 text frame (first byte = encoding).
String? _decodeId3String(Uint8List data) {
  if (data.isEmpty) return null;
  return _trimNulls(_decodeByEncoding(data.sublist(1), data[0]));
}

String _decodeByEncoding(Uint8List payload, int encoding) {
  if (payload.isEmpty) return '';
  return switch (encoding) {
    0 => _decodeId3Latin1(payload),
    1 => _decodeUtf16(payload),
    2 => _decodeUtf16BE(payload),
    _ => utf8.decode(payload, allowMalformed: true),
  };
}

/// Encoding byte 0 says ISO-8859-1, but many taggers (and most tools that
/// "just write bytes") put UTF-8 there: read strictly as latin1, "è" comes
/// out as "Ã¨". The bytes are taken as UTF-8 when they are valid UTF-8 *and*
/// hold at least one byte ≥ 0x80 — which in valid UTF-8 is always part of a
/// multi-byte sequence. Plain ASCII decodes the same either way, and real
/// latin1 text with accents is almost never valid UTF-8 (an accented letter
/// followed by a non-continuation byte breaks it), so it stays latin1. The
/// one text this misreads is latin1 that happens to spell valid UTF-8 —
/// "Ã©" — which is the mojibake the rule exists to undo.
String _decodeId3Latin1(Uint8List payload) {
  if (payload.any((b) => b >= 0x80)) {
    try {
      return utf8.decode(payload);
    } on FormatException {
      // Not UTF-8: it is what the encoding byte says.
    }
  }
  return latin1.decode(payload);
}

String? _trimNulls(String s) {
  final nullIdx = s.indexOf('\x00');
  final result = (nullIdx >= 0 ? s.substring(0, nullIdx) : s).trim();
  return result.isEmpty ? null : result;
}

String _decodeUtf16(Uint8List data) {
  if (data.length < 2) return '';
  final isLE = ((data[0] << 8) | data[1]) == 0xFFFE;
  return isLE
      ? _decodeUtf16LE(data.sublist(2))
      : _decodeUtf16BE(data.sublist(2));
}

String _decodeUtf16BE(Uint8List data) {
  final buf = StringBuffer();
  for (var i = 0; i + 1 < data.length; i += 2) {
    final c = (data[i] << 8) | data[i + 1];
    if (c == 0) break;
    buf.writeCharCode(c);
  }
  return buf.toString();
}

String _decodeUtf16LE(Uint8List data) {
  final buf = StringBuffer();
  for (var i = 0; i + 1 < data.length; i += 2) {
    final c = data[i] | (data[i + 1] << 8);
    if (c == 0) break;
    buf.writeCharCode(c);
  }
  return buf.toString();
}

/// Parse "3/16" or "3" into 3.
int? _parseTrackDisc(String s) {
  final slash = s.indexOf('/');
  return int.tryParse((slash >= 0 ? s.substring(0, slash) : s).trim());
}

/// A genre as its name: "(17)" and "17" are ID3v1's number for Rock, and in
/// "(17)Hard Rock" the words are the finer of the two.
String _cleanId3Genre(String genre) {
  final match = RegExp(r'^\((\d+)\)(.*)$').firstMatch(genre);
  final words = match?.group(2)!.trim() ?? '';
  if (words.isNotEmpty) return _cleanId3Genre(words);
  final number = int.tryParse(match?.group(1) ?? genre);
  return number != null && number >= 0 && number < _id3Genres.length
      ? _id3Genres[number]
      : genre;
}

/// ID3v1's genres and the players' additions to them, by number.
const _id3Genres = [
  'Blues',
  'Classic Rock',
  'Country',
  'Dance',
  'Disco',
  'Funk',
  'Grunge',
  'Hip-Hop',
  'Jazz',
  'Metal',
  'New Age',
  'Oldies',
  'Other',
  'Pop',
  'R&B',
  'Rap',
  'Reggae',
  'Rock',
  'Techno',
  'Industrial',
  'Alternative',
  'Ska',
  'Death Metal',
  'Pranks',
  'Soundtrack',
  'Euro-Techno',
  'Ambient',
  'Trip-Hop',
  'Vocal',
  'Jazz+Funk',
  'Fusion',
  'Trance',
  'Classical',
  'Instrumental',
  'Acid',
  'House',
  'Game',
  'Sound Clip',
  'Gospel',
  'Noise',
  'AlternRock',
  'Bass',
  'Soul',
  'Punk',
  'Space',
  'Meditative',
  'Instrumental Pop',
  'Instrumental Rock',
  'Ethnic',
  'Gothic',
  'Darkwave',
  'Techno-Industrial',
  'Electronic',
  'Pop-Folk',
  'Eurodance',
  'Dream',
  'Southern Rock',
  'Comedy',
  'Cult',
  'Gangsta',
  'Top 40',
  'Christian Rap',
  'Pop/Funk',
  'Jungle',
  'Native American',
  'Cabaret',
  'New Wave',
  'Psychedelic',
  'Rave',
  'Showtunes',
  'Trailer',
  'Lo-Fi',
  'Tribal',
  'Acid Punk',
  'Acid Jazz',
  'Polka',
  'Retro',
  'Musical',
  'Rock & Roll',
  'Hard Rock',
  'Folk',
  'Folk-Rock',
  'National Folk',
  'Swing',
  'Fast Fusion',
  'Bebop',
  'Latin',
  'Revival',
  'Celtic',
  'Bluegrass',
  'Avantgarde',
  'Gothic Rock',
  'Progressive Rock',
  'Psychedelic Rock',
  'Symphonic Rock',
  'Slow Rock',
  'Big Band',
  'Chorus',
  'Easy Listening',
  'Acoustic',
  'Humour',
  'Speech',
  'Chanson',
  'Opera',
  'Chamber Music',
  'Sonata',
  'Symphony',
  'Booty Bass',
  'Primus',
  'Groove',
  'Satire',
  'Slow Jam',
  'Club',
  'Tango',
  'Samba',
  'Folklore',
  'Ballad',
  'Power Ballad',
  'Rhythmic Soul',
  'Freestyle',
  'Duet',
  'Punk Rock',
  'Drum Solo',
  'A Cappella',
  'Euro-House',
  'Dance Hall',
  'Goa',
  'Drum & Bass',
  'Club-House',
  'Hardcore Techno',
  'Terror',
  'Indie',
  'BritPop',
  'Worldbeat',
  'Polsk Punk',
  'Beat',
  'Christian Gangsta Rap',
  'Heavy Metal',
  'Black Metal',
  'Crossover',
  'Contemporary Christian',
  'Christian Rock',
  'Merengue',
  'Salsa',
  'Thrash Metal',
  'Anime',
  'Jpop',
  'Synthpop',
  'Abstract',
  'Art Rock',
  'Baroque',
  'Bhangra',
  'Big Beat',
  'Breakbeat',
  'Chillout',
  'Downtempo',
  'Dub',
  'EBM',
  'Eclectic',
  'Electro',
  'Electroclash',
  'Emo',
  'Experimental',
  'Garage',
  'Global',
  'IDM',
  'Illbient',
  'Industro-Goth',
  'Jam Band',
  'Krautrock',
  'Leftfield',
  'Lounge',
  'Math Rock',
  'New Romantic',
  'Nu-Breakz',
  'Post-Punk',
  'Post-Rock',
  'Psytrance',
  'Shoegaze',
  'Space Rock',
  'Trop Rock',
  'World Music',
  'Neoclassical',
  'Audiobook',
  'Audio Theatre',
  'Neue Deutsche Welle',
  'Podcast',
  'Indie Rock',
  'G-Funk',
  'Dubstep',
  'Garage Rock',
  'Psybient',
];
