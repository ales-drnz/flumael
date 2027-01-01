// A downloaded playlist follows its changes on the server: what is added is
// downloaded, what is taken out is let go unless something else asked for it;
// never on mobile data, and never past the limit.
import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/downloads/download_failure.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/kept_playlists.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/storage/cache_settings_provider.dart';
import 'package:flumael/infrastructure/storage/device_space.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/infrastructure/storage/songs_in_use.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_music_service.dart';
import '../helpers/memory_database.dart';
import '../helpers/memory_path_provider.dart';

class _FakePlaybackService implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Network extends DeviceNetwork {
  bool mobile = false;
  final StreamController<void> back = StreamController.broadcast();

  /// Holds the next answers, and whether one is waited for.
  Completer<void>? held;
  bool asking = false;

  @override
  Future<bool> onMobileData() async {
    if (held case final held?) {
      asking = true;
      await held.future;
    }
    return mobile;
  }

  @override
  Stream<void> get connections => back.stream;
}

class _Servers extends MusicServiceController {
  @override
  MusicServiceControllerState build() => MusicServiceControllerState(
    servers: [
      for (final id in [_serverA, _serverB])
        MusicServer(id: id, name: id, url: 'http://x', type: 'jellyfin'),
    ],
    deviceId: 'device',
  );
}

const _serverA = 'aaaaaaaa-0000-4000-8000-000000000021';
const _serverB = 'bbbbbbbb-0000-4000-8000-000000000022';
const _gb = 1024 * 1024 * 1024;

class _ActiveServer extends Notifier<String> {
  @override
  String build() => _serverA;

  void use(String id) => state = id;
}

final _activeServer = NotifierProvider<_ActiveServer, String>(
  _ActiveServer.new,
);

MediaEntity _track(String id, {int? size}) => MediaEntity(
  id: id,
  name: 'Track $id',
  type: MediaItemType.song,
  codec: 'mp3',
  size: size,
);

class _Library extends FakeMusicService {
  _Library(this.playlists, {super.downloadUrlProvider});

  final Map<String, List<MediaEntity>> playlists;

  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) async =>
      playlists[playlistId] ?? (throw const DownloadStatusException(404));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late HttpServer http;
  late LocalMusicDatabase db;
  late SharedPreferences prefs;
  late _Network network;
  DeviceSpace? space;
  late List<ProviderContainer> containers;
  late DownloadService service;

  /// How each track is answered; without an entry, 256 bytes of music.
  late Map<String, Future<void> Function(HttpResponse r)> answers;
  late List<String> asked;

  /// The playlists on the server.
  late Map<String, List<MediaEntity>> playlists;
  late bool reachable;

  /// The tracks that never come, whatever the server does with the others.
  late Set<String> unreachable;

  ProviderContainer container() => containers.last;
  DownloadState state() => container().read(downloadServiceProvider);

  Future<void> until(bool Function() done, [String what = '']) async {
    final clock = Stopwatch()..start();
    while (!done()) {
      if (clock.elapsed > const Duration(seconds: 25)) fail('never: $what');
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    await pumpEventQueue();
  }

  Future<Set<String>> here() async => {
    for (final r in await db.select(db.downloads).get()) r.itemId,
  };

  Future<Set<String>> queued() async {
    await service.queueSaved;
    return {
      for (final r in await db.select(db.queuedDownloads).get()) r.trackId,
    };
  }

  /// The app, opened.
  Future<void> open() async {
    final music = _Library(
      playlists,
      downloadUrlProvider: (id) {
        asked.add(id);
        if (!reachable || unreachable.contains(id)) {
          throw const SocketException('unreachable');
        }
        return ('http://${http.address.host}:${http.port}/$id', 'mp3');
      },
    );
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(db),
        deviceNetworkProvider.overrideWithValue(network),
        deviceSpaceReaderProvider.overrideWithValue(() async => space),
        playbackServiceProvider.overrideWithValue(_FakePlaybackService()),
        musicServiceControllerProvider.overrideWith(_Servers.new),
        currentServerIdProvider.overrideWith((ref) => ref.watch(_activeServer)),
        ownServerIdProvider.overrideWith((ref) => ref.watch(_activeServer)),
        musicServiceProvider.overrideWithValue(music),
        catalogueServiceProvider.overrideWithValue(music),
        ownMusicServiceProvider.overrideWithValue(music),
      ],
    );
    containers.add(c);
    c.listen(downloadServiceProvider, (_, _) {});
    service = c.read(downloadServiceProvider.notifier);
    await service.loaded;
  }

  Future<void> close() async {
    containers.removeLast().dispose();
    await pumpEventQueue();
  }

  setUp(() async {
    space = null;
    HttpOverrides.global = null;
    tmp = installMemoryPathProvider(prefix: 'flumael_queue_test_');
    for (final id in [_serverA, _serverB]) {
      ServerStoragePaths.invalidateKnownDirsForServer(id);
    }
    // Long, unless a test shortens them: only what it does ends a wait.
    DownloadService.waits = const [Duration(minutes: 5)];
    answers = {};
    asked = [];
    playlists = {};
    KeptPlaylists.settle = Duration.zero;
    reachable = true;
    unreachable = {};
    network = _Network();
    containers = [];
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) async {
      final response = request.response;
      final answer = answers[request.uri.pathSegments.last];
      try {
        if (answer != null) {
          await answer(response);
        } else {
          response
            ..headers.contentType = ContentType('audio', 'mpeg')
            ..add(List<int>.filled(256, 1));
        }
        await response.close();
      } catch (_) {
        // The client hung up.
      }
    });
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
    db = memoryDatabase();
    await open();
  });

  tearDown(() async {
    while (containers.isNotEmpty) {
      await close();
    }
    await http.close(force: true);
    removeMemoryPathProvider(tmp);
  });

  List<MediaEntity> songs(List<int> ids) => [
    for (final i in ids) _track('t$i'),
  ];
  Future<void> download(String id, List<MediaEntity> tracks) =>
      service.downloadAlbum(
        id,
        tracks,
        album: MediaEntity(id: id, name: id, type: MediaItemType.playlist),
      );
  Future<List<String>> listed(String id) async => [
    for (final t in (await service.getAlbumSnapshot(id))!.tracks) t.id,
  ];

  /// The server's playlist is now [tracks], and the app hears of it.
  Future<void> change(String id, List<MediaEntity> tracks) async {
    playlists[id] = tracks;
    final kept = container().read(keptPlaylistsProvider)..changed(id);
    await kept.look();
    await until(() => state().batches.isEmpty, 'the playlist');
  }

  test('a playlist downloaded from now follows its changes', () async {
    await download('mare', songs([0, 1, 2]));
    expect(service.followsSync('mare'), isTrue);

    await change('mare', songs([3, 2, 0]));
    expect(await here(), {'t0', 't2', 't3'});
    expect(await listed('mare'), ['t3', 't2', 't0']);
    expect(await queued(), isEmpty);
    expect(asked, ['t0', 't1', 't2', 't3']);
  });

  test('and is looked at on launch, but not a mix', () async {
    await download('mare', songs([0]));
    await download('${DownloadService.mixSnapshotPrefix}sea', songs([1]));
    expect(
      service.followsSync('${DownloadService.mixSnapshotPrefix}sea'),
      isNull,
    );
    playlists['mare'] = songs([0, 2]);
    await close();
    await open();
    container().read(keptPlaylistsProvider);
    await until(
      () => state().fullyDownloadedIds.contains('t2'),
      'the new song',
    );
    expect(await here(), {'t0', 't1', 't2'});
  });

  test('a song asked for elsewhere is not let go', () async {
    // By itself, before and after; in another playlist; in an album.
    await service.downloadTrack(_track('t0'));
    await download('mare', songs([0, 1, 2, 3, 4]));
    await service.downloadTrack(_track('t1'));
    await download('monte', songs([2]));
    await service.downloadAlbum(
      'album',
      songs([3]),
      album: const MediaEntity(
        id: 'album',
        name: 'Album',
        type: MediaItemType.album,
      ),
    );
    await change('mare', songs([5]));
    expect(await here(), {'t0', 't1', 't2', 't3', 't5'});

    // Out of the other playlist too, nothing asks for it.
    await change('monte', songs([5]));
    expect(await here(), {'t0', 't1', 't3', 't5'});
  });

  test('one that was turned off, is gone or came empty stays', () async {
    await download('mare', songs([0, 1]));
    await change('mare', const []);
    expect(await here(), {'t0', 't1'});

    playlists.clear();
    final kept = container().read(keptPlaylistsProvider)..changed('mare');
    await kept.look();
    expect(await here(), {'t0', 't1'});

    await service.setFollows('mare', follows: false);
    await change('mare', songs([2]));
    expect(await here(), {'t0', 't1'});

    // Kept as chosen after a launch, and when it is downloaded again.
    await close();
    await open();
    await download('mare', songs([0, 1, 2]));
    expect(service.followsSync('mare'), isFalse);
  });

  test('a removal goes on where it began when the server changes', () async {
    await download('mare', songs([0, 1, 2]));
    container().read(_activeServer.notifier).use(_serverB);
    await service.loaded;
    await until(() => state().fullyDownloadedIds.isEmpty, 'the other server');
    await download('monte', songs([0, 1, 2]));
    container().read(_activeServer.notifier).use(_serverA);
    await service.loaded;
    await until(() => state().fullyDownloadedIds.length == 3, 'the first');

    final removal = service.deleteTracks(songs([0, 1, 2]));
    container().read(_activeServer.notifier).use(_serverB);
    await removal;
    await service.loaded;
    await pumpEventQueue();

    final left = await db.select(db.downloads).get();
    expect({for (final r in left) r.serverId}, {_serverB});
    expect({for (final r in left) r.itemId}, {'t0', 't1', 't2'});
    for (final id in ['t0', 't1', 't2']) {
      final (a, b) = (
        await ServerStoragePaths.songPath(_serverA, id, 'mp3'),
        await ServerStoragePaths.songPath(_serverB, id, 'mp3'),
      );
      expect((File(a).existsSync(), File(b).existsSync()), (false, true));
    }
    expect(await service.getAlbumSnapshot('monte'), isNotNull);
  });

  test('a song asked for stays so when its file is fetched again', () async {
    await service.downloadTrack(_track('t0'));
    await File(
      await ServerStoragePaths.songPath(_serverA, 't0', 'mp3'),
    ).delete();
    await container().read(autoSaveGbProvider.notifier).set(8);
    await service.downloadAutomatically(_track('t0'));
    final row = await db.select(db.downloads).getSingle();
    expect(row.automatic, isFalse);
    expect(asked, ['t0', 't0']);
  });

  test('what the user removed does not come back', () async {
    await download('mare', songs([0, 1]));
    await service.deleteTrack('t1');
    await change('mare', songs([0, 1, 2]));
    expect(await here(), {'t0', 't2'});
  });

  test('what the server failed on comes at a later look, unsaid', () async {
    await download('mare', songs([0, 1]));
    await service.deleteTrack('t1');
    answers['t2'] = (r) async => r.statusCode = 404;
    await change('mare', songs([0, 1, 2]));
    expect(await here(), {'t0'});
    expect(state().lastError, isNull);
    expect(state().leftOut, isEmpty);
    expect(await queued(), isEmpty);

    answers.remove('t2');
    await close();
    await open();
    await change('mare', songs([0, 1, 2]));
    expect(await here(), {'t0', 't2'});
    expect(await listed('mare'), ['t0', 't1', 't2']);
  });

  test('what failed when the user asked is said, and tried again', () async {
    answers['t1'] = (r) async => r.statusCode = 404;
    await download('mare', songs([0, 1]));
    expect(state().lastError?.name, 'Track t1');
    expect(await listed('mare'), ['t0']);

    answers.remove('t1');
    service.retryFailed();
    await until(() => state().batches.isEmpty, 'the song');
    expect(await here(), {'t0', 't1'});
    expect(await listed('mare'), ['t0', 't1']);
    // Taken off by the user now, it stays away.
    await service.deleteTrack('t1');
    await change('mare', songs([0, 1]));
    expect(await here(), {'t0'});
  });

  test('nothing is read or downloaded on mobile data', () async {
    await download('mare', songs([0, 1]));
    network.mobile = true;
    playlists['mare'] = songs([0, 2]);
    final kept = container().read(keptPlaylistsProvider)..changed('mare');
    await kept.look();
    expect(await here(), {'t0', 't1'});
    expect(await listed('mare'), ['t0', 't1']);

    network.mobile = false;
    network.back.add(null);
    await until(() => asked.contains('t2'), 'the new song');
    await until(() => state().batches.isEmpty);
    expect(await here(), {'t0', 't2'});
  });

  test('a song in the queue that left it goes once it is played', () async {
    await download('mare', songs([0, 1]));
    final stop = container()
        .read(songsInUseProvider)
        .register(() => [(serverId: _serverA, itemId: 't1')]);
    await change('mare', songs([0]));
    expect(await here(), {'t0', 't1'});
    stop();
    await change('mare', songs([0]));
    expect(await here(), {'t0'});
  });

  test(
    'it takes the room there is, and says how many songs had none',
    () async {
      await download('mare', songs([0]));
      // Of 20 GB one is kept free: here there are 100 MB to take.
      space = const DeviceSpace(free: _gb + 100 * 1024 * 1024, total: 20 * _gb);
      final big = _track('t1', size: _gb);
      await change('mare', [..._pair(big), _track('t0')]);
      expect(state().noRoom, isNull);
      expect(await here(), {'t0', 't2'});
      expect(state().leftOut, {'mare': 1});
      // Left out, so that it is new the next time.
      expect(await listed('mare'), ['t2', 't0']);

      space = const DeviceSpace(free: 5 * _gb, total: 20 * _gb);
      await change('mare', playlists['mare']!);
      expect(await here(), {'t0', 't1', 't2'});
      expect(state().leftOut, isEmpty);
    },
  );

  group('taking an album off this device', () {
    Future<void> album(String id, List<int> ids) => service.downloadAlbum(
      id,
      songs(ids),
      album: MediaEntity(id: id, name: id, type: MediaItemType.album),
    );
    Future<Set<String>> forPlaylists() async => {
      for (final r in await db.select(db.downloads).get())
        if (r.forPlaylist) r.itemId,
    };

    test('leaves what a downloaded playlist has', () async {
      await download('viaggio', songs([1, 9]));
      await album('album', [1, 2]);
      final removal = await service.removalOf('album', ['t1', 't2']);
      expect(removal.going, ['t2']);
      expect(removal.staying, {'t1'});
      expect([for (final h in removal.others) h.name], ['viaggio']);
      await service.remove(removal);
      expect(await here(), {'t1', 't9'});
      // It was for the album too: now the playlist alone holds it.
      expect(await forPlaylists(), {'t1', 't9'});
      expect(service.followsSync('viaggio'), isTrue);

      // And the album is no longer among the downloads.
      final left = await db.select(db.albumSnapshots).get();
      expect([for (final s in left) s.albumId], ['viaggio']);

      asked.clear();
      await change('viaggio', songs([1, 9]));
      expect(asked, isEmpty);
      await change('viaggio', songs([9]));
      expect(await here(), {'t9'});
    });

    test('leaves them all when the playlist has them all', () async {
      await download('viaggio', songs([1, 2]));
      await album('album', [1, 2]);
      final removal = await service.removalOf('album', ['t1', 't2']);
      expect(removal.going, isEmpty);
      await service.remove(removal);
      expect(await here(), {'t1', 't2'});
      final left = await db.select(db.albumSnapshots).get();
      expect([for (final s in left) s.albumId], ['viaggio']);
    });

    test('and a playlist leaves what an album has', () async {
      await download('viaggio', songs([1, 9]));
      await album('album', [1, 2]);
      await service.remove(await service.removalOf('viaggio', ['t1', 't9']));
      expect(await here(), {'t1', 't2'});
      expect(await forPlaylists(), isEmpty);
    });

    test('one here only for others takes its songs from them', () async {
      await download('viaggio', songs([1, 9]));
      final removal = await service.removalOf('album', ['t1']);
      expect(removal.going, ['t1']);
      expect(removal.staying, isEmpty);
      expect([for (final h in removal.others) h.id], ['viaggio']);
      await service.remove(removal);
      expect(await here(), {'t9'});
    });

    test('goes on its server, not on the one in use', () async {
      await download('viaggio', songs([1, 9]));
      await album('album', [1, 2]);
      container().read(_activeServer.notifier).use(_serverB);
      await pumpEventQueue();
      await service.remove(
        await service.removalOf('album', ['t1', 't2'], serverId: _serverA),
      );
      expect(await here(), {'t1', 't9'});
      final left = await db.select(db.albumSnapshots).get();
      expect([for (final s in left) s.albumId], ['viaggio']);
    });
  });
}

List<MediaEntity> _pair(MediaEntity big) => [big, _track('t2')];
