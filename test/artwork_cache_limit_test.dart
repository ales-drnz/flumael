// The artwork cache's limit, by use (`ArtworkCacheLimit`,
// `artworkCacheLimitProvider`), the composites' negative memo, the offline
// cover served through the pipeline and the negative cache's off-isolate
// save.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_limit.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_path_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/composite_artwork_blender.dart';
import 'package:flumael/infrastructure/storage/artwork_limit_provider.dart';
import 'package:flumael/infrastructure/storage/cache_settings_provider.dart';
import 'package:flumael/infrastructure/storage/file_use.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_music_service.dart';
import 'helpers/memory_path_provider.dart';

const _server = 'aaaaaaaa-1111-4222-8333-444444444444';

class _FixedController extends MusicServiceController {
  @override
  MusicServiceControllerState build() {
    const s = MusicServer(id: _server, name: 's', url: 'x', type: 'offline');
    return const MusicServiceControllerState(
      servers: [s],
      currentServer: s,
      deviceId: 'd',
    );
  }
}

Future<File> _cover(String id, {int kb = 100, DateTime? modified}) async {
  final f = File(await ServerStoragePaths.artworkPath(_server, id));
  await f.writeAsBytes(Uint8List(kb * 1024));
  if (modified != null) f.setLastModifiedSync(modified);
  return f;
}

/// Resolves [ref] the way a mounted widget does: listened to, so the
/// auto-dispose entry lives through its awaits.
Future<String?> _resolve(ProviderContainer c, ArtworkRef ref) {
  final sub = c.listen(artworkPathProvider(ref), (_, _) {});
  addTearDown(sub.close);
  return c.read(artworkPathProvider(ref).future);
}

/// Waits for the not-awaited touch of [touchIfStale] to land.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUp(() {
    tmp = installMemoryPathProvider(prefix: 'flumael_art_limit_');
    ArtworkCacheService.debugResetNegCacheForTests();
    CompositeArtworkBlender.forgetMissing();
  });
  tearDown(() => removeMemoryPathProvider(tmp));

  Future<List<Directory>> serverDirs() async => [
    Directory('${(await ServerStoragePaths.cacheRoot()).path}/$_server'),
  ];

  group('access is recorded in the mtime', () {
    test('a hit moves a stale cover to now', () async {
      final f = await _cover('albumA', modified: DateTime(2020));
      expect(
        await ArtworkCacheService.cachedPath(
          serverId: _server,
          itemId: 'albumA',
        ),
        f.path,
      );
      await _settle();
      expect(
        DateTime.now().difference(f.lastModifiedSync()),
        lessThan(const Duration(minutes: 1)),
      );
    });

    test('a hit within a day writes nothing', () async {
      final recent = DateTime.now().subtract(const Duration(hours: 3));
      final f = await _cover('albumB', modified: recent);
      await ArtworkCacheService.getOrFetch(
        service: FakeMusicService(),
        serverId: _server,
        itemId: 'albumB',
      );
      await _settle();
      expect(
        f.lastModifiedSync().difference(recent).inSeconds.abs(),
        lessThan(2),
      );
    });

    test('recordPlay touches a file and ignores a missing one', () async {
      final f = File('${tmp.path}/song.mp3')..writeAsBytesSync([1]);
      f.setLastModifiedSync(DateTime(2021));
      await recordPlay(f.path);
      await recordPlay('${tmp.path}/nope.mp3');
      await _settle();
      expect(f.lastModifiedSync().year, DateTime.now().year);
    });
  });

  group('ArtworkCacheLimit.enforce', () {
    test('evicts the least recently SHOWN, not the oldest written', () async {
      // Written on four days; the oldest is shown again today. By write time it
      // would be the first to go, though the most played covers are often the
      // first fetched.
      final files = [
        for (var i = 0; i < 4; i++)
          await _cover('cover$i', kb: 400, modified: DateTime(2020, 1, i + 1)),
      ];
      await ArtworkCacheService.cachedPath(serverId: _server, itemId: 'cover0');
      await _settle();

      final usage = await ArtworkCacheLimit.enforce(
        serverDirs: await serverDirs(),
        limitMb: 1,
      );

      expect(files.map((f) => f.existsSync()).toList(), [
        true, // shown today
        false,
        false,
        true,
      ]);
      expect(usage.deleted, 2);
      expect(usage.count, 2);
      expect(usage.bytes, 800 * 1024);
    });

    test('an over-limit pass goes down to the low-water mark', () async {
      for (var i = 0; i < 10; i++) {
        await _cover('c$i', modified: DateTime(2020, 1, i + 1));
      }
      // No limit: the pass only measures.
      final usage = await ArtworkCacheLimit.enforce(
        serverDirs: await serverDirs(),
        limitMb: 0,
      );
      expect(usage.count, 10);
      expect(usage.deleted, 0);

      // 2000 KB against 1 MB: down to 90 % of it (921 KB) — nine covers,
      // not ten (1000 KB, just under the limit itself).
      for (var i = 10; i < 20; i++) {
        await _cover('c$i', modified: DateTime(2020, 2, i));
      }
      final after = await ArtworkCacheLimit.enforce(
        serverDirs: await serverDirs(),
        limitMb: 1,
      );
      expect(after.bytes, lessThanOrEqualTo((1024 * 1024 * 0.9).floor()));
      expect(after.count, 9);
    });

    test('a cover left half written goes, one being written stays', () async {
      final cover = await _cover('c0');
      final dead = File('${cover.path}.3fa2b1.tmp')..writeAsBytesSync([1]);
      dead.setLastModifiedSync(DateTime(2020));
      final now = File('${cover.path}.77.tmp')..writeAsBytesSync([1]);
      final other = File('${cover.parent.path}/notes.tmp')
        ..writeAsBytesSync([1])
        ..setLastModifiedSync(DateTime(2020));
      final usage = await ArtworkCacheLimit.enforce(
        serverDirs: await serverDirs(),
        limitMb: 1,
      );
      expect(dead.existsSync(), isFalse);
      expect(now.existsSync(), isTrue);
      expect(other.existsSync(), isTrue);
      expect(usage.count, 1);
    });

    test('large copies keep to their share, and are not covers more', () async {
      for (var i = 0; i < 3; i++) {
        await _cover('c$i', modified: DateTime(2019, 1, i + 1));
      }
      final large = <File>[];
      for (var i = 0; i < 4; i++) {
        final f = File(
          await ServerStoragePaths.largeArtworkPath(_server, 'c$i'),
        );
        await f.writeAsBytes(Uint8List(100 * 1024));
        f.setLastModifiedSync(DateTime(2020, 1, i + 1));
        large.add(f);
      }
      final usage = await ArtworkCacheLimit.enforce(
        serverDirs: await serverDirs(),
        limitMb: 1,
      );
      // 700 KB of 1 MB: nothing but the large ones over a quarter of it goes,
      // though the covers were shown longer ago.
      expect(large.map((f) => f.existsSync()), [false, false, true, true]);
      expect(usage.count, 3);
      expect(usage.deleted, 0);
      expect(usage.bytes, 500 * 1024);
    });

    test('temporary files and other extensions are not covers', () async {
      final cover = await _cover('albumX');
      final folder = Directory('${cover.parent.path}/b.d')..createSync();
      for (final path in [
        '${cover.path}.1a2b.tmp',
        '${cover.parent.path}/x.json',
        '${folder.path}/noext',
      ]) {
        File(path).writeAsBytesSync([1]);
      }
      final usage = await ArtworkCacheLimit.enforce(
        serverDirs: await serverDirs(),
        limitMb: 0,
      );
      expect(usage.count, 1);
    });
  });

  group('artworkCacheLimitProvider', () {
    late Duration startup;
    late Duration write;

    /// Completes when the provider's next pass has finished. A fixed delay is
    /// not enough under load: the pass may not have run yet.
    Future<void> nextPass() {
      final done = Completer<void>();
      artworkLimitPassed = () {
        if (!done.isCompleted) done.complete();
      };
      return done.future.timeout(const Duration(seconds: 10));
    }

    setUp(() {
      startup = artworkLimitStartupDelay;
      write = artworkLimitWriteDelay;
      artworkLimitScheduling = true;
      artworkLimitStartupDelay = const Duration(milliseconds: 20);
      artworkLimitWriteDelay = const Duration(milliseconds: 20);
    });
    tearDown(() {
      artworkLimitPassed = null;
      artworkLimitScheduling = false;
      artworkLimitStartupDelay = startup;
      artworkLimitWriteDelay = write;
    });

    Future<ProviderContainer> boot() async {
      final c = ProviderContainer(
        overrides: [
          coversLimitMbProvider.overrideWithValue(1),
          musicServiceControllerProvider.overrideWith(_FixedController.new),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    Future<int> countCovers() async => (await ArtworkCacheLimit.enforce(
      serverDirs: await serverDirs(),
      limitMb: 0,
    )).count;

    test('runs after launch, without the CacheController', () async {
      for (var i = 0; i < 4; i++) {
        await _cover('l$i', kb: 400, modified: DateTime(2020, 1, i + 1));
      }
      final c = await boot();
      final pass = nextPass();
      c.read(artworkCacheLimitProvider);
      await pass;
      expect(await countCovers(), 2);
    });

    test('runs again once enough covers were written', () async {
      final c = await boot();
      final launch = nextPass();
      c.read(artworkCacheLimitProvider);
      await launch;
      // Over the limit only now, after the launch pass.
      for (var i = 0; i < 4; i++) {
        await _cover('w$i', kb: 400, modified: DateTime(2020, 1, i + 1));
      }
      for (var i = 0; i < ArtworkCacheLimit.writesPerEnforce - 1; i++) {
        ArtworkCacheLimit.noteWrite();
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(await countCovers(), 4, reason: 'one write short of a pass');

      final pass = nextPass();
      ArtworkCacheLimit.noteWrite();
      await pass;
      expect(await countCovers(), 2);
    });
  });

  group('composite negative memo', () {
    ProviderContainer container(FakeMusicService service) {
      final c = ProviderContainer(
        overrides: [
          currentServerIdProvider.overrideWithValue(_server),
          musicServiceProvider.overrideWithValue(service),
          catalogueServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    const composite = ArtworkRef.composite(
      serverId: _server,
      compositeId: 'pl1~abc',
      sourceItemIds: ['s1', 's2'],
    );

    test('sources with no cover: remembered, not asked again', () async {
      final service = FakeMusicService();
      final c1 = container(service);
      expect(await _resolve(c1, composite), isNull);
      expect(service.artworkCalls, unorderedEquals(['s1', 's2']));
      expect(CompositeArtworkBlender.debugMissingCount, 1);

      // A new mount (a fresh family entry) asks nothing.
      final c2 = container(service);
      expect(await _resolve(c2, composite), isNull);
      expect(service.artworkCalls, unorderedEquals(['s1', 's2']));
    });

    test('a transient failure is not remembered', () async {
      final service = FakeMusicService(
        artworkProvider: (id) => id == 's1'
            ? throw const ArtworkTransientException('timeout')
            : null,
      );
      expect(await _resolve(container(service), composite), isNull);
      expect(CompositeArtworkBlender.debugMissingCount, 0);
      await _resolve(container(service), composite);
      expect(service.artworkCalls.where((id) => id == 's1'), hasLength(2));
    });

    test('expires, and is forgotten with the single covers', () {
      final then = DateTime(2026, 1, 1, 12);
      CompositeArtworkBlender.recordMissing(
        serverId: _server,
        compositeId: 'x',
        now: then,
      );
      expect(
        CompositeArtworkBlender.isKnownMissing(
          serverId: _server,
          compositeId: 'x',
          now: then.add(const Duration(minutes: 5)),
        ),
        isTrue,
      );
      expect(
        CompositeArtworkBlender.isKnownMissing(
          serverId: _server,
          compositeId: 'x',
          now: then.add(CompositeArtworkBlender.missingTtl * 2),
        ),
        isFalse,
      );
      CompositeArtworkBlender.recordMissing(
        serverId: _server,
        compositeId: 'y',
      );
      ArtworkCacheService.forgetMissing(serverId: _server);
      expect(CompositeArtworkBlender.debugMissingCount, 0);
    });

    test('is bounded', () {
      for (var i = 0; i < CompositeArtworkBlender.missingMaxEntries + 10; i++) {
        CompositeArtworkBlender.recordMissing(
          serverId: _server,
          compositeId: '$i',
        );
      }
      expect(
        CompositeArtworkBlender.debugMissingCount,
        CompositeArtworkBlender.missingMaxEntries,
      );
      expect(
        CompositeArtworkBlender.isKnownMissing(
          serverId: _server,
          compositeId: '0',
        ),
        isFalse,
        reason: 'oldest out first',
      );
    });
  });

  test('a downloaded album cover is served with no fetch', () async {
    final service = FakeMusicService(
      artworkProvider: (_) => throw const ArtworkTransientException('offline'),
    );
    final cover = File(
      await ServerStoragePaths.offlineCoverPath(_server, 'album9'),
    )..writeAsBytesSync([0xFF, 0xD8, 1]);
    final c = ProviderContainer(
      overrides: [
        currentServerIdProvider.overrideWithValue(_server),
        musicServiceProvider.overrideWithValue(service),
        catalogueServiceProvider.overrideWithValue(service),
      ],
    );
    addTearDown(c.dispose);
    final path = await _resolve(
      c,
      const ArtworkRef(serverId: _server, itemId: 'album9'),
    );
    expect(path, cover.path);
    expect(service.artworkCalls, isEmpty);
  });

  test(
    'a lookup for a server with no downloads creates no directory',
    () async {
      const room = 'bbbbbbbb-1111-5222-8333-444444444444';
      expect(
        await ServerStoragePaths.existingOfflineCoverPath(room, 'album'),
        isNull,
      );
      final support = await ServerStoragePaths.persistentRoot();
      expect(Directory('${support.path}/$room').existsSync(), isFalse);
    },
  );

  test('the negative cache is saved off the UI isolate, atomically', () async {
    final service = FakeMusicService();
    for (var i = 0; i < 50; i++) {
      await ArtworkCacheService.getOrFetch(
        service: service,
        serverId: _server,
        itemId: 'missing$i',
      );
    }
    await ArtworkCacheService.debugFlushNegCache();
    final support = await ServerStoragePaths.persistentRoot();
    final file = File('${support.path}/artwork_negative_cache.json');
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(json, hasLength(50));
    expect(json.keys, contains('$_server missing7'));
    expect(support.listSync().where((e) => e.path.endsWith('.tmp')), isEmpty);
  });

  test('a written cover is announced to the limit', () async {
    final events = <void>[];
    final sub = ArtworkCacheLimit.writes.listen(events.add);
    addTearDown(sub.cancel);
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    );
    final path = await ArtworkCacheService.getOrFetch(
      service: FakeMusicService(artworkProvider: (_) => png, preScaled: true),
      serverId: _server,
      itemId: 'fresh',
    );
    expect(path, isNotNull);
    await Future<void>.delayed(Duration.zero);
    expect(events, hasLength(1));
  });
}
