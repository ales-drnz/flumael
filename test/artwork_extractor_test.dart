import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_extractor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every container `ArtworkExtractor` reads, against the synthetic files in
/// `test/fixtures/audio/` (written by `tool/make_audio_fixtures.py`). Each
/// one embeds `cover.jpg`; the extractor must hand back exactly those bytes.
const _fixtures = 'test/fixtures/audio';

const _files = [
  'id3v23.mp3', // APIC with a UTF-16 description
  'id3v24.mp3', // APIC with a UTF-8 description, synchsafe frame size
  'adts_id3.aac', // raw ADTS with a leading ID3v2.4 tag
  'moov_at_end.m4a', // covr, moov after mdat
  'alac_24.m4a', // the same boxes round a lossless stream
  'tags.flac', // PICTURE block behind an APPLICATION block
  'tags.ogg', // METADATA_BLOCK_PICTURE in a comment packet over three pages
  'tags.opus', // METADATA_BLOCK_PICTURE in OpusTags
  'big_cover.opus', // a big picture first, over several small pages
  'id3.wav', // an ID3 tag in a chunk behind the sound
  'tags.aiff', // the same
  'tags.dsf', // an ID3 tag the header points to
  'tags.wv', // APEv2, a name before the picture
  'flac.oga', // METADATA_BLOCK_PICTURE behind a block's header
];

void main() {
  test('an atom that says it is empty ends the search', () async {
    // 64-bit size, set to nothing: read as it is, it would never advance.
    final bytes = Uint8List(64)..setAll(0, [0, 0, 0, 1, ...'free'.codeUnits]);
    Future<Uint8List> read(int at, int n) async =>
        Uint8List.sublistView(bytes, at, at + n);
    expect(
      await ArtworkExtractor.fromBytes(bytes, 64, 'x.m4a', fallbackRead: read),
      isNull,
    );
  });

  for (final name in ['x.flac', 'x.m4a', 'x.mp3', 'x.ogg', 'x.wav']) {
    test('$name: a read that fails is said, not taken for no cover', () async {
      await expectLater(
        ArtworkExtractor.fromBytes(
          Uint8List(0),
          1 << 20,
          name,
          fallbackRead: (_, _) => throw const SocketException('gone'),
        ),
        throwsA(isA<SocketException>()),
      );
    });
  }

  test('a FLAC written ahead with zeros is left at once', () async {
    final head = Uint8List(64)..setAll(0, 'fLaC'.codeUnits);
    var reads = 0;
    final cover = await ArtworkExtractor.fromBytes(
      head,
      500 << 20,
      'x.flac',
      fallbackRead: (_, n) async {
        reads++;
        return Uint8List(n);
      },
    );
    expect(cover, isNull);
    expect(reads, 0);
  });

  late Uint8List cover;
  setUpAll(() async {
    cover = await File('$_fixtures/cover.jpg').readAsBytes();
    // JPEG SOI — a parser off by a byte returns something that isn't.
    expect(cover.sublist(0, 2), [0xFF, 0xD8]);
  });

  for (final name in _files) {
    final path = '$_fixtures/$name';

    test('$name: fromLocalFile returns the embedded cover', () async {
      expect(await ArtworkExtractor.fromLocalFile(path), cover);
    });

    test('$name: fromBytes over a 64-byte head returns the cover', () async {
      final file = await File(path).readAsBytes();
      var reads = 0;
      final result = await ArtworkExtractor.fromBytes(
        Uint8List.sublistView(file, 0, 64),
        file.length,
        'share/dir/$name',
        fallbackRead: (offset, length) async {
          reads++;
          return Uint8List.sublistView(
            file,
            offset,
            (offset + length).clamp(0, file.length),
          );
        },
      );
      expect(result, cover);
      // Every fixture is far smaller than the 128 KB read-ahead window.
      expect(reads, 1);
    });
  }

  test('without fallbackRead a short head yields null, not a throw', () async {
    final file = await File('$_fixtures/moov_at_end.m4a').readAsBytes();
    expect(
      await ArtworkExtractor.fromBytes(
        Uint8List.sublistView(file, 0, 64),
        file.length,
        'moov_at_end.m4a',
      ),
      isNull,
    );
  });
}
