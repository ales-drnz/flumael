// The offline index: the `downloads` table.
//
// This index is the only record that a downloaded audio file belongs to a
// track: the audio itself is stored under an opaque sharded id, so losing it
// turns a user's offline library into unattributed blobs that the Downloads
// screen can't render and the LRU enforcer prunes on its next pass.
//
// Pinned here: a save is readable from the rows afterwards (and from a cold
// restart); a delete removes one row; two downloads finishing together both
// persist; the old JSON sidecars are imported once, tolerantly, and kept as
// `*.imported`; and every operation stays inside the server it was given.
//
// `DownloadService` is a Riverpod notifier, so the tests drive it through a
// `ProviderContainer` with the providers it reaches for overridden. Two of
// those overrides only keep `build()` from touching the audio engine; see
// `_FakePlaybackService`.

import 'dart:convert';
import 'dart:io';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/legacy_downloads_import.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_music_service.dart';
import 'helpers/memory_database.dart';
import 'helpers/memory_path_provider.dart';

/// `PlaybackSettingsController.build()` schedules `_applyToEngine` on a
/// microtask, which reads `playbackServiceProvider` — a `Provider` that throws
/// unless overridden.
class _FakePlaybackService implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

const _serverA = 'aaaaaaaa-0000-4000-8000-000000000001';
const _serverB = 'bbbbbbbb-0000-4000-8000-000000000002';

MediaEntity _track(String id, {String? albumId}) => MediaEntity(
  id: id,
  name: 'Track $id',
  type: MediaItemType.song,
  artist: 'Annalisa',
  albumId: albumId,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late LocalMusicDatabase db;
  late SharedPreferences prefs;
  late ProviderContainer container;
  late DownloadService service;

  /// Places a real (tiny) audio file at the canonical sharded path so
  /// `downloadTrack` takes its already-downloaded branch: the only public way
  /// to save the metadata that doesn't require an HTTP server.
  Future<void> placeAudio(
    String serverId,
    String id, {
    String ext = 'mp3',
  }) async {
    final path = await ServerStoragePaths.songPath(serverId, id, ext);
    await File(path).writeAsBytes(List<int>.filled(64, 7));
  }

  Future<File> sidecar(String serverId, String name) async {
    final dir = await ServerStoragePaths.songsDir(serverId);
    return File('${dir.path}/$name');
  }

  /// The rows, read back from the database — not the service's projection.
  Future<Map<String, DownloadRow>> rows(String serverId) async => {
    for (final r in await (db.select(
      db.downloads,
    )..where((t) => t.serverId.equals(serverId))).get())
      r.itemId: r,
  };

  ProviderContainer newContainer() => ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      localMusicDatabaseProvider.overrideWithValue(db),
      playbackServiceProvider.overrideWithValue(_FakePlaybackService()),
      currentServerIdProvider.overrideWithValue(_serverA),
      ownServerIdProvider.overrideWithValue(_serverA),
      musicServiceProvider.overrideWithValue(FakeMusicService()),
      catalogueServiceProvider.overrideWithValue(FakeMusicService()),
      ownMusicServiceProvider.overrideWithValue(FakeMusicService()),
    ],
  );

  Future<void> boot() async {
    service = container.read(downloadServiceProvider.notifier);
    // `build()` kicks off the load without awaiting it; a pump count is not
    // enough when the whole suite runs at once.
    await service.loaded;
  }

  setUp(() async {
    tmp = installMemoryPathProvider(prefix: 'flumael_download_test_');
    for (final id in [_serverA, _serverB]) {
      ServerStoragePaths.invalidateKnownDirsForServer(id);
    }
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
    db = memoryDatabase();
    container = newContainer();
  });

  tearDown(() async {
    // Nothing of this test's container may still be reading the database
    // when it is closed.
    if (container.read(downloadServiceProvider.exists)) {
      await container.read(downloadServiceProvider.notifier).loaded;
    }
    await pumpEventQueue();
    container.dispose();
    removeMemoryPathProvider(tmp);
  });

  group('round trip', () {
    test('a saved track is a row, and a cold restart sees it', () async {
      await boot();
      await placeAudio(_serverA, 't1');
      await service.downloadTrack(_track('t1', albumId: 'alb1'));

      final row = (await rows(_serverA))['t1']!;
      expect(jsonDecode(row.trackJson)['id'], 't1');
      expect(row.albumId, 'alb1');
      expect(row.size, 64);

      // A new service over the same database: what survives a restart.
      container.dispose();
      container = newContainer();
      await boot();
      expect(container.read(downloadServiceProvider).fullyDownloadedIds, {
        't1',
      });
      expect(service.isTrackDownloadedSync('t1'), isTrue);
      expect(service.downloadedBytesSync(['t1']), 64);
    });

    test('no JSON sidecar or temp file is written', () async {
      await boot();
      for (var i = 0; i < 5; i++) {
        await placeAudio(_serverA, 'trk$i');
        await service.downloadTrack(_track('trk$i'));
      }
      final dir = await ServerStoragePaths.songsDir(_serverA);
      expect(dir.listSync().whereType<File>(), isEmpty);
      expect(await rows(_serverA), hasLength(5));
    });

    test('downloads finishing together all persist', () async {
      // Each save is its own row: a read-modify-write of one shared file would
      // let the later write drop the other's entry.
      await boot();
      const total = 12;
      for (var i = 0; i < total; i++) {
        await placeAudio(_serverA, 'c$i');
      }
      await Future.wait([
        for (var i = 0; i < total; i++) service.downloadTrack(_track('c$i')),
      ]);
      expect(await rows(_serverA), hasLength(total));
      expect(
        container.read(downloadServiceProvider).fullyDownloadedIds,
        hasLength(total),
      );
    });

    test('sequential saves accumulate', () async {
      await boot();
      const total = 30;
      for (var i = 0; i < total; i++) {
        await placeAudio(_serverA, 'trk$i');
        await service.downloadTrack(_track('trk$i'));
      }
      expect((await rows(_serverA)).keys.toSet(), {
        for (var i = 0; i < total; i++) 'trk$i',
      });
    });

    test('a row whose file is gone is pruned on load', () async {
      await boot();
      await placeAudio(_serverA, 'keep');
      await placeAudio(_serverA, 'gone');
      await service.downloadTrack(_track('keep'));
      await service.downloadTrack(_track('gone'));
      await File(
        await ServerStoragePaths.songPath(_serverA, 'gone', 'mp3'),
      ).delete();

      container.dispose();
      container = newContainer();
      await boot();
      expect((await rows(_serverA)).keys, ['keep']);
      expect(service.isTrackDownloadedSync('gone'), isFalse);
    });
  });

  group('removal', () {
    test('deleteTrack removes only the target row and file', () async {
      await boot();
      for (final id in ['keep1', 'drop', 'keep2']) {
        await placeAudio(_serverA, id);
        await service.downloadTrack(_track(id));
      }

      await service.deleteTrack('drop');

      expect((await rows(_serverA)).keys.toSet(), {'keep1', 'keep2'});
      expect(service.isTrackDownloadedSync('drop'), isFalse);
      expect(
        File(
          await ServerStoragePaths.songPath(_serverA, 'drop', 'mp3'),
        ).existsSync(),
        isFalse,
      );
      expect(
        File(
          await ServerStoragePaths.songPath(_serverA, 'keep1', 'mp3'),
        ).existsSync(),
        isTrue,
      );
    });

    test('deleting a track never saved leaves the index alone', () async {
      await boot();
      await placeAudio(_serverA, 'keep1');
      await service.downloadTrack(_track('keep1'));

      await service.deleteTrack('never-existed');

      expect((await rows(_serverA)).keys, ['keep1']);
    });
  });

  group('importing the old JSON sidecars', () {
    test('metadata.json and album_snapshots.json become rows, the files '
        '*.imported', () async {
      await placeAudio(_serverA, 'a1', ext: 'flac');
      await placeAudio(_serverA, 'a2', ext: 'opus');
      final metadata = await sidecar(_serverA, 'metadata.json');
      await metadata.writeAsString(
        jsonEncode({
          'a1': {
            'track': {..._track('a1', albumId: 'alb1').toJson(), 'size': 64},
            'info': {
              'format': 'flac',
              'extension': 'flac',
              'bitrate': 900,
              'qualityLabel': 'Maximum',
              'codec': 'flac',
            },
          },
          // The early schema's keys, repaired on the way in.
          'a2': {
            'track': {'Id': 'a2', 'Name': 'Old', 'Type': 'Audio'},
            'info': {'format': 'opus', 'extension': 'opus'},
          },
          // A mid-download marker and an entry with no track: skipped.
          'tmp': {
            'track': _track('tmp').toJson(),
            'info': {'format': 'mp3', 'temporary': true},
          },
          'bare': {
            'info': {'extension': 'mp3'},
          },
        }),
      );
      final snapshots = await sidecar(_serverA, 'album_snapshots.json');
      await snapshots.writeAsString(
        jsonEncode({
          'alb1': {
            'album': const MediaEntity(
              id: 'alb1',
              name: 'Album',
              type: MediaItemType.album,
            ).toJson(),
            'tracks': [
              _track('a1', albumId: 'alb1').toJson(),
              _track('a0', albumId: 'alb1').toJson(),
            ],
            'savedAt': '2026-01-02T03:04:05.000',
          },
          'broken': {'album': 'not a map'},
        }),
      );

      await boot();

      final r = await rows(_serverA);
      expect(r.keys.toSet(), {'a1', 'a2'});
      expect(r['a1']!.qualityLabel, 'Maximum');
      expect(r['a1']!.bitrate, 900);
      expect(r['a1']!.ext, 'flac');
      expect(r['a1']!.size, 64);
      expect(jsonDecode(r['a2']!.trackJson)['id'], 'a2');
      expect(jsonDecode(r['a2']!.trackJson)['type'], 'audio');
      expect(service.getDownloadInfo('a1')!['qualityLabel'], 'Maximum');

      final snap = await service.getAlbumSnapshot('alb1');
      expect(snap!.tracks.map((t) => t.id), ['a1', 'a0']);
      expect(
        (await db.select(db.albumSnapshots).get()).single.savedAt,
        DateTime(2026, 1, 2, 3, 4, 5),
      );

      expect(metadata.existsSync(), isFalse);
      expect(snapshots.existsSync(), isFalse);
      expect(
        (await sidecar(_serverA, 'metadata.json.imported')).existsSync(),
        isTrue,
        reason: 'kept, not deleted: the way back to a JSON build',
      );
    });

    test('running the import again adds nothing and changes nothing', () async {
      await boot();
      await placeAudio(_serverA, 'x1');
      await service.downloadTrack(_track('x1'));
      final before = (await rows(_serverA))['x1']!;

      // An import whose rename failed runs again next launch: the rows
      // already there win.
      final dir = await ServerStoragePaths.songsDir(_serverA);
      await File('${dir.path}/metadata.json').writeAsString(
        jsonEncode({
          'x1': {
            'track': _track('x1').toJson(),
            'info': {'format': 'ogg', 'extension': 'ogg'},
          },
        }),
      );
      final result = await LegacyDownloadsImport.run(db, _serverA, dir);
      expect(result.downloads, 0);
      final after = (await rows(_serverA))['x1']!;
      expect(after.ext, before.ext);
      expect(await rows(_serverA), hasLength(1));
    });

    for (final (label, content) in <(String, String)>[
      ('truncated mid-object', '{"t1": {"track": {"id": "t1"'),
      ('valid JSON, wrong root type', '["t1", "t2"]'),
      ('empty file', ''),
      ('not JSON at all', 'metadata.json got clobbered'),
    ]) {
      test('$label imports as nothing instead of throwing', () async {
        final file = await sidecar(_serverA, 'metadata.json');
        await file.writeAsString(content);
        await boot();

        // Startup must survive it, and the service must still be usable.
        expect(await service.getAllOfflineTracksForServer(_serverA), isEmpty);
        await placeAudio(_serverA, 't9');
        await service.downloadTrack(_track('t9'));
        expect((await rows(_serverA)).keys, ['t9']);
        // Renamed all the same, so it is not parsed on every launch.
        expect(file.existsSync(), isFalse);
      });
    }
  });

  group('per-server scoping', () {
    test(
      'another server is imported, listed and deleted on its own rows',
      () async {
        await boot();
        await placeAudio(_serverA, 'a1');
        await service.downloadTrack(_track('a1'));

        // serverB has never been active: its index is still a sidecar, read
        // through the cross-server API the storage settings use.
        await placeAudio(_serverB, 'b1');
        await (await sidecar(_serverB, 'metadata.json')).writeAsString(
          jsonEncode({
            'b1': {
              'track': _track('b1').toJson(),
              'info': {'format': 'mp3', 'extension': 'mp3'},
            },
          }),
        );

        expect(
          (await service.getAllOfflineTracksForServer(
            _serverB,
          )).map((t) => t.metadata.id),
          ['b1'],
        );

        await service.deleteTrackForServer(_serverB, 'b1');

        expect(await rows(_serverB), isEmpty);
        expect(
          File(
            await ServerStoragePaths.songPath(_serverB, 'b1', 'mp3'),
          ).existsSync(),
          isFalse,
        );
        expect((await rows(_serverA)).keys, [
          'a1',
        ], reason: 'a delete aimed at serverB must not touch serverA');
      },
    );

    test(
      'clearMetadataForServer wipes one server and leaves the other',
      () async {
        await boot();
        await placeAudio(_serverA, 'a1');
        await service.downloadTrack(_track('a1'));
        await db
            .into(db.downloads)
            .insert(
              DownloadsCompanion.insert(
                serverId: _serverB,
                itemId: 'b1',
                trackJson: jsonEncode(_track('b1').toJson()),
                format: 'mp3',
                ext: 'mp3',
                downloadedAt: DateTime(2026),
              ),
            );
        // A sidecar not imported yet would bring it back.
        final pending = await sidecar(_serverB, 'metadata.json');
        await pending.writeAsString('{}');

        await service.clearMetadataForServer(_serverB);

        expect(await rows(_serverB), isEmpty);
        expect(pending.existsSync(), isFalse);
        expect((await rows(_serverA)).keys, ['a1']);
        expect(service.isTrackDownloadedSync('a1'), isTrue);
      },
    );
  });
}
