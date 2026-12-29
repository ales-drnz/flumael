// Covers embedded in the formats a download can arrive in: Opus and Vorbis in
// Ogg (`METADATA_BLOCK_PICTURE`), and raw ADTS `.aac` with a leading ID3v2 tag.
// A download with no cover in the offline cover store may carry it this way,
// and `DownloadService.readOfflineArtwork` falls back to reading it.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_extractor.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _u32be(int v) => Uint8List(4)..buffer.asByteData().setUint32(0, v);
Uint8List _u32le(int v) =>
    Uint8List(4)..buffer.asByteData().setUint32(0, v, Endian.little);

/// A FLAC PICTURE block, the payload of `METADATA_BLOCK_PICTURE`.
Uint8List _flacPicture(Uint8List image) {
  final mime = ascii.encode('image/jpeg');
  return Uint8List.fromList([
    ..._u32be(3), // front cover
    ..._u32be(mime.length), ...mime,
    ..._u32be(0), // description
    ..._u32be(512), ..._u32be(512), ..._u32be(24), ..._u32be(0),
    ..._u32be(image.length), ...image,
  ]);
}

Uint8List _comments(List<int> magic, List<String> comments) {
  final vendor = utf8.encode('test');
  return Uint8List.fromList([
    ...magic,
    ..._u32le(vendor.length),
    ...vendor,
    ..._u32le(comments.length),
    for (final c in comments) ...[
      ..._u32le(utf8.encode(c).length),
      ...utf8.encode(c),
    ],
  ]);
}

/// Pages [packets] into an Ogg stream, at most [segmentsPerPage] lacing
/// values per page, so a large packet is split across pages the way a real
/// muxer splits it.
Uint8List _ogg(
  List<Uint8List> packets, {
  int serial = 7,
  int segmentsPerPage = 255,
}) {
  final lacing = <int>[];
  final body = BytesBuilder();
  for (final p in packets) {
    var left = p.length;
    while (left >= 255) {
      lacing.add(255);
      left -= 255;
    }
    lacing.add(left);
    body.add(p);
  }
  final bytes = body.takeBytes();
  final out = BytesBuilder();
  var seg = 0;
  var pos = 0;
  var seq = 0;
  while (seg < lacing.length) {
    final table = lacing.sublist(
      seg,
      (seg + segmentsPerPage).clamp(0, lacing.length),
    );
    final size = table.fold<int>(0, (a, b) => a + b);
    out
      ..add(ascii.encode('OggS'))
      ..add([0, seq == 0 ? 2 : 0])
      ..add(List.filled(8, 0)) // granule
      ..add(_u32le(serial))
      ..add(_u32le(seq++))
      ..add(List.filled(4, 0)) // CRC, not checked
      ..add([table.length])
      ..add(table)
      ..add(bytes.sublist(pos, pos + size));
    pos += size;
    seg += table.length;
  }
  return out.takeBytes();
}

Future<Uint8List?> _extract(Uint8List file, String ext) async {
  final dir = await Directory.systemTemp.createTemp('artwork_formats');
  try {
    final path = '${dir.path}/track.$ext';
    await File(path).writeAsBytes(file);
    return await ArtworkExtractor.fromLocalFile(path);
  } finally {
    await dir.delete(recursive: true);
  }
}

void main() {
  // Large enough that the comment packet spans many pages.
  final image = Uint8List.fromList(List.generate(90000, (i) => (i * 7) % 256));
  final pictureComment =
      'METADATA_BLOCK_PICTURE=${base64.encode(_flacPicture(image))}';

  test('Opus: reassembles the comment packet across pages', () async {
    final file = _ogg([
      Uint8List.fromList([...ascii.encode('OpusHead'), ...List.filled(11, 1)]),
      _comments(ascii.encode('OpusTags'), ['TITLE=x', pictureComment]),
      Uint8List.fromList(List.filled(900, 9)), // audio
    ], segmentsPerPage: 17);
    expect(await _extract(file, 'opus'), image);
    // Plex saves Opus with an `.ogg` extension.
    expect(await _extract(file, 'ogg'), image);
  });

  test('Vorbis: the same, with the Vorbis comment header', () async {
    final file = _ogg([
      Uint8List.fromList([1, ...ascii.encode('vorbis'), ...List.filled(23, 0)]),
      _comments(
        [3, ...ascii.encode('vorbis')],
        [
          'artist=y',
          // Keys are case-insensitive.
          pictureComment.replaceFirst(
            'METADATA_BLOCK_PICTURE',
            'metadata_block_picture',
          ),
        ],
      ),
      Uint8List.fromList(List.filled(900, 9)),
    ]);
    expect(await _extract(file, 'ogg'), image);
  });

  test('ignores pages of another logical stream', () async {
    final other = _ogg([
      Uint8List.fromList(List.filled(300, 5)),
      Uint8List.fromList(List.filled(300, 6)),
    ], serial: 99);
    final ours = _ogg([
      Uint8List.fromList([...ascii.encode('OpusHead'), ...List.filled(11, 1)]),
      _comments(ascii.encode('OpusTags'), [pictureComment]),
      // One lacing value per page, so the first page holds exactly OpusHead.
    ], segmentsPerPage: 1);
    // Pages of the two streams interleaved: our BOS page, theirs, ours.
    const ourFirstPage = 27 + 1 + 19;
    final file = Uint8List.fromList([
      ...ours.sublist(0, ourFirstPage),
      ...other,
      ...ours.sublist(ourFirstPage),
    ]);
    expect(await _extract(file, 'opus'), image);
  });

  test('no picture comment means null, not a throw', () async {
    final file = _ogg([
      Uint8List.fromList([...ascii.encode('OpusHead'), ...List.filled(11, 1)]),
      _comments(ascii.encode('OpusTags'), ['TITLE=x']),
      Uint8List.fromList(List.filled(100, 9)),
    ]);
    expect(await _extract(file, 'opus'), isNull);
  });

  test('ADTS .aac: reads the leading ID3v2 APIC frame', () async {
    final small = Uint8List.fromList(List.generate(3000, (i) => i % 256));
    final apic = [
      0, // ISO-8859-1
      ...ascii.encode('image/jpeg'), 0,
      3, // front cover
      0, // empty description
      ...small,
    ];
    final frame = [
      ...ascii.encode('APIC'),
      ..._u32be(apic.length),
      0,
      0,
      ...apic,
    ];
    final size = frame.length;
    final synchsafe = [
      (size >> 21) & 0x7F,
      (size >> 14) & 0x7F,
      (size >> 7) & 0x7F,
      size & 0x7F,
    ];
    final file = Uint8List.fromList([
      ...ascii.encode('ID3'), 3, 0, 0, ...synchsafe,
      ...frame,
      // A couple of ADTS frame headers' worth of audio.
      0xFF, 0xF1, 0x50, 0x80, 0x02, 0x1F, 0xFC, ...List.filled(200, 0),
    ]);
    expect(await _extract(file, 'aac'), small);
  });
}
