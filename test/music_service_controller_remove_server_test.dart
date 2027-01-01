// `MusicServiceController.removeServer` / `purgeServerData`.
//
// The order of its steps matters: cleanup runs FIRST, then state mutates, then
// provider families are invalidated. Invalidating first would let an
// `artworkPathProvider` re-read race `delete(recursive: true)` and serve back
// half-deleted JPEGs.
//
// The pin below is the one observable consequence available from outside the
// class: a listener attached to the controller fires the instant `state` is
// reassigned, so it can ask whether the server's directory is already gone.
// Under the documented order the answer is always yes. Move
// `purgeServerData` after the assignment and it becomes no.
//
// What is NOT covered, and would need a seam in `lib/`: the indexing cancelled
// before the DB wipe, since the active service is private and only assignable
// through a real login, and the invalidation's order against the state change,
// since both have landed by the time `removeServer` returns.

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart' as native;
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/pins/pin_store.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_db_writer.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/providers/cache_invalidation.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/views/search/recent_found.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/memory_path_provider.dart';

const _serverA = 'aaaaaaaa-1111-4222-8333-444444444444';
const _serverB = 'bbbbbbbb-1111-4222-8333-444444444444';

/// The service factory switches on `server.type` and makes nothing for a type
/// it doesn't know. That keeps `build()` from standing up a Plex/Jellyfin
/// client (platform channels) or a Samba/Local indexer (a real filesystem
/// walk) — neither of which `removeServer` is about.
const _inertType = 'offline';

Map<String, dynamic> _serverJson(String id) => <String, dynamic>{
  'id': id,
  'name': 'Server $id',
  'url': 'http://example.invalid',
  'type': _inertType,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late LocalMusicDatabase db;
  late ProviderContainer container;

  setUp(() async {
    tmp = installMemoryPathProvider(prefix: 'flumael_remove_server_test_');
    for (final id in [_serverA, _serverB]) {
      ServerStoragePaths.invalidateKnownDirsForServer(id);
    }
    SharedPreferences.setMockInitialValues(<String, Object>{
      'music_service_config': jsonEncode({
        'deviceId': 'device-1',
        'servers': [_serverJson(_serverA), _serverJson(_serverB)],
        'currentServerId': _serverA,
      }),
    });
    db = LocalMusicDatabase.forTesting(native.NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [localMusicDatabaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    // `DownloadService.build()` starts `_loadMetadataCache()` without awaiting
    // it, and `_onServerChange` runs on a microtask. Disposing the container
    // out from under either produces a "Ref used after dispose" or a
    // `PathNotFoundException` against the just-deleted temp root, attributed
    // to whichever test happens to be running when it lands.
    await pumpEventQueue();
    container.dispose();
    await db.close();
    removeMemoryPathProvider(tmp);
  });

  Future<MusicServiceController> boot() async {
    await container.read(musicServiceControllerProvider.future);
    return container.read(musicServiceControllerProvider.notifier);
  }

  /// Songs, artwork and a Drift row for [serverId] — one artifact per thing
  /// `purgeServerData` claims to wipe.
  Future<({File song, File art})> seed(String serverId) async {
    final song = File(
      await ServerStoragePaths.songPath(serverId, 'track-1', 'mp3'),
    );
    await song.writeAsBytes(List<int>.filled(16, 1));
    final art = File(await ServerStoragePaths.artworkPath(serverId, 'alb-1'));
    await art.writeAsBytes(List<int>.filled(16, 2));
    await db
        .into(db.localTracks)
        .insert(
          LocalTracksCompanion.insert(
            id: 'track-1',
            serverId: serverId,
            filePath: song.path,
            title: 'Sinceramente',
            albumId: const Value('alb-1'),
          ),
        );
    return (song: song, art: art);
  }

  Future<Set<String>> trackServerIds() async {
    final rows = await db.select(db.localTracks).get();
    return rows.map((r) => r.serverId).toSet();
  }

  test('the purge completes BEFORE the state mutation is published', () async {
    final controller = await boot();
    final seeded = await seed(_serverA);
    await seed(_serverB);

    final root = await ServerStoragePaths.persistentRoot();
    final serverDir = Directory('${root.path}/$_serverA');
    expect(serverDir.existsSync(), isTrue);

    // `ProviderContainer.listen` delivers synchronously, inside the `state =
    // …` assignment itself — not on a microtask after it. That is what makes
    // this a real ordering pin rather than a check that both things happened
    // eventually: the sample below is taken at the exact instruction where the
    // removal becomes visible to the rest of the app.
    final observed = <bool>[];
    // Control: the server that is NOT being removed. Without it, a sampling
    // mechanism that answered "gone" for everything would pass the assertion
    // below while proving nothing.
    final observedOther = <bool>[];
    final otherDir = Directory('${root.path}/$_serverB');
    var removeReturned = false;
    container.listen(musicServiceControllerProvider, (previous, next) {
      final servers = next.value?.servers.map((s) => s.id).toList();
      if (servers == null || servers.contains(_serverA)) return;
      observed.add(serverDir.existsSync());
      observedOther.add(otherDir.existsSync());
      expect(
        removeReturned,
        isFalse,
        reason: 'the sample must be taken during removeServer, not after it',
      );
    });

    await controller.removeServer(_serverA);
    removeReturned = true;

    expect(
      observed,
      isNotEmpty,
      reason: 'the removal must publish a state without the server',
    );
    expect(
      observed.first,
      isFalse,
      reason:
          'the server directory was still on disk at the moment the removal '
          'became visible. purgeServerData must run before the state '
          'assignment — see the removeServer docstring: invalidate-first lets '
          'artworkPathProvider race delete(recursive: true).',
    );
    expect(
      observedOther.first,
      isTrue,
      reason: 'the same probe reports a surviving server dir as present',
    );
    // Sanity: the fixture really was reachable through the paths we sampled.
    expect(seeded.song.existsSync(), isFalse);
  });

  group('what the purge wipes', () {
    test(
      'both storage roots, the DB rows, and nothing of the other server',
      () async {
        final controller = await boot();
        final a = await seed(_serverA);
        final b = await seed(_serverB);

        await controller.removeServer(_serverA);

        expect(a.song.existsSync(), isFalse, reason: 'persistentRoot subtree');
        expect(a.art.existsSync(), isFalse, reason: 'cacheRoot subtree');
        expect(await trackServerIds(), {_serverB});
        expect(b.song.existsSync(), isTrue);
        expect(b.art.existsSync(), isTrue);
      },
    );

    Future<void> addDownload(String serverId, String itemId) => db
        .into(db.downloads)
        .insert(
          DownloadsCompanion.insert(
            serverId: serverId,
            itemId: itemId,
            trackJson: '{"id": "$itemId", "name": "x", "type": "song"}',
            format: 'mp3',
            ext: 'mp3',
            downloadedAt: DateTime(2026),
          ),
        );

    Future<void> addSnapshot(String serverId) async {
      await db
          .into(db.albumSnapshots)
          .insert(
            AlbumSnapshotsCompanion.insert(
              serverId: serverId,
              albumId: 'alb-1',
              kind: 'album',
              entityJson: '{"id": "alb-1", "name": "A", "type": "album"}',
              savedAt: DateTime(2026),
            ),
          );
      await db
          .into(db.albumSnapshotTracks)
          .insert(
            AlbumSnapshotTracksCompanion.insert(
              serverId: serverId,
              albumId: 'alb-1',
              position: 0,
              trackId: 'track-1',
              trackJson: '{"id": "track-1", "name": "x", "type": "song"}',
            ),
          );
    }

    Future<Set<String>> downloadServerIds() async => {
      for (final r in await db.select(db.downloads).get()) r.serverId,
      for (final r in await db.select(db.albumSnapshots).get()) r.serverId,
      for (final r in await db.select(db.albumSnapshotTracks).get()) r.serverId,
    };

    test('what was pinned goes with it, and only its', () async {
      final controller = await boot();
      const album = MediaEntity(id: 'a', name: 'A', type: MediaItemType.album);
      for (final id in [_serverA, _serverB]) {
        await PinStore(db, id).edit((_) => const [album]);
        await RecentFoundStore(db, id).add(album);
      }

      await controller.removeServer(_serverA);

      final rows = await db.select(db.pins).get();
      expect(rows.map((r) => r.serverId).toSet(), {_serverB});
      final found = await db.select(db.recentFound).get();
      expect(found.map((r) => r.serverId), [_serverB]);
    });

    test('nor are the songs it no longer had remembered', () async {
      final controller = await boot();
      for (final id in [_serverA, _serverB]) {
        await seed(id);
        await IndexingDbWriter.removeMissing(db, id, const {});
      }
      expect(await db.select(db.removedTracks).get(), hasLength(2));

      await controller.removeServer(_serverA);

      final left = await db.select(db.removedTracks).get();
      expect(left.map((r) => r.serverId), [_serverB]);
    });

    test('the offline index and snapshots go with it, and only its', () async {
      final controller = await boot();
      await seed(_serverA);
      for (final id in [_serverA, _serverB]) {
        await addDownload(id, 'track-1');
        await addSnapshot(id);
      }

      await controller.removeServer(_serverA);

      expect(await downloadServerIds(), {_serverB});
    });

    test('also with DownloadService alive (its purge hook)', () async {
      final controller = await boot();
      container.read(downloadServiceProvider);
      await seed(_serverA);
      for (final id in [_serverA, _serverB]) {
        await addDownload(id, 'track-1');
        await addSnapshot(id);
      }

      await controller.removeServer(_serverA);
      await pumpEventQueue();

      expect(await downloadServerIds(), {_serverB});
    });

    // A purge step can fail silently. One that reads a provider which depends
    // on the controller, as `downloadServiceProvider` does, throws a
    // CircularDependencyError. The app always has DownloadService alive, so the
    // test does too.
    test('no purge step fails when DownloadService is alive', () async {
      final printed = <String>[];
      final original = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) printed.add(message);
      };
      addTearDown(() => debugPrint = original);
      ErrorReporter.resetForTest();

      final controller = await boot();
      container.read(downloadServiceProvider);
      await seed(_serverA);
      await controller.removeServer(_serverA);
      await pumpEventQueue();

      expect(
        // (The keychain has no plugin in tests; its messages are expected.)
        printed.where(
          (m) =>
              m.contains('purge failed') ||
              m.contains('Circular') ||
              m.contains('server-removal'),
        ),
        isEmpty,
      );
      expect(
        ErrorReporter.recent.where((r) => r.source == 'server-removal'),
        isEmpty,
      );
    });

    // DownloadService's build loads the index and prunes orphans without
    // awaiting either, and imports a legacy metadata.json on the way. A write
    // landing after the removal would put rows (or, through
    // `ServerStoragePaths`, the directory) back. The purge marks the server
    // first and waits for an import in flight, which closes that window by
    // construction; this guards it over several rounds.
    test('a load or import in flight cannot resurrect the index', () async {
      for (var round = 0; round < 10; round++) {
        final c = ProviderContainer(
          overrides: [localMusicDatabaseProvider.overrideWithValue(db)],
        );
        await c.read(musicServiceControllerProvider.future);
        final controller = c.read(musicServiceControllerProvider.notifier);
        final dir = await ServerStoragePaths.songsDir(_serverA);
        // An entry whose audio file is missing: an orphan the load will
        // want to prune, from a sidecar it will want to import.
        File('${dir.path}/metadata.json').writeAsStringSync(
          '{"track-x": {"info": {"extension": "mp3"}, '
          '"track": {"id": "track-x", "name": "x", "type": "song"}}}',
        );
        await addDownload(_serverA, 'track-y');
        c.read(downloadServiceProvider);

        await controller.removeServer(_serverA);
        await pumpEventQueue();

        expect(dir.existsSync(), isFalse, reason: 'round $round');
        expect(
          await downloadServerIds(),
          isNot(contains(_serverA)),
          reason: 'round $round',
        );
        c.dispose();

        // Put server A back for the next round.
        SharedPreferences.setMockInitialValues(<String, Object>{
          'music_service_config': jsonEncode({
            'deviceId': 'device-1',
            'servers': [_serverJson(_serverA), _serverJson(_serverB)],
            'currentServerId': _serverA,
          }),
        });
        ServerStoragePaths.invalidateKnownDirsForServer(_serverA);
      }
    });

    test(
      'removing a non-active server leaves the active one connected',
      () async {
        final controller = await boot();
        final a = await seed(_serverA);
        final b = await seed(_serverB);

        await controller.removeServer(_serverB);

        expect(b.song.existsSync(), isFalse);
        expect(a.song.existsSync(), isTrue);
        expect(a.art.existsSync(), isTrue);
        expect(await trackServerIds(), {_serverA});
        expect(
          container
              .read(musicServiceControllerProvider)
              .value
              ?.currentServer
              ?.id,
          _serverA,
        );
        expect(
          (container.read(musicServiceControllerProvider).value?.servers ??
                  const [])
              .map((s) => s.id),
          [_serverA],
        );
      },
    );
  });

  group('state and persistence', () {
    test('removing the active server clears currentServer', () async {
      final controller = await boot();

      await controller.removeServer(_serverA);

      expect(
        (container.read(musicServiceControllerProvider).value?.servers ??
                const [])
            .map((s) => s.id),
        [_serverB],
      );
      expect(
        container.read(musicServiceControllerProvider).value?.currentServer,
        isNull,
        reason:
            'the active server is not silently replaced by another — the app '
            'shows the "no server" state until the user picks one',
      );
    });

    test('the removal survives a restart', () async {
      final controller = await boot();
      await controller.removeServer(_serverA);

      // A second container reads the same (mocked) SharedPreferences, which is
      // what a relaunch does. Without the `_saveConfig` at the end of
      // `removeServer` the server would come back.
      final restarted = ProviderContainer(
        overrides: [localMusicDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(restarted.dispose);
      final state = await restarted.read(musicServiceControllerProvider.future);

      expect(state.servers.map((s) => s.id), [_serverB]);
    });

    // A cache that depends on the active server and is mounted when the server
    // goes: what `forYouFeedProvider` is (kept alive). In debug,
    // `Ref.invalidate` from the controller throws `CircularDependencyError` on
    // it, half-way through the invalidations and before `_saveConfig`: the
    // server would be back on the next launch.
    test('a mounted cache that depends on the controller does not stop the '
        'removal', () async {
      final dependent = Provider<String?>(
        (ref) => ref.watch(currentServerIdProvider),
      );
      FeatureDataCaches.register([dependent]);
      final controller = await boot();
      final sub = container.listen(dependent, (_, _) {});
      addTearDown(sub.close);
      expect(sub.read(), _serverA);

      await controller.removeServer(_serverA);

      final restarted = ProviderContainer(
        overrides: [localMusicDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(restarted.dispose);
      final state = await restarted.read(musicServiceControllerProvider.future);
      expect(state.servers.map((s) => s.id), [_serverB]);
    });

    test('removing an id that is not configured is a no-op', () async {
      final controller = await boot();
      final a = await seed(_serverA);

      await controller.removeServer('cccccccc-1111-4222-8333-444444444444');

      expect(
        (container.read(musicServiceControllerProvider).value?.servers ??
                const [])
            .map((s) => s.id),
        [_serverA, _serverB],
      );
      expect(a.song.existsSync(), isTrue);
    });
  });
}
