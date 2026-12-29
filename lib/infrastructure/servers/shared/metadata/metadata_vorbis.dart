part of 'metadata_extractor.dart';

// ─── FLAC ─────────────────────────────────────────────────────────────────

Future<AudioMetadata> _extractFlac(_Reader read, int fileSize) async {
  int? durationMs, flacSampleRate, flacBitDepth, flacChannels;
  String? title, artist, albumArtist, album, genre, yearStr, lyrics, composer;
  int? trackNumber, discNumber;
  var compilation = false;

  await for (final (:type, :offset, :size) in flacBlocks(read, fileSize)) {
    if (type == 0 && size >= 18) {
      // STREAMINFO
      final stream = _parseStreamInfo(await read(offset, size));
      flacSampleRate = stream.sampleRate;
      flacChannels = stream.channels;
      flacBitDepth = stream.bitDepth;
      durationMs = stream.durationMs;
    } else if (type == 4) {
      // VORBIS_COMMENT
      final blockData = await read(offset, size);
      final v = _resolveVorbisTags(_parseVorbisComment(blockData));
      title = v.title;
      artist = v.artist;
      albumArtist = v.albumArtist;
      album = v.album;
      genre = v.genre;
      yearStr = v.yearStr;
      composer = v.composer;
      trackNumber = v.trackNumber;
      discNumber = v.discNumber;
      lyrics = v.lyrics;
      compilation = v.compilation;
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
    durationMs: durationMs,
    sampleRate: flacSampleRate,
    bitDepth: flacBitDepth,
    channels: flacChannels,
    lyrics: lyrics,
    compilation: compilation,
    bitrate: _computeBitrate(fileSize, durationMs),
  );
}

/// What a STREAMINFO block says, of 18 bytes at least.
({int sampleRate, int channels, int bitDepth, int? durationMs})
_parseStreamInfo(Uint8List info) {
  final sampleRate = (info[10] << 12) | (info[11] << 4) | (info[12] >> 4);
  final samples =
      ((info[13] & 0x0F) << 32) |
      (info[14] << 24) |
      (info[15] << 16) |
      (info[16] << 8) |
      info[17];
  return (
    sampleRate: sampleRate,
    channels: ((info[12] & 0x0E) >> 1) + 1,
    bitDepth: ((info[12] & 0x01) << 4 | (info[13] >> 4)) + 1,
    durationMs: sampleRate > 0 && samples > 0
        ? ((samples / sampleRate) * 1000).round()
        : null,
  );
}

Future<String?> _extractFlacLyrics(_Reader read, int fileSize) async {
  await for (final (:type, :offset, :size) in flacBlocks(read, fileSize)) {
    if (type != 4) continue;
    final tags = _parseVorbisComment(await read(offset, size));
    return tags['LYRICS'] ?? tags['UNSYNCEDLYRICS'];
  }
  return null;
}

// ─── OGG / Opus ──────────────────────────────────────────────────────────

/// 32KB — covers OGG/Opus identification + vorbis comment headers.
const _kInitialRead = 32 * 1024;

/// Find Vorbis ("\x03vorbis") or Opus ("OpusTags") comment header offset.
int _findVorbisCommentStart(Uint8List data) {
  for (var i = 0; i < data.length - 8; i++) {
    // "\x03vorbis"
    if (data[i] == 0x03 &&
        data[i + 1] == 0x76 &&
        data[i + 2] == 0x6F &&
        data[i + 3] == 0x72 &&
        data[i + 4] == 0x62 &&
        data[i + 5] == 0x69 &&
        data[i + 6] == 0x73) {
      return i + 7;
    }
    // "OpusTags"
    if (data[i] == 0x4F &&
        data[i + 1] == 0x70 &&
        data[i + 2] == 0x75 &&
        data[i + 3] == 0x73 &&
        data[i + 4] == 0x54 &&
        data[i + 5] == 0x61 &&
        data[i + 6] == 0x67 &&
        data[i + 7] == 0x73) {
      return i + 8;
    }
  }
  return -1;
}

/// Find Vorbis/Opus identification header → (sampleRate, channels,
/// opusPreSkip). `opusPreSkip` is null for Vorbis.
///
/// An Opus stream's sample rate field is the *source's* rate (44100 for a
/// CD rip), while the stream itself — and every granule
/// position — is always 48 kHz.
(int? sampleRate, int? channels, int? opusPreSkip) _findOggIdHeader(
  Uint8List data,
) {
  for (var i = 0; i < data.length - 16; i++) {
    // "\x01vorbis"
    if (data[i] == 0x01 &&
        data[i + 1] == 0x76 &&
        data[i + 2] == 0x6F &&
        data[i + 3] == 0x72 &&
        data[i + 4] == 0x62 &&
        data[i + 5] == 0x69 &&
        data[i + 6] == 0x73) {
      return (_readUint32LE(data, i + 12), data[i + 11], null);
    }
    // "OpusHead"
    if (data[i] == 0x4F &&
        data[i + 1] == 0x70 &&
        data[i + 2] == 0x75 &&
        data[i + 3] == 0x73 &&
        data[i + 4] == 0x48 &&
        data[i + 5] == 0x65 &&
        data[i + 6] == 0x61 &&
        data[i + 7] == 0x64) {
      return (
        _readUint32LE(data, i + 12),
        data[i + 9],
        data[i + 10] | (data[i + 11] << 8),
      );
    }
  }
  return (null, null, null);
}

/// The identification and comment headers of an Ogg stream, as packets
/// ([readOggHeaderPackets]: the comment packet reassembled across its
/// pages), the comment packet already past its `\x03vorbis` / `OpusTags`
/// signature. A stream that cannot be paged (not Ogg from byte 0, cut
/// short) falls back to scanning the first [_kInitialRead] bytes as they
/// are — which is right only while the comments fit on the first pages.
Future<(Uint8List idHeader, Uint8List comments)?> _oggHeaders(
  _Reader read,
  int fileSize,
) async {
  final packets = await readOggHeaderPackets(read, fileSize);
  if (packets != null) {
    final comments = packets[1];
    // FLAC in Ogg: its own block of comments, behind the block's header.
    if (_oggFlacInfo(packets[0]) != null && comments.length > 4) {
      return (packets[0], Uint8List.sublistView(comments, 4));
    }
    final start = _findVorbisCommentStart(
      Uint8List.sublistView(comments, 0, comments.length.clamp(0, 16)),
    );
    if (start >= 0) {
      return (packets[0], Uint8List.sublistView(comments, start));
    }
  }
  final readSize = fileSize < _kInitialRead ? fileSize : _kInitialRead;
  final data = await read(0, readSize);
  final commentStart = _findVorbisCommentStart(data);
  if (commentStart < 0) return null;
  return (data, data.sublist(commentStart));
}

/// The STREAMINFO of a FLAC stream in Ogg, which its first packet carries
/// after `\x7FFLAC`, a version, a count and `fLaC`; null for another codec.
Uint8List? _oggFlacInfo(Uint8List packet) =>
    packet.length >= 17 + 18 &&
        packet[0] == 0x7F &&
        String.fromCharCodes(packet, 1, 5) == 'FLAC' &&
        String.fromCharCodes(packet, 9, 13) == 'fLaC'
    ? Uint8List.sublistView(packet, 17)
    : null;

Future<AudioMetadata> _extractOgg(_Reader read, int fileSize) async {
  if (fileSize < 58) return const AudioMetadata();

  final headers = await _oggHeaders(read, fileSize);
  if (headers == null) return const AudioMetadata();
  final (idHeader, comments) = headers;

  final v = _resolveVorbisTags(_parseVorbisComment(comments));
  final flac = _oggFlacInfo(idHeader);
  final stream = flac == null ? null : _parseStreamInfo(flac);
  final (oggSampleRate, oggChannels, opusPreSkip) = stream == null
      ? _findOggIdHeader(idHeader)
      : (stream.sampleRate, stream.channels, null);
  // Granule positions count samples at this rate.
  final granuleRate = opusPreSkip != null ? 48000 : oggSampleRate;

  // Duration: granule position from last OGG page
  int? oggDurationMs;
  if (granuleRate != null && granuleRate > 0) {
    final tailSize = fileSize < 16384 ? fileSize : 16384;
    final tail = await read(fileSize - tailSize, tailSize);

    for (var i = tail.length - 14; i >= 0; i--) {
      if (tail[i] == 0x4F &&
          tail[i + 1] == 0x67 &&
          tail[i + 2] == 0x67 &&
          tail[i + 3] == 0x53) {
        final gp =
            _readUint32LE(tail, i + 6) | (_readUint32LE(tail, i + 10) << 32);
        final samples = gp - (opusPreSkip ?? 0);
        if (samples > 0) oggDurationMs = samples * 1000 ~/ granuleRate;
        break;
      }
    }
  }

  return AudioMetadata(
    title: v.title,
    artist: v.artist,
    albumArtist: v.albumArtist,
    album: v.album,
    genre: v.genre,
    year: v.yearStr != null ? _parseYear(v.yearStr!) : null,
    releaseDate: _parseDate(v.yearStr),
    composer: v.composer,
    trackNumber: v.trackNumber,
    discNumber: v.discNumber,
    sampleRate: oggSampleRate,
    channels: oggChannels,
    bitDepth: stream?.bitDepth,
    durationMs: oggDurationMs,
    bitrate: _computeBitrate(fileSize, oggDurationMs),
    lyrics: v.lyrics,
    compilation: v.compilation,
  );
}

Future<String?> _extractOggLyrics(_Reader read, int fileSize) async {
  if (fileSize < 58) return null;
  final headers = await _oggHeaders(read, fileSize);
  if (headers == null) return null;

  final tags = _parseVorbisComment(headers.$2);
  return tags['LYRICS'] ?? tags['UNSYNCEDLYRICS'];
}

// ─── Vorbis Comment parser ────────────────────────────────────────────────

Map<String, String> _parseVorbisComment(Uint8List data) {
  final result = <String, String>{};
  if (data.length < 8) return result;

  try {
    int pos = 0;
    final vendorLen = _readUint32LE(data, pos);
    pos += 4 + vendorLen;
    if (pos + 4 > data.length) return result;

    final count = _readUint32LE(data, pos);
    pos += 4;

    for (var i = 0; i < count && pos + 4 < data.length; i++) {
      final len = _readUint32LE(data, pos);
      pos += 4;
      if (pos + len > data.length) break;

      final raw = Uint8List.sublistView(data, pos, pos + len);
      pos += len;
      // A cover is a comment too — megabytes of base64 not worth
      // decoding as text.
      if (_isPictureComment(raw)) continue;
      final comment = utf8.decode(raw, allowMalformed: true);

      final eq = comment.indexOf('=');
      if (eq > 0) {
        final key = comment.substring(0, eq).toUpperCase();
        final value = comment.substring(eq + 1).trim();
        // A field may be there more than once, one artist or genre in each:
        // the first is the main one, as in the other formats.
        if (value.isNotEmpty) result.putIfAbsent(key, () => value);
      }
    }
  } catch (_) {}
  return result;
}

final _pictureKeys = [
  ascii.encode('METADATA_BLOCK_PICTURE='),
  ascii.encode('COVERART='),
];

bool _isPictureComment(Uint8List raw) {
  for (final key in _pictureKeys) {
    if (raw.length < key.length) continue;
    var match = true;
    for (var i = 0; i < key.length && match; i++) {
      // Keys are ASCII and case-insensitive.
      final c = raw[i];
      match = (c >= 0x61 && c <= 0x7A ? c - 0x20 : c) == key[i];
    }
    if (match) return true;
  }
  return false;
}

/// Resolve Vorbis comment tag names into metadata fields.
/// Handles variant key names (TRACKNUMBER/TRACK, ALBUMARTIST/ALBUM_ARTIST)
/// and "3/12" track/disc formats.
({
  String? title,
  String? artist,
  String? albumArtist,
  String? album,
  String? genre,
  String? yearStr,
  String? composer,
  int? trackNumber,
  int? discNumber,
  String? lyrics,
  bool compilation,
})
_resolveVorbisTags(Map<String, String> tags) {
  final trk = tags['TRACKNUMBER'] ?? tags['TRACK'];
  final dsc = tags['DISCNUMBER'] ?? tags['DISC'];
  return (
    title: tags['TITLE'],
    artist: tags['ARTIST'],
    albumArtist:
        tags['ALBUMARTIST'] ?? tags['ALBUM ARTIST'] ?? tags['ALBUM_ARTIST'],
    album: tags['ALBUM'],
    genre: tags['GENRE'],
    yearStr: tags['DATE'] ?? tags['YEAR'],
    composer: tags['COMPOSER'],
    trackNumber: trk != null ? _parseTrackDisc(trk) : null,
    discNumber: dsc != null ? _parseTrackDisc(dsc) : null,
    lyrics: tags['LYRICS'] ?? tags['UNSYNCEDLYRICS'],
    compilation: _saysYes(tags['COMPILATION']),
  );
}
