// A cover replaced on the server must replace the one on disk.
//
// `SingleArtworkRef(serverId, itemId)` names one cache file whatever the server
// does to the picture. The ref carries the server's stamp (`version`),
// `ArtworkVersions` remembers which stamp each file was fetched under, and a
// different one is a miss: one refetch, an atomic replace at the same path,
// fresh bytes (a new `Uint8List`, so a fresh decode).

import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_versions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_music_service.dart';
import 'helpers/memory_path_provider.dart';

late Directory _tmpRoot;

/// A pre-scaled backend (Plex/Jellyfin): bytes are stored as they come, so
/// what is on disk can be compared with what the server answered.
/// [cover] is what the server holds now; every answer is a new buffer.
FakeMusicService _server(List<int> Function() cover) => FakeMusicService(
  preScaled: true,
  artworkProvider: (_) => Uint8List.fromList(cover()),
);

Future<String?> _fetch(FakeMusicService svc, {String? version}) =>
    ArtworkCacheService.getOrFetch(
      service: svc,
      serverId: 'srv',
      itemId: 'album1',
      version: version,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    _tmpRoot = installMemoryPathProvider(prefix: 'flumael_artwork_version_');
    ArtworkCacheService.debugResetNegCacheForTests();
  });
  tearDown(() => removeMemoryPathProvider(_tmpRoot));

  group('ArtworkCacheService with versions', () {
    test('a new version refetches once and replaces the file', () async {
      var cover = [1, 1, 1];
      final svc = _server(() => cover);
      final path = await _fetch(svc, version: 'v1');
      expect(File(path!).readAsBytesSync(), [1, 1, 1]);

      cover = [2, 2, 2];
      expect(await _fetch(svc, version: 'v2'), path, reason: 'same path');
      expect(svc.artworkCalls, hasLength(2));
      expect(svc.artworkVersions.last, 'v2', reason: 'sent to the server');
      expect(File(path).readAsBytesSync(), [2, 2, 2]);

      // Settled: v2 is a hit from now on.
      await _fetch(svc, version: 'v2');
      expect(svc.artworkCalls, hasLength(2));
      expect(
        await ArtworkCacheService.cachedPath(
          serverId: 'srv',
          itemId: 'album1',
          version: 'v2',
        ),
        path,
      );
    });

    test('the same version, or none, never refetches', () async {
      final svc = _server(() => [1]);
      await _fetch(svc, version: 'v1');
      await _fetch(svc, version: 'v1');
      await _fetch(svc);
      expect(svc.artworkCalls, hasLength(1));
    });

    test('a file cached with no version is adopted, not refetched', () async {
      final svc = _server(() => [1]);
      await _fetch(svc); // a file with no known version
      await _fetch(svc, version: 'v1');
      expect(svc.artworkCalls, hasLength(1));
      expect(ArtworkVersions.debugVersionsOf('srv album1'), ['v1']);
      await _fetch(svc, version: 'v2');
      expect(svc.artworkCalls, hasLength(2), reason: 'a later change counts');
    });

    test('an older version seen after a change does not refetch', () async {
      // A persisted queue or snapshot still carries v1 while fresh lists
      // carry v2: the two must not take turns refetching.
      final svc = _server(() => [1]);
      await _fetch(svc, version: 'v1');
      await _fetch(svc, version: 'v2');
      await _fetch(svc, version: 'v1');
      await _fetch(svc, version: 'v2');
      expect(svc.artworkCalls, hasLength(2));
    });

    test('concurrent callers with the new version share one fetch', () async {
      final svc = FakeMusicService(
        preScaled: true,
        artworkProvider: (_) async {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          return Uint8List.fromList([9]);
        },
      );
      await _fetch(svc, version: 'v1');
      final paths = await Future.wait([
        for (var i = 0; i < 5; i++) _fetch(svc, version: 'v2'),
      ]);
      expect(svc.artworkCalls, hasLength(2));
      expect(paths.toSet(), hasLength(1));
    });

    test('a transient failure keeps serving the outdated file', () async {
      var down = false;
      final svc = FakeMusicService(
        preScaled: true,
        artworkProvider: (_) {
          if (down) throw const ArtworkTransientException('offline');
          return Uint8List.fromList([1]);
        },
      );
      final path = await _fetch(svc, version: 'v1');
      down = true;
      expect(await _fetch(svc, version: 'v2'), path, reason: 'not a blank');
      expect(File(path!).readAsBytesSync(), [1]);
      expect(
        await ArtworkCacheService.isKnownMissing(
          serverId: 'srv',
          itemId: 'album1',
        ),
        isFalse,
      );
      down = false;
      await _fetch(svc, version: 'v2');
      expect(svc.artworkCalls, hasLength(3), reason: 'retried once back');
    });

    test('a cover the server took away is deleted', () async {
      var cover = <int>[1];
      final svc = _server(() => cover);
      final path = await _fetch(svc, version: 'v1');
      cover = [];
      expect(await _fetch(svc, version: 'v2'), isNull);
      expect(File(path!).existsSync(), isFalse);
    });

    test('the memo survives a restart', () async {
      final svc = _server(() => [1]);
      await _fetch(svc, version: 'v1');
      await ArtworkVersions.debugFlush();
      ArtworkVersions.debugReset();
      await _fetch(svc, version: 'v1');
      expect(svc.artworkCalls, hasLength(1));
      await _fetch(svc, version: 'v2');
      expect(svc.artworkCalls, hasLength(2), reason: 'v1 was remembered');
    });

    test('Clear cache (forgetMissing) drops the versions', () async {
      final svc = _server(() => [1]);
      await _fetch(svc, version: 'v1');
      ArtworkCacheService.forgetMissing(serverId: 'srv');
      expect(ArtworkVersions.debugVersionsOf('srv album1'), isNull);
    });
  });

  group('artworkBytesProvider with versions', () {
    test('a new version reads new bytes, and the unversioned entry '
        'follows', () async {
      var cover = [1, 1];
      final svc = _server(() => cover);
      final container = ProviderContainer(
        overrides: [
          currentServerIdProvider.overrideWithValue('srv'),
          musicServiceProvider.overrideWithValue(svc),
          catalogueServiceProvider.overrideWithValue(svc),
        ],
      );
      addTearDown(container.dispose);
      const plain = ArtworkRef(serverId: 'srv', itemId: 'album1');
      const v1 = ArtworkRef(serverId: 'srv', itemId: 'album1', version: 'v1');
      const v2 = ArtworkRef(serverId: 'srv', itemId: 'album1', version: 'v2');
      // Listened to (kept alive) one after another, as widgets coming on
      // screen at different times.
      Future<Uint8List?> read(ArtworkRef r) {
        container.listen(artworkBytesProvider(r), (_, _) {});
        return container.read(artworkBytesProvider(r).future);
      }

      final plainBytes = await read(plain);
      final v1Bytes = await read(v1);
      expect(v1Bytes, [1, 1]);
      expect(svc.artworkCalls, hasLength(1));

      cover = [2, 2];
      final v2Bytes = await read(v2);
      expect(v2Bytes, [2, 2]);
      expect(identical(v2Bytes, v1Bytes), isFalse);
      expect(svc.artworkCalls, hasLength(2));

      // The unversioned entry (composites, the For You fan) is rebuilt.
      await pumpEventQueue();
      final plainAfter = await read(plain);
      expect(plainAfter, [2, 2]);
      expect(identical(plainAfter, plainBytes), isFalse);
      expect(svc.artworkCalls, hasLength(2), reason: 'no fetch of its own');
    });
  });

  group('the large copy', () {
    Future<String?> large(FakeMusicService? svc, {String? version}) =>
        ArtworkCacheService.getOrFetchLarge(
          service: svc,
          serverId: 'srv',
          itemId: 'album1',
          version: version,
        );

    test('is asked for once, beside the cover', () async {
      final svc = _server(() => [1])
        ..largeProvider = (_) => Uint8List.fromList([9, 9]);
      final kept = await _fetch(svc, version: 'v1');
      final path = await large(svc, version: 'v1');
      expect(path, isNot(kept));
      expect(File(path!).readAsBytesSync(), [9, 9]);
      expect(await large(svc, version: 'v1'), path);
      expect(svc.largeCalls, hasLength(1));
      expect(await large(null), path, reason: 'on disk, with no server');
      expect(File(kept!).readAsBytesSync(), [1]);
    });

    test('goes with the cover it is a copy of', () async {
      final svc = _server(() => [1])
        ..largeProvider = (_) => Uint8List.fromList([9]);
      await _fetch(svc, version: 'v1');
      final path = await large(svc, version: 'v1');
      await _fetch(svc, version: 'v2');
      expect(File(path!).existsSync(), isFalse);

      await large(svc, version: 'v2');
      expect(File(path).existsSync(), isTrue);
      await ArtworkCacheService.forgetCover('srv', 'album1');
      expect(File(path).existsSync(), isFalse);
    });

    test('that does not come is asked for again, and hides nothing', () async {
      final svc = _server(() => [1]);
      final kept = await _fetch(svc);
      expect(await large(svc), isNull);
      svc.largeProvider = (_) => throw const ArtworkTransientException('away');
      expect(await large(svc), isNull);
      expect(await _fetch(svc), kept);
      svc.largeProvider = (_) => Uint8List.fromList([9]);
      expect(await large(svc), isNotNull);
    });
  });
}
