import 'dart:typed_data';

/// The metadata blocks of a FLAC file, in their order: what each one is, and
/// where its content stands. Nothing for a file that is not FLAC.
///
/// Each costs one read of its header, over a share a round trip. A file cut
/// short or written ahead with zeros is one empty block after another up to its
/// end: it says nothing, and is left at the first of them.
Stream<({int type, int offset, int size})> flacBlocks(
  Future<Uint8List> Function(int offset, int length) read,
  int fileSize,
) async* {
  if (fileSize < 8) return;
  final marker = await read(0, 4);
  if (String.fromCharCodes(marker) != 'fLaC') return;

  var offset = 4;
  for (var i = 0; i < _maxBlocks && offset + 4 < fileSize; i++) {
    final header = await read(offset, 4);
    final type = header[0] & 0x7F;
    final size = (header[1] << 16) | (header[2] << 8) | header[3];
    // STREAMINFO is never empty.
    if (type == 0 && size == 0) return;
    yield (type: type, offset: offset + 4, size: size);
    if ((header[0] & 0x80) != 0) return;
    offset += 4 + size;
  }
}

/// More than any file has: a dozen is already a lot.
const _maxBlocks = 128;
