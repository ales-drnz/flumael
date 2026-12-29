// Album / playlist downloads ("batches") running side by side.
//
// Batches queue: one runs, the rest wait with their tracks at 0 %, and each one
// stops on its own. Stop on one leaves the others alone, the first to finish
// clears only its own progress, and a double tap on Download runs the album
// once.
//
// Each track's download is held at `getDownloadUrl` by a gate the test opens,
// and the gate answers with an empty URL — a failed download — so no HTTP is
// involved and the order of the requests is the order the service chose.

import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/downloads/download_service.dart';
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

/// See `download_service_metadata_test.dart`: keeps the playback settings
/// provider from reaching the audio engine.
class _FakePlaybackService implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

const _server = 'aaaaaaaa-0000-4000-8000-000000000001';

MediaEntity _track(String id) =>
    MediaEntity(id: id, name: 'Track $id', type: MediaItemType.song);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late ProviderContainer container;
  late DownloadService service;
  late FakeMusicService music;
  late Map<String, Completer<(String, String)>> gates;

  Completer<(String, String)> gate(String id) =>
      gates.putIfAbsent(id, Completer<(String, String)>.new);

  DownloadState state() => container.read(downloadServiceProvider);

  /// Each download does real file I/O before it asks for its URL, so the
  /// microtask queue alone is not "settled" under load: wait for the calls.
  Future<void> until(bool Function() done) async {
    final clock = Stopwatch()..start();
    while (!done() && clock.elapsed < const Duration(seconds: 10)) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    await pumpEventQueue();
  }

  /// Lets [id]'s download finish, then waits until [next] asks for its URL
  /// (or, with no [next], until nothing is left running).
  Future<void> release(String id, {String? next}) async {
    gate(id).complete(('', ''));
    await until(
      () => next == null
          ? state().batches.isEmpty
          : music.downloadUrlCalls.contains(next),
    );
  }

  setUp(() async {
    tmp = installMemoryPathProvider(prefix: 'flumael_batches_test_');
    ServerStoragePaths.invalidateKnownDirsForServer(_server);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    gates = {};
    music = FakeMusicService(downloadUrlProvider: (id) => gate(id).future);
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        playbackServiceProvider.overrideWithValue(_FakePlaybackService()),
        currentServerIdProvider.overrideWithValue(_server),
        ownServerIdProvider.overrideWithValue(_server),
        musicServiceProvider.overrideWithValue(music),
        catalogueServiceProvider.overrideWithValue(music),
        ownMusicServiceProvider.overrideWithValue(music),
      ],
    );
    service = container.read(downloadServiceProvider.notifier);
    await pumpEventQueue();
  });

  tearDown(() async {
    // Stop what is queued and open every gate still closed, so no download
    // is left pending when the container goes.
    while (state().batches.isNotEmpty) {
      service.cancelBatch();
    }
    for (final g in gates.values) {
      if (!g.isCompleted) g.complete(('', ''));
    }
    await pumpEventQueue();
    container.dispose();
    removeMemoryPathProvider(tmp);
  });

  final albumA = [_track('a1'), _track('a2')];
  final albumB = [_track('b1'), _track('b2')];

  test('a second album waits for the first instead of interleaving', () async {
    unawaited(service.downloadAlbum('A', albumA));
    unawaited(service.downloadAlbum('B', albumB));
    await until(() => music.downloadUrlCalls.isNotEmpty);

    expect(music.downloadUrlCalls, ['a1']);
    expect(state().batches.keys, ['A', 'B']);
    expect(state().hasBatch('B'), isTrue);

    await release('a1', next: 'a2');
    expect(music.downloadUrlCalls, ['a1', 'a2']);
    await release('a2', next: 'b1');
    expect(music.downloadUrlCalls, ['a1', 'a2', 'b1']);
    expect(state().batches.keys, ['B']);
  });

  test(
    'finishing one album leaves the other album\'s progress alone',
    () async {
      unawaited(service.downloadAlbum('A', albumA));
      unawaited(service.downloadAlbum('B', albumB));
      await until(() => music.downloadUrlCalls.isNotEmpty);
      expect(state().progress.keys, containsAll(['b1', 'b2']));

      await release('a1', next: 'a2');
      await release('a2', next: 'b1');

      // A is gone from the map; B's rows still show their placeholders.
      expect(state().progress.keys, isNot(contains('a2')));
      expect(state().progress.keys, containsAll(['b1', 'b2']));
    },
  );

  test('Stop on the running album stops only that album', () async {
    unawaited(service.downloadAlbum('A', albumA));
    unawaited(service.downloadAlbum('B', albumB));
    await until(() => music.downloadUrlCalls.isNotEmpty);

    service.cancelBatch('A');
    expect(state().batches.keys, ['B']);
    expect(state().progress.keys, containsAll(['b1', 'b2']));

    await release('a1', next: 'b1');
    // A's second track is never started; B starts right away.
    expect(music.downloadUrlCalls, ['a1', 'b1']);
    expect(state().hasBatch('B'), isTrue);
  });

  test(
    'Stop on a waiting album drops it and the running one goes on',
    () async {
      unawaited(service.downloadAlbum('A', albumA));
      unawaited(service.downloadAlbum('B', albumB));
      await until(() => music.downloadUrlCalls.isNotEmpty);

      service.cancelBatch('B');
      expect(state().batches.keys, ['A']);
      expect(state().progress.keys, isNot(contains('b2')));
      expect(state().progress.keys, contains('a2'));

      await release('a1', next: 'a2');
      await release('a2');
      expect(music.downloadUrlCalls, ['a1', 'a2']);
      expect(state().batches, isEmpty);
    },
  );

  test('a double tap on Download does not download the album twice', () async {
    final first = service.downloadAlbum('A', albumA);
    final second = service.downloadAlbum('A', albumA);
    await until(() => music.downloadUrlCalls.isNotEmpty);
    expect(state().batches.keys, ['A']);

    await release('a1', next: 'a2');
    await release('a2');
    await Future.wait([first, second]);
    expect(music.downloadUrlCalls, ['a1', 'a2']);
  });

  group('what the Downloads page can find', () {
    test('a playlist or a mix is snapshotted as a playlist; an artist is '
        'not snapshotted; an album stays an album', () {
      const album = MediaEntity(id: 'al', name: 'A', type: MediaItemType.album);
      const playlist = MediaEntity(
        id: 'pl',
        name: 'P',
        type: MediaItemType.playlist,
      );
      // The For You page's header entity is album-shaped.
      const mix = MediaEntity(
        id: 'for_you_m1',
        name: 'M',
        type: MediaItemType.album,
      );
      const artist = MediaEntity(
        id: 'ar',
        name: 'R',
        type: MediaItemType.artist,
      );
      expect(
        DownloadService.snapshotEntityFor(album)?.type,
        MediaItemType.album,
      );
      expect(
        DownloadService.snapshotEntityFor(playlist)?.type,
        MediaItemType.playlist,
      );
      expect(
        DownloadService.snapshotEntityFor(mix)?.type,
        MediaItemType.playlist,
      );
      expect(DownloadService.snapshotEntityFor(artist), isNull);
      expect(DownloadService.snapshotEntityFor(null), isNull);
    });

    test(
      'a downloaded playlist has a snapshot of its own, with its tracks',
      () async {
        const playlist = MediaEntity(
          id: 'pl1',
          name: 'Evening',
          type: MediaItemType.playlist,
        );
        unawaited(service.downloadAlbum('pl1', albumA, album: playlist));
        await until(() => music.downloadUrlCalls.isNotEmpty);
        final snaps = await service.getAllAlbumSnapshots();
        final snap = snaps.where((s) => s.album.id == 'pl1').single;
        expect(snap.album.type, MediaItemType.playlist);
        expect(snap.tracks.map((t) => t.id), ['a1', 'a2']);
        expect(state().batchNames['pl1'], 'Evening');
      },
    );

    test('Stop all stops every batch, running and waiting', () async {
      unawaited(service.downloadAlbum('A', albumA));
      unawaited(service.downloadAlbum('B', albumB));
      await until(() => music.downloadUrlCalls.isNotEmpty);

      service.cancelAllBatches();
      expect(state().batches, isEmpty);
      expect(state().progress.keys, isNot(contains('b1')));
      await release('a1');
      expect(music.downloadUrlCalls, ['a1']);
    });

    test(
      'a single track downloaded on its own is listed, album or not',
      () async {
        // Already on disk, so `downloadTrack` only indexes it — the path a
        // track from its own menu takes once the file has landed.
        final path = await ServerStoragePaths.songPath(_server, 'solo', 'mp3');
        await File(path).writeAsBytes(List<int>.filled(64, 7));
        await service.downloadTrack(_track('solo'));
        expect(service.downloadedTracksSync().map((t) => t.id), ['solo']);
      },
    );
  });
}
