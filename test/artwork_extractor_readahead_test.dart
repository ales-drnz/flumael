import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_extractor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Over SMB every read past the prefetched head of the file is a network
/// round trip. This pins how many an M4A with its `moov` at the end — the
/// layout ffmpeg writes without `-movflags faststart` — costs.
void main() {
  Uint8List atom(String type, List<int> body) {
    final size = 8 + body.length;
    return Uint8List.fromList([
      (size >> 24) & 0xFF,
      (size >> 16) & 0xFF,
      (size >> 8) & 0xFF,
      size & 0xFF,
      ...type.codeUnits,
      ...body,
    ]);
  }

  final cover = Uint8List.fromList(List.generate(40000, (i) => i % 251));

  // moov → udta → meta → ilst → covr → data, with a few sibling atoms in
  // front of each so the walk has headers to step over.
  final data = atom('data', [0, 0, 0, 13, 0, 0, 0, 0, ...cover]);
  final covr = atom('covr', data);
  final ilst = atom('ilst', [
    ...atom('©nam', List.filled(40, 1)),
    ...atom('©ART', List.filled(40, 2)),
    ...covr,
  ]);
  final meta = atom('meta', [
    0,
    0,
    0,
    0,
    ...atom('hdlr', List.filled(25, 0)),
    ...ilst,
  ]);
  final udta = atom('udta', meta);
  final moov = atom('moov', [
    ...atom('mvhd', List.filled(100, 0)),
    ...atom('trak', List.filled(3000, 0)),
    ...udta,
  ]);
  final file = Uint8List.fromList([
    ...atom('ftyp', List.filled(20, 0)),
    ...atom('mdat', List.filled(600 * 1024, 0)),
    ...moov,
  ]);

  test(
    'an M4A with moov at the end costs one remote read, not one per atom',
    () async {
      const head = 256 * 1024;
      var remoteReads = 0;
      final result = await ArtworkExtractor.fromBytes(
        Uint8List.sublistView(file, 0, head),
        file.length,
        'song.m4a',
        fallbackRead: (offset, length) async {
          remoteReads++;
          return Uint8List.sublistView(
            file,
            offset,
            (offset + length).clamp(0, file.length),
          );
        },
      );

      expect(result, cover);
      expect(remoteReads, 1);
    },
  );

  test(
    'the real ffmpeg-written fixture (moov after mdat) also costs one read',
    () async {
      // test/fixtures/audio/moov_at_end.m4a, from tool/make_audio_fixtures.py.
      // The head stops where moov starts, so every atom header of the walk
      // through moov -> udta -> meta -> ilst -> covr lies past it.
      final bytes = await File(
        'test/fixtures/audio/moov_at_end.m4a',
      ).readAsBytes();
      final cover = await File('test/fixtures/audio/cover.jpg').readAsBytes();
      var moovAt = 0;
      while (String.fromCharCodes(bytes.sublist(moovAt + 4, moovAt + 8)) !=
          'moov') {
        moovAt += ByteData.sublistView(bytes).getUint32(moovAt);
      }
      expect(moovAt, greaterThan(0), reason: 'moov must not lead the file');

      var remoteReads = 0;
      final result = await ArtworkExtractor.fromBytes(
        Uint8List.sublistView(bytes, 0, moovAt),
        bytes.length,
        'moov_at_end.m4a',
        fallbackRead: (offset, length) async {
          remoteReads++;
          expect(offset, greaterThanOrEqualTo(moovAt));
          return Uint8List.sublistView(
            bytes,
            offset,
            (offset + length).clamp(0, bytes.length),
          );
        },
      );

      expect(result, cover);
      expect(remoteReads, 1);
    },
  );
}
