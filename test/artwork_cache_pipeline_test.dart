// The server-scoped artwork cache, end to end:
//
// - ServerStoragePaths produces the expected sharded layout and creates the
//   directories.
// - CompositeTagCodec round-trips and dedups source order.
// - ArtworkCacheService.getOrFetch() works with a fake MusicService:
//   single-flight dedup, a negative cache entry on null bytes, none on a
//   transient error.
// - CompositeArtworkBlender produces a JPEG (not PNG) and is idempotent under
//   concurrent calls.
// - Every container of test/fixtures/audio/ goes from the file to a JPEG at the
//   sharded path.
//
// Tests touch the host filesystem via `path_provider` channel mocks
// so each test gets an isolated temp directory.

import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/models/composite_tag_codec.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_extractor.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/composite_artwork_blender.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'helpers/fake_music_service.dart';
import 'helpers/memory_path_provider.dart';

late Directory _tmpRoot;

/// Renders a deterministic NxN solid-colour PNG to use as a fake
/// "fetched artwork blob" in tests. PNG instead of JPEG so we can
/// verify the pipeline's JPEG re-encoding step on the SMB/Local
/// path (`deliversPreScaledArtwork=false`).
Uint8List _solidPng(int n, int r, int g, int b) {
  final image = img.Image(width: n, height: n);
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      image.setPixelRgba(x, y, r, g, b, 255);
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    _tmpRoot = installMemoryPathProvider(prefix: 'flumael_cache_test_');
    // Fresh statics for every test so neg cache + inflight maps don't
    // leak across cases (each test would otherwise inherit `noArtwork`
    // entries from earlier tests in the same isolate).
    ArtworkCacheService.debugResetNegCacheForTests();
  });

  tearDown(() {
    removeMemoryPathProvider(_tmpRoot);
  });

  // ServerStoragePaths joins with literal '/' even on Windows; Dart's
  // File API accepts both separators transparently. Tests normalise to
  // POSIX style before matching so the assertions stay portable.
  String norm(String s) => s.replaceAll(r'\', '/');

  group('ServerStoragePaths', () {
    test('songPath shards by first two chars of itemId', () async {
      final path = await ServerStoragePaths.songPath(
        'server-A',
        'abcd1234',
        'mp3',
      );
      expect(norm(path), endsWith('/ab/abcd1234.mp3'));
      expect(
        File(path).parent.existsSync(),
        isTrue,
        reason: 'shard dir should be auto-created',
      );
    });

    test('songPath single-char id falls back to "_" shard', () async {
      final path = await ServerStoragePaths.songPath('s', 'x', 'mp3');
      expect(norm(path), contains('/_/x.mp3'));
    });

    test('songPath strips a leading dot from extension', () async {
      final dotted = await ServerStoragePaths.songPath('s', 'aa1', '.flac');
      expect(dotted, endsWith('aa1.flac'));
      expect(dotted, isNot(contains('aa1..flac')));
    });

    test('artworkPath uses cacheRoot, songPath uses persistentRoot', () async {
      final song = await ServerStoragePaths.songPath('S', 'aa', 'mp3');
      final art = await ServerStoragePaths.artworkPath('S', 'aa');
      // The two roots must be distinct dirs — songs survive eviction,
      // artwork doesn't.
      expect(
        File(song).parent.parent.parent.path,
        isNot(equals(File(art).parent.parent.parent.path)),
      );
    });

    test('compositePath lives in `composites/` flat (no shard)', () async {
      final c = await ServerStoragePaths.compositePath('S', 'play1');
      expect(norm(c), contains('/composites/play1.jpg'));
    });

    test('deleteServer wipes both roots and clears the dir cache', () async {
      // Create artifacts in both roots.
      final song = await ServerStoragePaths.songPath('Z', 'aa', 'mp3');
      await File(song).writeAsBytes([0]);
      final art = await ServerStoragePaths.artworkPath('Z', 'aa');
      await File(art).writeAsBytes([0]);
      expect(File(song).existsSync(), isTrue);
      expect(File(art).existsSync(), isTrue);

      await ServerStoragePaths.deleteServer('Z');

      expect(File(song).existsSync(), isFalse);
      expect(File(art).existsSync(), isFalse);

      // After delete, the next songPath call must re-create the dir
      // — this validates that the in-memory dir cache was cleared
      // (otherwise the cache would still report the dir as "known
      // existing" and skip the mkdir).
      final fresh = await ServerStoragePaths.songPath('Z', 'aa', 'mp3');
      expect(File(fresh).parent.existsSync(), isTrue);
    });

    test('wipeArtworkForServer deletes only the cache subtree (NOT songs) '
        'and re-creates dirs on next access', () async {
      // Both kinds of artifact for the same server.
      final song = await ServerStoragePaths.songPath('W', 'aa', 'mp3');
      await File(song).writeAsBytes([1]);
      final art = await ServerStoragePaths.artworkPath('W', 'aa');
      await File(art).writeAsBytes([2]);
      expect(File(song).existsSync(), isTrue);
      expect(File(art).existsSync(), isTrue);

      final ok = await ServerStoragePaths.wipeArtworkForServer('W');
      expect(ok, isTrue);

      // Artwork tree gone, song tree untouched (the user's offline
      // downloads must NOT be wiped by an "image cache" clear).
      expect(File(art).existsSync(), isFalse);
      expect(
        File(song).existsSync(),
        isTrue,
        reason: 'wipeArtwork must not touch the persistentRoot songs tree',
      );

      // After wipe, next artwork write succeeds — proves the
      // _knownDirs invalidate ran. Without it, _ensureDir would skip
      // the mkdir, the parent shard would still be missing, and
      // writeAsBytes would fail with PathNotFoundException.
      final freshArt = await ServerStoragePaths.artworkPath('W', 'aa');
      await File(freshArt).writeAsBytes([3]);
      expect(File(freshArt).existsSync(), isTrue);
    });

    test(
      'wipeArtworkForServer is idempotent on a non-existent server',
      () async {
        final ok = await ServerStoragePaths.wipeArtworkForServer(
          'never-existed',
        );
        expect(
          ok,
          isTrue,
          reason: 'no-op on missing dir is success, not failure',
        );
      },
    );

    test(
      'wipeArtworkForServer + getOrFetch round-trip: write fresh after wipe',
      () async {
        // The sequence behind "Clear cache":
        //
        //   1. write artwork → the file lives at its sharded path and
        //      `_knownDirs` holds the shard's
        //   2. wipe the server's artwork dir (delete + invalidate)
        //   3. write again → the shard must be made again, or writeAsBytes
        //      fails with PathNotFoundException and _writeBytes returns null
        //      silently: a placeholder for good
        final svc = FakeMusicService(
          artworkProvider: (_) => _solidPng(64, 100, 100, 100),
        );
        final firstPath = await ArtworkCacheService.getOrFetch(
          service: svc,
          serverId: 'wipe-rr',
          itemId: 'item1',
        );
        expect(firstPath, isNotNull);
        expect(File(firstPath!).existsSync(), isTrue);

        await ServerStoragePaths.wipeArtworkForServer('wipe-rr');
        expect(File(firstPath).existsSync(), isFalse);

        // The next fetch must succeed — file written at the same
        // path, no PathNotFoundException, no silent null.
        final secondPath = await ArtworkCacheService.getOrFetch(
          service: svc,
          serverId: 'wipe-rr',
          itemId: 'item1',
        );
        expect(
          secondPath,
          isNotNull,
          reason:
              'wipeArtworkForServer must invalidate _knownDirs so '
              'the next mkdir runs and the write succeeds',
        );
        expect(secondPath, equals(firstPath));
        expect(File(secondPath!).existsSync(), isTrue);
      },
    );

    test(
      'wipeArtworkForServers iterates a list and invalidates each id',
      () async {
        // Create artwork for three servers.
        for (final id in ['A1', 'B1', 'C1']) {
          final p = await ServerStoragePaths.artworkPath(id, 'item1');
          await File(p).writeAsBytes([0]);
          expect(File(p).existsSync(), isTrue);
        }

        // Wipe two of three.
        await ServerStoragePaths.wipeArtworkForServers(['A1', 'C1']);

        // Wiped: A1 and C1.
        expect(
          File(
            await ServerStoragePaths.artworkPath('A1', 'item1'),
          ).existsSync(),
          isFalse,
        );
        expect(
          File(
            await ServerStoragePaths.artworkPath('C1', 'item1'),
          ).existsSync(),
          isFalse,
        );
        // BUT: artworkPath() recreates the shard dir as a side-effect.
        // Read the existing file separately.
        final cachedA1 = '${(await ServerStoragePaths.cacheRoot()).path}/A1';
        expect(
          Directory(cachedA1).existsSync(),
          isTrue,
          reason: 'shard dir should be recreated by the path call above',
        );

        // Untouched: B1.
        final bPath = await ServerStoragePaths.artworkPath('B1', 'item1');
        expect(
          File(bPath).existsSync(),
          isTrue,
          reason: 'B1 was not in the wipe list',
        );
      },
    );
  });

  group('CompositeTagCodec', () {
    test('build sorts source ids for stable cache keys', () {
      final a = CompositeTagCodec.build('p1', ['c', 'a', 'b']);
      final b = CompositeTagCodec.build('p1', ['b', 'c', 'a']);
      expect(
        a,
        equals(b),
        reason:
            'reorder of inputs must NOT change the tag — '
            'otherwise a server reorder would invalidate the composite',
      );
      expect(a, endsWith('?ids=a|b|c'));
      expect(a, startsWith('composite://p1'));
    });

    test('build skips empty ids', () {
      final tag = CompositeTagCodec.build('p1', ['x', '', 'y']);
      expect(tag, endsWith('?ids=x|y'));
    });

    test('the composite id changes when the SOURCES change', () {
      // `CompositeArtworkBlender.cachedPath` is a pure file check on
      // `<cache>/<serverId>/composites/<compositeId>.jpg`, so the compositeId
      // IS the whole cache key. Keyed on the entity alone, a blend made of the
      // wrong albums would go on being served after the right ones came back.
      final before =
          CompositeTagCodec.parse(
                CompositeTagCodec.build('genre-7', ['a', 'b', 'c', 'd']),
                serverId: 'S',
              )!
              as CompositeArtworkRef;
      final after =
          CompositeTagCodec.parse(
                CompositeTagCodec.build('genre-7', ['a', 'b', 'c', 'e']),
                serverId: 'S',
              )!
              as CompositeArtworkRef;

      expect(
        after.compositeId,
        isNot(before.compositeId),
        reason:
            'same entity, different sources — the on-disk blend must get '
            'a new filename or the stale one is served forever',
      );
      expect(before.compositeId, startsWith('genre-7'));
    });

    test('a reorder of the same sources does NOT re-blend', () {
      // The other half of the contract, and the reason `build` sorts:
      // a server-side reorder must keep the identical filename, or every
      // list response would mint a fresh JPEG and re-run the isolate.
      final a =
          CompositeTagCodec.parse(
                CompositeTagCodec.build('g', ['c', 'a', 'b']),
                serverId: 'S',
              )!
              as CompositeArtworkRef;
      final b =
          CompositeTagCodec.parse(
                CompositeTagCodec.build('g', ['b', 'c', 'a']),
                serverId: 'S',
              )!
              as CompositeArtworkRef;
      expect(a.compositeId, b.compositeId);
    });

    test('the composite id stays usable as a filename', () {
      // It is interpolated straight into a path by
      // `ServerStoragePaths.compositePath`.
      final id =
          (CompositeTagCodec.parse(
                    CompositeTagCodec.build('10325', ['x', 'y']),
                    serverId: 'S',
                  )!
                  as CompositeArtworkRef)
              .compositeId;
      expect(RegExp(r'^[A-Za-z0-9._~-]+$').hasMatch(id), isTrue, reason: id);
    });

    test('parse round-trips into a CompositeArtworkRef', () {
      final tag = CompositeTagCodec.build('p1', ['x', 'y']);
      final ref = CompositeTagCodec.parse(tag, serverId: 'S');
      expect(ref, isA<CompositeArtworkRef>());
      final c = ref as CompositeArtworkRef;
      expect(c.serverId, 'S');
      expect(c.compositeId, startsWith('p1'));
      expect(c.sourceItemIds, equals(['x', 'y']));
    });

    test('parse rejects malformed tags as null (not throw)', () {
      expect(CompositeTagCodec.parse('not a composite', serverId: 'S'), isNull);
      expect(
        CompositeTagCodec.parse('composite://?ids=a', serverId: 'S'),
        isNull,
        reason: 'empty compositeId',
      );
      expect(
        CompositeTagCodec.parse('composite://p1', serverId: 'S'),
        isNull,
        reason: 'missing ?ids= sep',
      );
      expect(
        CompositeTagCodec.parse('composite://p1?ids=', serverId: 'S'),
        isNull,
        reason: 'no ids',
      );
    });

    test('isCompositeTag is true only for composite:// prefix', () {
      expect(CompositeTagCodec.isCompositeTag(null), isFalse);
      expect(CompositeTagCodec.isCompositeTag(''), isFalse);
      expect(CompositeTagCodec.isCompositeTag('http://x'), isFalse);
      expect(CompositeTagCodec.isCompositeTag('composite://p?ids=a'), isTrue);
    });
  });

  group('ArtworkCacheService.getOrFetch', () {
    test('saves bytes and returns the resolved sharded path', () async {
      final svc = FakeMusicService(
        artworkProvider: (_) => _solidPng(64, 200, 0, 0),
      );
      final path = await ArtworkCacheService.getOrFetch(
        service: svc,
        serverId: 'srv',
        itemId: 'item-AAAA',
      );
      expect(path, isNotNull);
      expect(norm(path!), endsWith('/it/item-AAAA.jpg'));
      expect(File(path).existsSync(), isTrue);
      // SMB/Local path: file is re-encoded JPEG via _compressArtwork.
      // Cheap structural check: JPEG SOI marker.
      final bytes = await File(path).readAsBytes();
      expect(bytes[0], 0xFF);
      expect(bytes[1], 0xD8);
    });

    test('cache hit short-circuits without invoking the service', () async {
      var calls = 0;
      final svc = FakeMusicService(
        artworkProvider: (_) {
          calls++;
          return _solidPng(64, 200, 0, 0);
        },
      );
      // Prime the cache.
      await ArtworkCacheService.getOrFetch(
        service: svc,
        serverId: 'srv',
        itemId: 'aa1',
      );
      expect(calls, 1);
      // Second call must NOT hit the service — file already on disk.
      await ArtworkCacheService.getOrFetch(
        service: svc,
        serverId: 'srv',
        itemId: 'aa1',
      );
      expect(calls, 1, reason: 'cache hit must short-circuit');
    });

    test('null bytes write a negative cache entry; second call is null '
        'WITHOUT calling the service', () async {
      var calls = 0;
      final svc = FakeMusicService(
        artworkProvider: (_) {
          calls++;
          return null;
        },
      );
      final r1 = await ArtworkCacheService.getOrFetch(
        service: svc,
        serverId: 'srv',
        itemId: 'aa2',
      );
      expect(r1, isNull);
      expect(calls, 1);
      expect(
        await ArtworkCacheService.isKnownMissing(
          serverId: 'srv',
          itemId: 'aa2',
        ),
        isTrue,
      );
      final r2 = await ArtworkCacheService.getOrFetch(
        service: svc,
        serverId: 'srv',
        itemId: 'aa2',
      );
      expect(r2, isNull);
      expect(calls, 1, reason: 'negative cache must skip the second fetch');
    });

    test('an old "no cover" does not hide the one the server names now, and '
        'a named one that did not come is not a "no"', () async {
      Uint8List? answer;
      var calls = 0;
      final svc = FakeMusicService(
        artworkProvider: (_) {
          calls++;
          return answer;
        },
      );
      Future<String?> ask([String? version]) => ArtworkCacheService.getOrFetch(
        service: svc,
        serverId: 'srv',
        itemId: 'aa9',
        version: version,
      );
      // An album still being imported: no cover yet, then one that the server
      // names before it can give it.
      expect(await ask(), isNull);
      expect(await ask('1'), isNull);
      expect(await ask('1'), isNull);
      expect(calls, 2);
      answer = _solidPng(8, 1, 2, 3);
      expect(await ask('2'), isNotNull);
      expect(calls, 3);
    });

    test('ArtworkTransientException skips the negative cache', () async {
      var calls = 0;
      final svc = FakeMusicService(
        artworkProvider: (_) {
          calls++;
          throw const ArtworkTransientException('flaky network');
        },
      );
      final r1 = await ArtworkCacheService.getOrFetch(
        service: svc,
        serverId: 'srv',
        itemId: 'aa3',
      );
      expect(r1, isNull);
      expect(calls, 1);
      // Critical: NOT in negative cache, so the next call retries.
      expect(
        await ArtworkCacheService.isKnownMissing(
          serverId: 'srv',
          itemId: 'aa3',
        ),
        isFalse,
        reason: 'transient errors must NOT poison the neg cache',
      );
      await ArtworkCacheService.getOrFetch(
        service: svc,
        serverId: 'srv',
        itemId: 'aa3',
      );
      expect(
        calls,
        2,
        reason: 'second call must retry after a transient error',
      );
    });

    test('concurrent callers for the same itemId share one fetch', () async {
      var calls = 0;
      final svc = FakeMusicService(
        artworkProvider: (_) async {
          calls++;
          // Synthetic "slow" backend so the second caller arrives
          // while the first is still inflight.
          await Future.delayed(const Duration(milliseconds: 50));
          return _solidPng(64, 0, 200, 0);
        },
      );
      final futures = List.generate(
        5,
        (_) => ArtworkCacheService.getOrFetch(
          service: svc,
          serverId: 'srv',
          itemId: 'aa4',
        ),
      );
      final results = await Future.wait(futures);
      expect(
        calls,
        1,
        reason: '5 concurrent callers must dedup to 1 backend call',
      );
      for (final r in results) {
        expect(r, isNotNull);
        expect(File(r!).existsSync(), isTrue);
      }
      // All resolved paths point at the same file.
      expect(results.toSet().length, 1);
    });

    test('negative cache LRU cap evicts oldest entries past the limit', () async {
      // Drive the negative cache past _negCacheMaxEntries (8000) and
      // verify the OLDEST entry has been evicted while the NEWEST
      // ones remain. We can't observe the internal list directly so
      // we drive it through the public isKnownMissing API.
      final svc = FakeMusicService(artworkProvider: (_) => null);

      // Add 8005 confirmed-negative entries on the same server. Each
      // null-bytes call writes one entry with timestamp = now().
      // Adding 8005 means: entries 0–4 should be evicted (oldest),
      // entries 5–8004 retained.
      const int total = 8005;
      const int cap = 8000;
      const String srv = 'lru-test';

      for (var i = 0; i < total; i++) {
        await ArtworkCacheService.getOrFetch(
          service: svc,
          serverId: srv,
          itemId: 'item-$i',
        );
      }

      // The 5 oldest entries (0..4) should be evicted.
      for (var i = 0; i < total - cap; i++) {
        expect(
          await ArtworkCacheService.isKnownMissing(
            serverId: srv,
            itemId: 'item-$i',
          ),
          isFalse,
          reason:
              'item-$i should have been evicted (entry ${total - cap} from oldest)',
        );
      }
      // A spread of newer entries should still be cached.
      for (final i in [total - cap, total - cap + 100, total - 1]) {
        expect(
          await ArtworkCacheService.isKnownMissing(
            serverId: srv,
            itemId: 'item-$i',
          ),
          isTrue,
          reason: 'item-$i should still be in the cache',
        );
      }
    }, timeout: const Timeout(Duration(seconds: 60)));

    test(
      'deliversPreScaledArtwork=true skips client-side recompression',
      () async {
        // Pre-build a tiny "already compressed" JPEG to pass through.
        final preScaled = Uint8List.fromList(
          img.encodeJpg(
            img.Image(width: 16, height: 16)..clear(img.ColorRgb8(0, 0, 200)),
            quality: 50,
          ),
        );
        final svc = FakeMusicService(
          artworkProvider: (_) => preScaled,
          preScaled: true,
        );
        final path = await ArtworkCacheService.getOrFetch(
          service: svc,
          serverId: 'srv',
          itemId: 'aa5',
        );
        expect(path, isNotNull);
        final saved = await File(path!).readAsBytes();
        // Must be byte-identical to the input (no decode/re-encode).
        expect(saved, equals(preScaled));
      },
    );
  });

  group('CompositeArtworkBlender', () {
    test(
      'blends 4 source paths into a single JPEG at the composite path',
      () async {
        // Produce four source jpegs at the cache layout.
        final paths = <String>[];
        for (final c in [
          [200, 0, 0],
          [0, 200, 0],
          [0, 0, 200],
          [200, 200, 0],
        ]) {
          final id = 'src${paths.length}';
          final p = await ServerStoragePaths.artworkPath('srv', id);
          await File(p).writeAsBytes(
            img.encodeJpg(
              img.Image(width: 256, height: 256)
                ..clear(img.ColorRgb8(c[0], c[1], c[2])),
            ),
          );
          paths.add(p);
        }

        final out = await CompositeArtworkBlender.generateAndSave(
          serverId: 'srv',
          compositeId: 'comp1',
          sourcePaths: paths,
        );
        expect(out, isNotNull);
        expect(norm(out!), endsWith('/composites/comp1.jpg'));
        final bytes = await File(out).readAsBytes();
        // JPEG SOI: no PNG bytes under a `.jpg` extension.
        expect(bytes[0], 0xFF);
        expect(bytes[1], 0xD8);
        // Decode + size sanity.
        final decoded = img.decodeImage(bytes);
        expect(decoded, isNotNull);
        expect(decoded!.width, artworkCacheSize);
        expect(decoded.height, artworkCacheSize);
      },
    );

    test(
      'concurrent generateAndSave for the same compositeId dedups',
      () async {
        final src = await ServerStoragePaths.artworkPath('srv', 'srcONE');
        await File(src).writeAsBytes(
          img.encodeJpg(
            img.Image(width: 64, height: 64)..clear(img.ColorRgb8(50, 50, 50)),
          ),
        );

        final results = await Future.wait([
          for (var i = 0; i < 4; i++)
            CompositeArtworkBlender.generateAndSave(
              serverId: 'srv',
              compositeId: 'comp-race',
              sourcePaths: [src],
            ),
        ]);
        expect(
          results.toSet().length,
          1,
          reason: 'all concurrent calls must resolve to the same path',
        );
        // Verify the output is a single, valid JPEG (not torn by a
        // racing rename).
        final bytes = await File(results.first!).readAsBytes();
        expect(img.decodeImage(bytes), isNotNull);
      },
    );

    test('cachedPath returns the path on hit, null on miss', () async {
      expect(
        await CompositeArtworkBlender.cachedPath(
          serverId: 'srv',
          compositeId: 'no-such',
        ),
        isNull,
      );
      // Manually create the file at the composite path.
      final p = await ServerStoragePaths.compositePath('srv', 'pre-baked');
      await File(p).writeAsBytes(
        img.encodeJpg(
          img.Image(width: 32, height: 32)..clear(img.ColorRgb8(0, 0, 0)),
        ),
      );
      expect(
        await CompositeArtworkBlender.cachedPath(
          serverId: 'srv',
          compositeId: 'pre-baked',
        ),
        equals(p),
      );
    });
  });

  group('End-to-end with the synthetic fixtures', () {
    // test/fixtures/audio/ (tool/make_audio_fixtures.py): every container
    // the SMB/Local path can hand the pipeline, each with the same 16×16
    // cover. Always present, so this path runs on a fresh clone.
    const fixtures = [
      'id3v23.mp3',
      'id3v24.mp3',
      'adts_id3.aac',
      'moov_at_end.m4a',
      'alac_24.m4a',
      'tags.flac',
      'tags.ogg',
      'tags.opus',
    ];
    for (final name in fixtures) {
      test('$name: extract → getOrFetch → a decodable JPEG on disk', () async {
        final extracted = await ArtworkExtractor.fromLocalFile(
          'test/fixtures/audio/$name',
        );
        expect(extracted, isNotNull);
        final svc = FakeMusicService(artworkProvider: (_) => extracted);
        final path = await ArtworkCacheService.getOrFetch(
          service: svc,
          serverId: 'fixture-srv',
          itemId: 'fixture-$name',
        );
        expect(path, isNotNull);
        final saved = await File(path!).readAsBytes();
        expect(saved.sublist(0, 2), [0xFF, 0xD8]);
        final decoded = img.decodeImage(saved);
        expect(decoded, isNotNull);
        // 16×16 is never upscaled.
        expect(decoded!.width, 16);
        expect(decoded.height, 16);
      });
    }
  });

  group('Negative cache', () {
    test(
      'forgetMissing(serverId:) only drops entries for that server',
      () async {
        final svc = FakeMusicService(artworkProvider: (_) => null);
        // Memo as missing on TWO servers.
        await ArtworkCacheService.getOrFetch(
          service: svc,
          serverId: 'A',
          itemId: 'item1',
        );
        await ArtworkCacheService.getOrFetch(
          service: svc,
          serverId: 'B',
          itemId: 'item1',
        );
        expect(
          await ArtworkCacheService.isKnownMissing(
            serverId: 'A',
            itemId: 'item1',
          ),
          isTrue,
        );
        expect(
          await ArtworkCacheService.isKnownMissing(
            serverId: 'B',
            itemId: 'item1',
          ),
          isTrue,
        );

        ArtworkCacheService.forgetMissing(serverId: 'A');
        expect(
          await ArtworkCacheService.isKnownMissing(
            serverId: 'A',
            itemId: 'item1',
          ),
          isFalse,
        );
        expect(
          await ArtworkCacheService.isKnownMissing(
            serverId: 'B',
            itemId: 'item1',
          ),
          isTrue,
          reason: 'B must be untouched — scoped forget is the whole point',
        );
      },
    );
  });
}
