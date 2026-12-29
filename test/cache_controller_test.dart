// `CacheController` — the code that deletes the user's files.
//
// Two of its guards are the only thing standing between "Clear image cache" and
// `rm -rf` over directories the app does not own (on iOS the cache root also
// holds `WebKit/` and `Cache.db-*`).
//
// The layout every test here builds is the one that matters: a cache root
// holding *both* registered per-server directories and foreign ones, so an
// assertion can distinguish "deleted the right thing" from "deleted
// everything".

import 'dart:io';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/storage/cache_controller.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/infrastructure/storage/storage_usage.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_music_service.dart';
import 'helpers/memory_database.dart';
import 'helpers/memory_path_provider.dart';

/// Stands in for the real controller so the tests can declare exactly which
/// server ids are registered. The real `build()` reads SharedPreferences and
/// the keychain, neither of which says anything about the guards under test
/// here.
class _FixedController extends MusicServiceController {
  _FixedController(this.ids);
  final List<String> ids;

  @override
  MusicServiceControllerState build() => MusicServiceControllerState(
    servers: [
      for (final id in ids)
        MusicServer(id: id, name: id, url: 'http://x', type: 'offline'),
    ],
    currentServer: ids.isEmpty
        ? null
        : MusicServer(
            id: ids.first,
            name: ids.first,
            url: 'http://x',
            type: 'offline',
          ),
    deviceId: 'device',
  );
}

class _FakePlaybackService implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

const _serverA = 'aaaaaaaa-1111-4222-8333-444444444444';
const _serverB = 'bbbbbbbb-1111-4222-8333-444444444444';
const _orphan = 'cccccccc-1111-4222-8333-444444444444';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;

  setUp(() {
    tmp = installMemoryPathProvider(prefix: 'flumael_cache_ctl_test_');
    for (final id in [_serverA, _serverB, _orphan]) {
      ServerStoragePaths.invalidateKnownDirsForServer(id);
    }
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() => removeMemoryPathProvider(tmp));

  /// [registered] is required rather than defaulted: every assertion in this
  /// file is about which ids the controller considers servers, so a call site
  /// that leaves it implicit is hiding the variable under test.
  Future<ProviderContainer> boot({required List<String> registered}) async {
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        playbackServiceProvider.overrideWithValue(_FakePlaybackService()),
        currentServerIdProvider.overrideWithValue(
          registered.isEmpty ? null : registered.first,
        ),
        ownServerIdProvider.overrideWithValue(
          registered.isEmpty ? null : registered.first,
        ),
        musicServiceProvider.overrideWithValue(FakeMusicService()),
        catalogueServiceProvider.overrideWithValue(FakeMusicService()),
        ownMusicServiceProvider.overrideWithValue(FakeMusicService()),
        musicServiceControllerProvider.overrideWith(
          () => _FixedController(registered),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// `boot` + `read(notifier)`, so the tests read as one statement.
  Future<CacheController> controller({
    required List<String> registered,
  }) async => (await boot(
    registered: registered,
  )).read(cacheControllerProvider.notifier);

  /// Writes [sizeKb] of artwork-looking bytes at `<cacheRoot>/<dir>/<name>.jpg`
  /// — [dir] is a raw directory name so the tests can address directories that
  /// are NOT servers.
  Future<File> writeImage(String dir, String name, {int sizeKb = 4}) async {
    final root = await ServerStoragePaths.cacheRoot();
    final target = Directory('${root.path}/$dir/sh')
      ..createSync(recursive: true);
    final file = File('${target.path}/$name.jpg');
    await file.writeAsBytes(List<int>.filled(sizeKb * 1024, 0));
    return file;
  }

  group('only the servers there are', () {
    test(
      'clearImages deletes registered server dirs and nothing else',
      () async {
        // Two registered servers…
        final a = await writeImage(_serverA, 'cover-a');
        final b = await writeImage(_serverB, 'cover-b');
        // …and the kind of neighbours the cache root actually has on iOS.
        final webkit = await writeImage('WebKit', 'thumb');
        final drift = await writeImage('drift_flutter', 'blob');
        final root = await ServerStoragePaths.cacheRoot();
        final looseFile = File('${root.path}/Cache.db-shm')
          ..writeAsStringSync('sqlite scratch');

        await (await controller(
          registered: const [_serverA, _serverB],
        )).clearImages();

        expect(a.existsSync(), isFalse);
        expect(b.existsSync(), isFalse);
        expect(
          webkit.existsSync(),
          isTrue,
          reason: 'WebKit/ is a plugin dir, not a server dir',
        );
        expect(drift.existsSync(), isTrue);
        expect(looseFile.existsSync(), isTrue);
      },
    );

    test('an unregistered server dir survives clearImages', () async {
      // The complement of the test above: filtering to the registered set
      // means a dir left behind by a half-finished removal is NOT swept here.
      // That is deliberate — `sweepOrphanServerDirs` owns that case, with
      // its own shape check.
      final live = await writeImage(_serverA, 'cover-a');
      final stale = await writeImage(_orphan, 'cover-c');

      await (await controller(registered: const [_serverA])).clearImages();

      expect(live.existsSync(), isFalse);
      expect(stale.existsSync(), isTrue);
    });

    test('size totals ignore foreign directories', () async {
      await writeImage(_serverA, 'cover-a', sizeKb: 100);
      await writeImage('WebKit', 'thumb', sizeKb: 900);

      final c = await boot(registered: const [_serverA]);
      final sizes = await c.read(coversUsageProvider.future);

      expect(sizes.keys, [_serverA]);
      expect(sizes[_serverA]!.count, 1);
      // 100 KB, not 1000 KB — the WebKit blob must not be attributed to the
      // user's artwork cache (it is also what the "Clear" button would
      // promise to free and then not free).
      expect(sizes[_serverA]!.bytes, 100 * 1024);
    });

    test(
      'no registered servers means no directory is touched at all',
      () async {
        // No servers is no folder. Without that,
        // "controller state not loaded yet" would read as "nothing is a server"
        // in one place and "everything is" in another.
        final a = await writeImage(_serverA, 'cover-a');

        await (await controller(registered: const [])).clearImages();

        expect(a.existsSync(), isTrue);
      },
    );
  });
}
