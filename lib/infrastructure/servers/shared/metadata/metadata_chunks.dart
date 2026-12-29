part of 'metadata_extractor.dart';

/// As much of a tag as holds its words, whatever cover stands among them.
const _kTagWords = 512 * 1024;

int _readUint16LE(Uint8List data, int offset) =>
    data[offset] | data[offset + 1] << 8;

int _readUint16BE(Uint8List data, int offset) =>
    data[offset] << 8 | data[offset + 1];

Future<AudioMetadata?> _id3At(_Reader read, int fileSize, int offset) async {
  final tag = await readId3At(read, fileSize, offset, limit: _kTagWords);
  return tag == null
      ? null
      : _parseId3v2(tag.body, tag.header[3], tag.header[5]);
}

// ─── WAV ──────────────────────────────────────────────────────────────────

/// The words of a WAV are in an ID3 tag of its own chunk, in the older list of
/// `INFO`, or in both: the tag says more, and the list fills what it leaves.
Future<AudioMetadata> _extractWav(_Reader source, int fileSize) async {
  final read = readingAhead(source, fileSize);
  final chunks = await readChunks(read, fileSize);
  if (chunks == null || chunks.form != 'WAVE') return const AudioMetadata();

  int? sampleRate, channels, bitDepth, byteRate;
  if (chunks.spans['fmt '] case final span? when span.size >= 16) {
    final fmt = await read(span.offset, 16);
    channels = _readUint16LE(fmt, 2);
    sampleRate = _readUint32LE(fmt, 4);
    byteRate = _readUint32LE(fmt, 8);
    bitDepth = _readUint16LE(fmt, 14);
  }
  final data = chunks.spans['data'];
  final durationMs = data == null || byteRate == null || byteRate <= 0
      ? null
      : data.size * 1000 ~/ byteRate;

  final id3 = id3ChunkOf(chunks);
  final tag = id3 == null ? null : await _id3At(read, fileSize, id3.offset);
  final info = chunks.spans['INFO'];
  final list = info == null
      ? null
      : _parseInfo(await read(info.offset, info.size.clamp(0, _kTagWords)));
  return (tag ?? const AudioMetadata())
      .orElse(list ?? const AudioMetadata())
      .withStream(
        durationMs: durationMs,
        sampleRate: _some(sampleRate),
        channels: _some(channels),
        bitDepth: _some(bitDepth),
        bitrate: byteRate == null ? null : _some(byteRate * 8),
      );
}

int? _some(int? n) => n != null && n > 0 ? n : null;

AudioMetadata _parseInfo(Uint8List data) {
  final words = <String, String>{};
  var at = 0;
  while (at + 8 <= data.length) {
    final id = String.fromCharCodes(data, at, at + 4).toUpperCase();
    final size = _readUint32LE(data, at + 4);
    final start = at + 8;
    if (start + size > data.length) break;
    // No encoding is said: what is not UTF-8 is latin1.
    final text = _trimNulls(
      _decodeId3Latin1(Uint8List.sublistView(data, start, start + size)),
    );
    if (text != null) words.putIfAbsent(id, () => text);
    at = start + size + (size & 1);
  }
  final date = words['ICRD'];
  final track = words['ITRK'] ?? words['IPRT'] ?? words['TRCK'];
  return AudioMetadata(
    title: words['INAM'],
    artist: words['IART'],
    album: words['IPRD'],
    genre: words['IGNR'],
    composer: words['IMUS'],
    year: date == null ? null : _parseYear(date),
    releaseDate: _parseDate(date),
    trackNumber: track == null ? null : _parseTrackDisc(track),
  );
}

// ─── AIFF ─────────────────────────────────────────────────────────────────

Future<AudioMetadata> _extractAiff(_Reader source, int fileSize) async {
  final read = readingAhead(source, fileSize);
  final chunks = await readChunks(read, fileSize);
  if (chunks == null || !chunks.form.startsWith('AIF')) {
    return const AudioMetadata();
  }
  int? sampleRate, channels, bitDepth, durationMs;
  if (chunks.spans['COMM'] case final span? when span.size >= 18) {
    final comm = await read(span.offset, 18);
    channels = _readUint16BE(comm, 0);
    final frames = readUint32(comm, 2);
    bitDepth = _readUint16BE(comm, 6);
    sampleRate = _readExtended(comm, 8);
    if (sampleRate > 0) durationMs = frames * 1000 ~/ sampleRate;
  }
  Future<String?> words(String id) async {
    final span = chunks.spans[id];
    if (span == null) return null;
    return _trimNulls(
      _decodeId3Latin1(await read(span.offset, span.size.clamp(0, 4096))),
    );
  }

  final id3 = id3ChunkOf(chunks);
  final tag = id3 == null ? null : await _id3At(read, fileSize, id3.offset);
  final plain = AudioMetadata(
    title: await words('NAME'),
    artist: await words('AUTH'),
  );
  return (tag ?? const AudioMetadata())
      .orElse(plain)
      .withStream(
        durationMs: _some(durationMs),
        sampleRate: _some(sampleRate),
        channels: _some(channels),
        bitDepth: _some(bitDepth),
        bitrate: _computeBitrate(chunks.spans['SSND']?.size ?? 0, durationMs),
      );
}

/// The whole part of an 80-bit number, in which an AIFF says its sample rate.
int _readExtended(Uint8List data, int at) {
  final exponent = (_readUint16BE(data, at) & 0x7FFF) - 16383;
  // Only the high half of the fraction matters below 2^31.
  return exponent < 0 || exponent > 30
      ? 0
      : readUint32(data, at + 2) >> (31 - exponent);
}

// ─── DSF ──────────────────────────────────────────────────────────────────

Future<AudioMetadata> _extractDsf(_Reader source, int fileSize) async {
  if (fileSize < 92) return const AudioMetadata();
  final read = readingAhead(source, fileSize);
  final head = await read(0, 80);
  if (head.length < 80 ||
      String.fromCharCodes(head, 0, 4) != 'DSD ' ||
      String.fromCharCodes(head, 28, 32) != 'fmt ') {
    return const AudioMetadata();
  }
  final channels = _readUint32LE(head, 52);
  final sampleRate = _readUint32LE(head, 56);
  final samples = _readUint32LE(head, 64) | _readUint32LE(head, 68) << 32;
  final durationMs = sampleRate > 0 && samples > 0
      ? (samples / sampleRate * 1000).round()
      : null;
  final at = await dsfTagOffset(read, fileSize);
  final tag = at == null ? null : await _id3At(read, fileSize, at);
  return (tag ?? const AudioMetadata()).withStream(
    durationMs: durationMs,
    sampleRate: _some(sampleRate),
    channels: _some(channels),
    bitDepth: 1,
    bitrate: _some(sampleRate * channels),
  );
}

// ─── WavPack ──────────────────────────────────────────────────────────────

Future<AudioMetadata> _extractWavPack(_Reader read, int fileSize) async {
  if (fileSize < 64) return const AudioMetadata();
  final head = await read(0, 32);
  if (head.length < 32 || String.fromCharCodes(head, 0, 4) != 'wvpk') {
    return const AudioMetadata();
  }
  const rates = [
    6000, 8000, 9600, 11025, 12000, 16000, 22050, 24000, //
    32000, 44100, 48000, 64000, 88200, 96000, 192000,
  ];
  final samples = _readUint32LE(head, 12);
  final flags = _readUint32LE(head, 24);
  final rate = flags >> 23 & 0xF;
  // DSD in it counts its samples another way.
  final sampleRate = flags & 0x80000000 != 0 || rate >= rates.length
      ? null
      : rates[rate];
  final durationMs = sampleRate == null || samples == 0xFFFFFFFF
      ? null
      : _some(samples * 1000 ~/ sampleRate);

  final items = await readApeItems(read, fileSize, limit: _kTagWords);
  String? of(String name) {
    final item = items[name];
    if (item == null || !item.text) return null;
    // One item may hold several values, a zero between them.
    return _trimNulls(utf8.decode(item.value, allowMalformed: true));
  }

  final track = of('TRACK');
  final disc = of('DISC');
  final date = of('YEAR');
  return AudioMetadata(
    title: of('TITLE'),
    artist: of('ARTIST'),
    albumArtist: of('ALBUM ARTIST') ?? of('ALBUMARTIST'),
    album: of('ALBUM'),
    genre: of('GENRE'),
    composer: of('COMPOSER'),
    year: date == null ? null : _parseYear(date),
    releaseDate: _parseDate(date),
    trackNumber: track == null ? null : _parseTrackDisc(track),
    discNumber: disc == null ? null : _parseTrackDisc(disc),
    compilation: _saysYes(of('COMPILATION')),
    lyrics: of('LYRICS') ?? of('UNSYNCEDLYRICS'),
  ).withStream(
    durationMs: durationMs,
    sampleRate: sampleRate,
    // A block that is not the last of its moment has more channels after it.
    channels: flags & 0x1000 == 0 ? null : (flags & 4 != 0 ? 1 : 2),
    bitDepth: ((flags & 3) + 1) * 8,
    bitrate: _computeBitrate(fileSize, durationMs),
  );
}
