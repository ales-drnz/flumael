import 'dart:typed_data';

import 'package:flumael/infrastructure/servers/shared/mp4_atoms.dart'
    show readUint32;

int _synchsafe(Uint8List data, int at) =>
    (data[at] << 21) |
    (data[at + 1] << 14) |
    (data[at + 2] << 7) |
    data[at + 3];

/// [data] without the zero that unsynchronisation puts after each `FF`, so
/// that no tag looks like the start of an audio frame.
Uint8List _synchronised(Uint8List data) {
  final out = Uint8List(data.length);
  var n = 0;
  for (var i = 0; i < data.length; i++) {
    out[n++] = data[i];
    if (data[i] == 0xFF && i + 1 < data.length && data[i + 1] == 0) i++;
  }
  return Uint8List.sublistView(out, 0, n);
}

/// The frames of an ID3v2 tag, in order. [tag] is what follows its ten bytes of
/// header, whose fourth is [version] and sixth [flags]. It may be cut short: the
/// frames that are whole are read. A frame that is compressed or encrypted is
/// passed over.
Iterable<(String id, Uint8List data)> id3Frames(
  Uint8List tag, {
  required int version,
  required int flags,
}) sync* {
  final unsynchronised = flags & 0x80 != 0;
  // Up to 2.3 the whole tag is written so, and its sizes count what was there
  // before; from 2.4 each frame is, on its own.
  final data = unsynchronised && version < 4 ? _synchronised(tag) : tag;
  final v22 = version < 3;
  final head = v22 ? 6 : 10;
  var at = 0;

  // The extended header. Some writers set its flag with none there, and then a
  // frame's name is where its size would be.
  if (!v22 && flags & 0x40 != 0 && data.length > 4) {
    final named = data
        .take(4)
        .every((c) => c >= 0x41 && c <= 0x5A || c >= 0x30 && c <= 0x39);
    if (!named) {
      at = version == 4 ? _synchsafe(data, 0) : 4 + readUint32(data, 0);
    }
  }

  while (at + head < data.length) {
    if (data[at] == 0) return;
    final id = String.fromCharCodes(data, at, at + (v22 ? 3 : 4));
    final size = v22
        ? data[at + 3] << 16 | data[at + 4] << 8 | data[at + 5]
        : version == 4
        ? _synchsafe(data, at + 4)
        : readUint32(data, at + 4);
    final start = at + head;
    if (size <= 0 || start + size > data.length) return;
    at = start + size;
    if (v22) {
      yield (id, Uint8List.sublistView(data, start, at));
      continue;
    }

    final format = data[start - 1];
    final v24 = version == 4;
    if (format & (v24 ? 0x0C : 0xC0) != 0) continue;
    // What stands before the content: the group's byte, and in 2.4 its length.
    final extra = v24
        ? (format & 0x40 != 0 ? 1 : 0) + (format & 0x01 != 0 ? 4 : 0)
        : (format & 0x20 != 0 ? 1 : 0);
    if (extra >= size) continue;
    final content = Uint8List.sublistView(data, start + extra, at);
    yield (
      id,
      v24 && (unsynchronised || format & 0x02 != 0)
          ? _synchronised(content)
          : content,
    );
  }
}
