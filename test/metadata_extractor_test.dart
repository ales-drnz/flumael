import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flumael/infrastructure/servers/shared/metadata/metadata_extractor.dart';
import 'package:flutter_test/flutter_test.dart';

/// The binary tag parsers, run against the synthetic files in
/// `test/fixtures/audio/` — one second of silence per format with every tag
/// the extractor reads, written by `tool/make_audio_fixtures.py`. The values
/// below are that script's; change both together.
const _fixtures = 'test/fixtures/audio';

List<int> _be32(int n) => [n >> 24, n >> 16 & 0xFF, n >> 8 & 0xFF, n & 0xFF];

const _title = 'Ünïcødé — Title';
const _artist = 'Città Artist';
const _albumArtist = 'Album Ärtist';
const _album = 'Città Album';
const _genre = 'Electronic';
const _composer = 'Compositore Ünïcødé';
const _lyrics = 'Line one\nRiga due — Città\nLine three';

void _expectTags(AudioMetadata meta, {required String? releaseDate}) {
  expect(meta.title, _title);
  expect(meta.artist, _artist);
  expect(meta.albumArtist, _albumArtist);
  expect(meta.album, _album);
  expect(meta.genre, _genre);
  expect(meta.year, 2024);
  expect(meta.releaseDate, releaseDate);
  expect(meta.composer, _composer);
  expect(meta.trackNumber, 3);
  expect(meta.discNumber, 1);
  expect(meta.lyrics, _lyrics);
}

/// Every fixture: what it is called, the release date its date tag carries
/// (a year-only tag gives none), and its technical values.
final _cases =
    <
      ({
        String file,
        String? releaseDate,
        int sampleRate,
        int channels,
        int? bitDepth,
        int? bitrate,
        bool hasDuration,
      })
    >[
      (
        file: 'id3v23.mp3',
        releaseDate: null, // TYER
        sampleRate: 44100,
        channels: 1,
        bitDepth: null,
        bitrate: 64000,
        hasDuration: true,
      ),
      (
        file: 'id3v24.mp3',
        releaseDate: '2024-11-25', // TDRC
        sampleRate: 44100,
        channels: 1,
        bitDepth: null,
        bitrate: 64000,
        hasDuration: true,
      ),
      (
        file: 'adts_id3.aac',
        releaseDate: '2024-11-25',
        sampleRate: 44100,
        channels: 1,
        bitDepth: null,
        bitrate: null,
        hasDuration: false, // ADTS has no length header
      ),
      (
        file: 'moov_at_end.m4a',
        releaseDate: '2024-11-25',
        sampleRate: 44100,
        channels: 2,
        bitDepth: 16,
        bitrate: null,
        hasDuration: true,
      ),
      (
        file: 'alac_24.m4a',
        releaseDate: '2024-11-25',
        sampleRate: 48000,
        channels: 2,
        bitDepth: 24,
        bitrate: null,
        hasDuration: true,
      ),
      (
        file: 'tags.flac',
        releaseDate: '2024-11-25',
        sampleRate: 44100,
        channels: 1,
        bitDepth: 16,
        bitrate: null,
        hasDuration: true,
      ),
      (
        file: 'tags.ogg',
        releaseDate: '2024-11-25',
        sampleRate: 44100,
        channels: 1,
        bitDepth: null,
        bitrate: null,
        hasDuration: true,
      ),
      (
        // OpusHead says 44100 (the source's rate); the granules are 48 kHz.
        file: 'tags.opus',
        releaseDate: null, // YEAR
        sampleRate: 44100,
        channels: 1,
        bitDepth: null,
        bitrate: null,
        hasDuration: true,
      ),
      (
        // A big METADATA_BLOCK_PICTURE first, the text tags after it, the
        // comment packet over several small pages: every tag lies behind a
        // page header, and the packet has to be put together first.
        file: 'big_cover.opus',
        releaseDate: '2024-11-25',
        sampleRate: 48000,
        channels: 1,
        bitDepth: null,
        bitrate: null,
        hasDuration: true,
      ),
      (
        file: 'id3.wav',
        releaseDate: null,
        sampleRate: 44100,
        channels: 1,
        bitDepth: 16,
        bitrate: 705600,
        hasDuration: true,
      ),
      (
        file: 'tags.aiff',
        releaseDate: '2024-11-25',
        sampleRate: 44100,
        channels: 1,
        bitDepth: 16,
        bitrate: null,
        hasDuration: true,
      ),
      (
        file: 'tags.wv',
        releaseDate: '2024-11-25',
        sampleRate: 44100,
        channels: 1,
        bitDepth: 8,
        bitrate: null,
        hasDuration: true,
      ),
      (
        file: 'flac.oga',
        releaseDate: '2024-11-25',
        sampleRate: 44100,
        channels: 1,
        bitDepth: 16,
        bitrate: null,
        hasDuration: true,
      ),
    ];

void main() {
  group('synthetic fixtures', () {
    for (final c in _cases) {
      final path = '$_fixtures/${c.file}';

      group(c.file, () {
        test('fromLocalFile reads every tag and the stream values', () async {
          final meta = await MetadataExtractor.fromLocalFile(path);
          _expectTags(meta, releaseDate: c.releaseDate);
          expect(meta.sampleRate, c.sampleRate);
          expect(meta.channels, c.channels);
          expect(meta.bitDepth, c.bitDepth);
          if (c.bitrate != null) expect(meta.bitrate, c.bitrate);
          if (c.hasDuration) {
            // One second of silence; encoders pad by a frame or two.
            expect(meta.durationMs, isNotNull);
            expect(meta.durationMs!, closeTo(1000, 60));
            expect(meta.bitrate, isNotNull);
          }
        });

        test('lyricsFromLocalFile reads only the lyrics', () async {
          expect(await MetadataExtractor.lyricsFromLocalFile(path), _lyrics);
        });

        test(
          'fromBytes over a short head + fallback reads equals the file',
          () async {
            // The SMB path: a prefetched head, and every read past it goes to
            // [fallbackRead]. 64 bytes is shorter than every tag block here.
            final file = await File(path).readAsBytes();
            var fallbackReads = 0;
            final meta = await MetadataExtractor.fromBytes(
              Uint8List.sublistView(file, 0, 64),
              file.length,
              'some/dir/${c.file}',
              fallbackRead: (offset, length) async {
                fallbackReads++;
                return Uint8List.sublistView(
                  file,
                  offset,
                  (offset + length).clamp(0, file.length),
                );
              },
            );
            expect(fallbackReads, greaterThan(0));
            // Ogg is read ahead, not page by page (a fallback read is an
            // SMB round trip): the comment packet, then the last page.
            if (c.file.endsWith('.ogg') ||
                c.file.endsWith('.oga') ||
                c.file.endsWith('.opus')) {
              expect(fallbackReads, lessThanOrEqualTo(2));
            }
            _expectTags(meta, releaseDate: c.releaseDate);
            final local = await MetadataExtractor.fromLocalFile(path);
            expect(meta.durationMs, local.durationMs);
            expect(meta.sampleRate, local.sampleRate);
            expect(meta.channels, local.channels);
            expect(meta.bitDepth, local.bitDepth);
          },
        );
      });
    }

    test('info.wav: the older list of words, in latin1', () async {
      final meta = await MetadataExtractor.fromLocalFile('$_fixtures/info.wav');
      expect(meta.title, 'Perché');
      expect(meta.artist, 'Café Artist');
      expect(meta.album, _album);
      expect(meta.genre, _genre);
      expect(meta.year, 2024);
      expect(meta.trackNumber, 3);
      expect(meta.durationMs, 1000);
    });

    test('tags.dsf: the tag at the end, and a tenth of a second', () async {
      final meta = await MetadataExtractor.fromLocalFile('$_fixtures/tags.dsf');
      _expectTags(meta, releaseDate: '2024-11-25');
      expect(meta.durationMs, 100);
      expect(meta.sampleRate, 2822400);
      expect(meta.bitDepth, 1);
      expect(meta.channels, 1);
    });

    test('an album of several artists says so', () async {
      final wv = await MetadataExtractor.fromLocalFile('$_fixtures/tags.wv');
      expect(wv.compilation, isTrue);
      final flac = await MetadataExtractor.fromLocalFile(
        '$_fixtures/tags.flac',
      );
      expect(flac.compilation, isFalse);
    });

    // Over SMB each read past the head is a round trip.
    for (final (file, most) in [
      ('id3.wav', 2),
      ('info.wav', 1),
      ('tags.aiff', 2),
      ('tags.dsf', 1),
      ('tags.wv', 1),
    ]) {
      test('$file: at most $most reads past the head', () async {
        final bytes = await File('$_fixtures/$file').readAsBytes();
        var reads = 0;
        await MetadataExtractor.fromBytes(
          Uint8List.sublistView(
            bytes,
            0,
            min(bytes.length, MetadataExtractor.headBytes),
          ),
          bytes.length,
          file,
          fallbackRead: (offset, length) async {
            reads++;
            return Uint8List.sublistView(
              bytes,
              offset,
              (offset + length).clamp(0, bytes.length),
            );
          },
        );
        expect(reads, lessThanOrEqualTo(most));
      });
    }

    test('chunks and tags that lie are survived', () async {
      final random = Random(7);
      for (final file in [
        'id3.wav',
        'info.wav',
        'tags.aiff',
        'tags.dsf',
        'tags.wv',
        'flac.oga',
      ]) {
        final whole = await File('$_fixtures/$file').readAsBytes();
        for (var n = 0; n < 60; n++) {
          final bytes = Uint8List.fromList(
            whole.sublist(
              0,
              n.isEven ? whole.length : random.nextInt(min(whole.length, 4000)),
            ),
          );
          if (bytes.isEmpty) continue;
          for (var i = 0; i < 12; i++) {
            // Where the sizes are: at either end.
            final at = random.nextInt(min(bytes.length, 200));
            bytes[i.isEven ? at : bytes.length - 1 - at] = random.nextInt(256);
          }
          await MetadataExtractor.fromBytes(
            bytes,
            bytes.length,
            file,
            fallbackRead: (offset, length) async => Uint8List.sublistView(
              bytes,
              offset,
              (offset + length).clamp(0, bytes.length),
            ),
          ).timeout(const Duration(seconds: 5));
        }
      }
    });

    // Encoding byte 0 says latin1; many taggers write UTF-8 there anyway.
    // Valid UTF-8 with a multi-byte sequence is read as UTF-8, anything
    // else as latin1 — real latin1 accents are not valid UTF-8.
    group('utf8_as_latin1.mp3', () {
      const path = '$_fixtures/utf8_as_latin1.mp3';

      test('UTF-8 in a latin1 frame is read as UTF-8', () async {
        final meta = await MetadataExtractor.fromLocalFile(path);
        expect(meta.title, 'Perché — Città');
        expect(meta.album, _album);
        expect(meta.lyrics, 'Già\nPiù su');
      });

      test('real latin1 and plain ASCII are left as they are', () async {
        final meta = await MetadataExtractor.fromLocalFile(path);
        expect(meta.artist, 'Café Artist');
        expect(meta.genre, _genre);
      });

      test('lyrics alone are decoded the same way', () async {
        expect(
          await MetadataExtractor.lyricsFromLocalFile(path),
          'Già\nPiù su',
        );
      });
    });

    // Hand-written MPEG-1 Layer III at 48 kHz mono (see the script): 10
    // frames at 320 kbps and 40 at 64 kbps, 1152 samples each — exactly
    // 1.2 s and 115.2 kbps on average. The first audio frame says 320 kbps
    // and the header frame 64: only the header's counts give the right
    // answer.
    for (final file in ['xing_vbr.mp3', 'vbri_vbr.mp3']) {
      group(file, () {
        final path = '$_fixtures/$file';

        test(
          'the header gives the average bitrate and the exact duration',
          () async {
            final meta = await MetadataExtractor.fromLocalFile(path);
            _expectTags(meta, releaseDate: '2024-11-25');
            expect(meta.sampleRate, 48000);
            expect(meta.channels, 1);
            expect(meta.durationMs, 1200);
            expect(meta.bitrate, 115200);
          },
        );

        test('fromBytes over a short head reads the same', () async {
          final bytes = await File(path).readAsBytes();
          final meta = await MetadataExtractor.fromBytes(
            Uint8List.sublistView(bytes, 0, 64),
            bytes.length,
            file,
            fallbackRead: (offset, length) async => Uint8List.sublistView(
              bytes,
              offset,
              (offset + length).clamp(0, bytes.length),
            ),
          );
          expect(meta.durationMs, 1200);
          expect(meta.bitrate, 115200);
        });
      });
    }

    // No ID3 tag; an Info frame written at 320 kbps over a 128 kbps stream.
    test('info_cbr.mp3: the bitrate is the first audio frame\'s', () async {
      final meta = await MetadataExtractor.fromLocalFile(
        '$_fixtures/info_cbr.mp3',
      );
      expect(meta.title, isNull);
      expect(meta.sampleRate, 48000);
      expect(meta.channels, 1);
      expect(meta.bitrate, 128000);
      expect(meta.durationMs, 1200);
    });

    test('a CBR MP3 with no header estimates its duration', () async {
      // info_cbr.mp3's audio frames alone: 50 × 384 bytes at 128 kbps.
      final bytes = await File('$_fixtures/info_cbr.mp3').readAsBytes();
      final audio = Uint8List.sublistView(bytes, 960);
      final meta = await MetadataExtractor.fromBytes(
        audio,
        audio.length,
        'plain.mp3',
      );
      expect(meta.bitrate, 128000);
      expect(meta.durationMs, 1200);
    });

    test('an unknown extension yields empty metadata, not a throw', () async {
      final meta = await MetadataExtractor.fromBytes(
        Uint8List(100),
        100,
        'x.wav',
      );
      expect(meta.isEmpty, isTrue);
    });
  });

  // A big cover makes the `moov` box larger than 1 MB, and the reader steps
  // over the cover instead of holding it.
  group('ID3v2 as older taggers write it', () {
    List<int> text(String id, String s, {int flags = 0}) => [
      ...ascii.encode(id),
      ..._be32(s.length + 1),
      0, flags, 0, // frame flags, then latin1
      ...latin1.encode(s),
    ];
    Uint8List tag(List<int> body, {int version = 3, int flags = 0}) {
      final n = body.length;
      return Uint8List.fromList([
        ...ascii.encode('ID3'), version, 0, flags, //
        n >> 21 & 0x7F, n >> 14 & 0x7F, n >> 7 & 0x7F, n & 0x7F,
        ...body, ...List.filled(64, 0),
      ]);
    }

    List<int> unsynchronise(List<int> data) => [
      for (final (i, b) in data.indexed) ...[
        b,
        if (b == 0xFF &&
            (i + 1 == data.length || data[i + 1] == 0 || data[i + 1] >= 0xE0))
          0,
      ],
    ];
    Future<AudioMetadata> read(Uint8List file) =>
        MetadataExtractor.fromBytes(file, file.length, 'a.mp3');

    test('an unsynchronised tag', () async {
      final title = [
        ...ascii.encode('TIT2'), ..._be32(9), 0, 0, 1, //
        0xFF, 0xFE, 0x52, 0, 0xFF, 0, 0x6E, 0, // "Rÿn", UTF-16
      ];
      final meta = await read(
        tag(unsynchronise([...title, ...text('TPE1', 'Artist')]), flags: 0x80),
      );
      expect((meta.title, meta.artist), ('Rÿn', 'Artist'));
    });

    test('an extended header, and its flag without one', () async {
      final frames = [...text('TIT2', 'Title'), ...text('TPE1', 'Artist')];
      final extended = await read(
        tag([..._be32(6), 0, 0, 0, 0, 0, 0, ...frames], flags: 0x40),
      );
      expect((extended.title, extended.artist), ('Title', 'Artist'));
      final none = await read(tag(frames, flags: 0x40));
      expect((none.title, none.artist), ('Title', 'Artist'));
    });

    test('a genre by its number', () async {
      for (final (written, name) in [
        ('(17)', 'Rock'),
        ('17', 'Rock'),
        ('(17)Hard Rock', 'Hard Rock'),
        ('(4)(34)', 'Acid'),
        ('(191)', 'Psybient'),
        ('(999)', '(999)'),
        ('2 Tone', '2 Tone'),
      ]) {
        expect((await read(tag(text('TCON', written)))).genre, name);
      }
    });
  });

  test('of a field written more than once, the first is kept', () async {
    List<int> le32(int n) => _be32(n).reversed.toList();
    final comments = [
      for (final c in [
        'ARTIST=Corvane',
        'ARTIST=Dario Belm',
        'GENRE=Rock',
        'GENRE=Pop',
      ])
        utf8.encode(c),
    ];
    final block = [
      ...le32(0), ...le32(comments.length), //
      for (final c in comments) ...[...le32(c.length), ...c],
    ];
    final file = Uint8List.fromList([
      ...ascii.encode('fLaC'), 0x84, ..._be32(block.length).skip(1), //
      ...block, ...List.filled(16, 0),
    ]);
    final meta = await MetadataExtractor.fromBytes(file, file.length, 'a.flac');
    expect((meta.artist, meta.genre), ('Corvane', 'Rock'));
  });

  test('the tags beside a cover of several megabytes are read', () async {
    final file = await File('$_fixtures/alac_24.m4a').readAsBytes();
    final bytes = _withBigCover(file, 3 * 1024 * 1024);
    final meta = await MetadataExtractor.fromBytes(
      bytes,
      bytes.length,
      'big.m4a',
    );
    _expectTags(meta, releaseDate: '2024-11-25');
    expect(meta.bitDepth, 24);
    expect(meta.sampleRate, 48000);
  });

  test('a FLAC of empty blocks costs a bounded number of reads', () async {
    // Padding, of no length, up to the end of the file.
    final head = Uint8List(16)..setAll(0, [...'fLaC'.codeUnits, 1, 0, 0, 0]);
    var reads = 0;
    await MetadataExtractor.fromBytes(
      head,
      500 << 20,
      'x.flac',
      fallbackRead: (_, n) async {
        reads++;
        return Uint8List(n)..fillRange(0, 1, 1);
      },
    );
    expect(reads, lessThan(200));
  });

  test('no length written in an MP4 asks for more than there is', () async {
    final file = Uint8List(5000);
    file.setAll(0, [
      ..._be32(2000000000), ...'moov'.codeUnits, //
      ..._be32(1900000000), ...'mvhd'.codeUnits,
    ]);
    var most = 0;
    await MetadataExtractor.fromBytes(
      Uint8List(0),
      file.length,
      'x.m4a',
      fallbackRead: (at, n) async {
        if (n > most) most = n;
        return Uint8List.sublistView(file, at, min(at + n, file.length));
      },
    );
    expect(most, lessThanOrEqualTo(file.length));
  });
}

/// [file] with [extra] bytes added to its cover, and the boxes round it made
/// larger by as much. `moov` is the last box, so no sample moves.
Uint8List _withBigCover(Uint8List file, int extra) {
  final out = Uint8List.fromList(file);
  final sizes = ByteData.sublistView(out);
  var start = 0;
  var end = out.length;
  for (final name in ['moov', 'udta', 'meta', 'ilst', 'covr', 'data']) {
    while (String.fromCharCodes(out, start + 4, start + 8) != name) {
      start += sizes.getUint32(start);
    }
    final size = sizes.getUint32(start);
    end = start + size;
    sizes.setUint32(start, size + extra);
    // `meta` has a version and flags before its boxes.
    start += name == 'meta' ? 12 : 8;
  }
  return Uint8List(out.length + extra)
    ..setRange(0, end, out)
    ..setRange(end + extra, out.length + extra, out, end);
}
