import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flumael/infrastructure/servers/shared/mp4_atoms.dart'
    show readUint32;

/// Async random access: [length] bytes from [offset] (fewer at the end).
typedef ChunkByteReader = Future<Uint8List> Function(int offset, int length);

/// Where something stands in a file.
typedef FileSpan = ({int offset, int size});

/// The largest tag read whole, for its cover. One larger is not a tag.
const int maxTagBytes = 16 * 1024 * 1024;

/// The pieces of a file that is a row of chunks, and its form ('WAVE',
/// 'AIFF').
typedef Chunks = ({String form, Map<String, FileSpan> spans});

int _u32le(Uint8List d, int at) =>
    d[at] | d[at + 1] << 8 | d[at + 2] << 16 | d[at + 3] << 24;

int _u64le(Uint8List d, int at) => _u32le(d, at) | _u32le(d, at + 4) << 32;

/// Reads of a few bytes at a time as few real ones: over SMB each is a round
/// trip. The head of the file is asked for as it is, since the caller has it
/// already; past it a whole window comes at once.
ChunkByteReader readingAhead(
  ChunkByteReader read,
  int fileSize, {
  int head = 16384,
  int window = 64 * 1024,
}) {
  var buffer = Uint8List(0);
  var start = 0;
  return (offset, length) async {
    final wanted = math.min(length, fileSize - offset);
    if (offset < 0 || wanted <= 0) return Uint8List(0);
    if (offset + wanted <= head) return read(offset, wanted);
    if (offset < start || offset + wanted > start + buffer.length) {
      buffer = await read(
        offset,
        math.min(math.max(wanted, window), fileSize - offset),
      );
      start = offset;
    }
    final from = offset - start;
    return Uint8List.sublistView(
      buffer,
      from,
      math.min(from + wanted, buffer.length),
    );
  };
}

/// The chunks of a WAV or an AIFF, the first of each name; null for anything
/// else. A WAV's list of words is under 'INFO', whose type is not part of it.
Future<Chunks?> readChunks(ChunkByteReader read, int fileSize) async {
  if (fileSize < 20) return null;
  final top = await read(0, 12);
  if (top.length < 12) return null;
  final kind = String.fromCharCodes(top, 0, 4);
  final little = kind == 'RIFF' || kind == 'RF64' || kind == 'BW64';
  if (!little && kind != 'FORM') return null;

  final spans = <String, FileSpan>{};
  int? longData;
  var at = 12;
  // A real file has a dozen.
  for (var n = 0; n < 256 && at + 8 <= fileSize; n++) {
    final header = await read(at, 8);
    if (header.length < 8) break;
    if (header.take(4).any((c) => c < 0x20 || c > 0x7E)) break;
    var id = String.fromCharCodes(header, 0, 4);
    var size = little ? _u32le(header, 4) : readUint32(header, 4);
    var offset = at + 8;
    if (id == 'data' && size == 0xFFFFFFFF && longData != null) {
      size = longData;
    }
    // Written while it was recorded, or cut short.
    size = math.min(size, fileSize - offset);
    if (size < 0) break;
    at = offset + size + (size & 1);
    if (id == 'ds64' && size >= 16) {
      longData = _u64le(await read(offset, 16), 8);
      if (longData < 0) longData = null;
    } else if (id == 'LIST') {
      if (size < 4) continue;
      id = String.fromCharCodes(await read(offset, 4));
      if (id != 'INFO') continue;
      offset += 4;
      size -= 4;
    }
    spans.putIfAbsent(id, () => (offset: offset, size: size));
  }
  return (form: String.fromCharCodes(top, 8, 12), spans: spans);
}

/// The ID3 tag of a WAV or an AIFF, whose chunk has its name in either case.
FileSpan? id3ChunkOf(Chunks chunks) =>
    chunks.spans['id3 '] ?? chunks.spans['ID3 '];

/// Where the ID3 tag of a DSF file starts; null when it has none.
Future<int?> dsfTagOffset(ChunkByteReader read, int fileSize) async {
  if (fileSize < 92) return null;
  final head = await read(0, 28);
  if (head.length < 28 || String.fromCharCodes(head, 0, 4) != 'DSD ') {
    return null;
  }
  final at = _u64le(head, 20);
  return at >= 28 && at + 10 <= fileSize ? at : null;
}

/// An ID3 tag that stands at [offset] rather than at the start of the file:
/// its ten bytes of header, and at most [limit] of what follows them.
Future<({Uint8List header, Uint8List body})?> readId3At(
  ChunkByteReader read,
  int fileSize,
  int offset, {
  required int limit,
}) async {
  final header = await read(offset, 10);
  if (header.length < 10 || String.fromCharCodes(header, 0, 3) != 'ID3') {
    return null;
  }
  final size =
      (header[6] & 0x7F) << 21 |
      (header[7] & 0x7F) << 14 |
      (header[8] & 0x7F) << 7 |
      (header[9] & 0x7F);
  final body = await read(offset + 10, math.min(size, limit));
  return body.isEmpty ? null : (header: header, body: body);
}

/// The items of the APEv2 tag at the end of a file, by their names in
/// capitals; [text] says whether one is words. Of a tag larger than [limit]
/// the first items are read.
Future<Map<String, ({bool text, Uint8List value})>> readApeItems(
  ChunkByteReader read,
  int fileSize, {
  required int limit,
}) async {
  const footer = 32;
  const none = <String, ({bool text, Uint8List value})>{};
  if (fileSize < footer) return none;
  final tailSize = math.min(fileSize, 32 * 1024);
  final tail = await read(fileSize - tailSize, tailSize);
  if (tail.length < tailSize) return none;

  bool isFooter(int at) =>
      at >= 0 && String.fromCharCodes(tail, at, at + 8) == 'APETAGEX';
  var end = tailSize - footer;
  // An ID3v1 tag may stand after it.
  if (!isFooter(end)) end -= 128;
  if (!isFooter(end)) return none;
  final size = _u32le(tail, end + 12) - footer;
  final count = _u32le(tail, end + 16);
  final start = fileSize - tailSize + end - size;
  if (size <= 0 || start < 0) return none;
  final data = size <= end
      ? Uint8List.sublistView(tail, end - size, end)
      : await read(start, math.min(size, limit));

  final items = <String, ({bool text, Uint8List value})>{};
  var at = 0;
  for (var i = 0; i < count && at + 9 < data.length; i++) {
    final length = _u32le(data, at);
    final flags = _u32le(data, at + 4);
    final name = data.indexOf(0, at + 8);
    if (name < 0 || name - at > 264) break;
    final value = name + 1;
    if (value + length > data.length) break;
    items.putIfAbsent(
      String.fromCharCodes(data, at + 8, name).toUpperCase(),
      () => (
        text: flags >> 1 & 3 == 0,
        value: Uint8List.sublistView(data, value, value + length),
      ),
    );
    at = value + length;
  }
  return items;
}
