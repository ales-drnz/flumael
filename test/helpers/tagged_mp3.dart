import 'dart:convert';
import 'dart:typed_data';

/// An MP3 of nothing but its tag: no sound, so no length. [body] tells it from
/// another of the same words.
Uint8List taggedMp3({
  String? artist,
  String? album,
  String? of,
  String? title,
  bool compilation = false,
  List<int>? picture,
  int body = 0,
}) {
  List<int> frame(String id, List<int> data) => [
    ...ascii.encode(id),
    0, 0, data.length >> 8, data.length & 0xff, 0, 0, //
    ...data,
  ];
  List<int> text(String id, String? value) => value == null
      ? const []
      : frame(id, [
          1, 0xff, 0xfe, //
          for (final unit in value.codeUnits) ...[unit & 0xff, unit >> 8],
        ]);
  final frames = [
    ...text('TPE1', artist),
    ...text('TALB', album),
    ...text('TPE2', of),
    ...text('TIT2', title),
    if (compilation) ...text('TCMP', '1'),
    if (picture != null)
      ...frame('APIC', [0, ...ascii.encode('image/jpeg'), 0, 3, 0, ...picture]),
  ];
  return Uint8List.fromList([
    ...ascii.encode('ID3'), 3, 0, 0, //
    0, 0, frames.length >> 7, frames.length & 0x7f,
    ...frames,
    ...List.filled(256, body),
  ]);
}
