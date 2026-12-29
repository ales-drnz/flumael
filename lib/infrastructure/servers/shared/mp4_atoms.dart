import 'dart:typed_data';

/// Async random access: [length] bytes from [offset] (fewer at the end).
typedef Mp4ByteReader = Future<Uint8List> Function(int offset, int length);

/// Searches for ilst via: udta → meta → ilst, udta → ilst, or meta → ilst.
Future<int?> findIlst(Mp4ByteReader read, int parentPos, int parentEnd) async {
  final udtaPos = await findAtom(read, parentPos + 8, parentEnd, 'udta');
  if (udtaPos != null) {
    final udtaSize = readUint32(await read(udtaPos, 4), 0);
    final udtaEnd = udtaPos + udtaSize;

    final metaPos = await findAtom(read, udtaPos + 8, udtaEnd, 'meta');
    if (metaPos != null) {
      final metaSize = readUint32(await read(metaPos, 4), 0);
      final ilstPos = await findAtom(
        read,
        metaPos + 12,
        metaPos + metaSize,
        'ilst',
      );
      if (ilstPos != null) return ilstPos;
    }
    final ilstPos = await findAtom(read, udtaPos + 8, udtaEnd, 'ilst');
    if (ilstPos != null) return ilstPos;
  }

  final metaPos = await findAtom(read, parentPos + 8, parentEnd, 'meta');
  if (metaPos != null) {
    final metaSize = readUint32(await read(metaPos, 4), 0);
    return findAtom(read, metaPos + 12, metaPos + metaSize, 'ilst');
  }
  return null;
}

/// The offset of the first atom called [name] in [start, end), at its size
/// field, or null.
Future<int?> findAtom(
  Mp4ByteReader read,
  int start,
  int end,
  String name,
) async {
  int offset = start;
  for (var i = 0; i < _maxAtoms && offset + 8 <= end; i++) {
    final header = await read(offset, 8);
    int size = readUint32(header, 0);
    final type = String.fromCharCodes(header.sublist(4, 8));

    if (size < 8 && size != 0 && size != 1) break;
    if (size == 0) break;
    if (size == 1) {
      if (offset + 16 > end) break;
      final ext = await read(offset + 8, 8);
      size = readUint64(ext, 0);
      // It counts its own header: a smaller one would never move on.
      if (size < 16) break;
    }
    if (type == name) return offset;
    // Past the end, or past what a number can say.
    if (size > end - offset) break;
    offset += size;
  }
  return null;
}

/// More than one level of any file has: a file of empty atoms ends here.
const _maxAtoms = 4096;

int readUint32(Uint8List data, int offset) =>
    (data[offset] << 24) |
    (data[offset + 1] << 16) |
    (data[offset + 2] << 8) |
    data[offset + 3];

int readUint64(Uint8List data, int offset) =>
    (readUint32(data, offset) << 32) | readUint32(data, offset + 4);
