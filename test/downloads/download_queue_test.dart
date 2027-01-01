// What becomes of a download that cannot be finished now: it goes on when the
// app is opened again, when its server is back and when the network is, never
// on mobile data by itself, and never after the user stopped it. Then the room
// on the device, the question on mobile data, a phone that sleeps, what a wipe
// does to a download running, and what is not a song.
import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/service_capabilities.dart';
import 'package:flumael/infrastructure/downloads/download_queue_store.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/storage/cache_controller.dart';
import 'package:flumael/infrastructure/storage/cache_settings_provider.dart';
import 'package:flumael/infrastructure/storage/device_space.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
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

class _Music extends FakeMusicService {
  _Music({super.downloadUrlProvider});

  @override
  ServiceCapabilities get capabilities =>
      const ServiceCapabilities(serverTranscode: true);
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
    final music = _Music(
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

  final album = [for (var i = 0; i < 5; i++) _track('t$i')];
  const entity = MediaEntity(
    id: 'mare',
    name: 'Mare',
    type: MediaItemType.playlist,
  );

  group('a download goes on by itself', () {
    test('after the app was closed in the middle of it', () async {
      final held = Completer<void>();
      answers['t2'] = (_) => held.future;
      unawaited(service.downloadAlbum('mare', album, album: entity));
      await until(() => asked.contains('t2'));
      expect(await queued(), {'t2', 't3', 't4'});

      await close();
      held.complete();
      answers.clear();
      asked.clear();
      await open();
      expect(state().batchNames['mare'], 'Mare');
      // The whole album is counted, not only what was left.
      expect(state().collectionProgress('mare')!.total, 5);
      await until(() => state().batches.isEmpty, 'the album');

      expect(await here(), {'t0', 't1', 't2', 't3', 't4'});
      expect(asked, ['t2', 't3', 't4']);
      expect(await queued(), isEmpty);
    });

    test('when its server is back, and not on the other one', () async {
      final held = Completer<void>();
      answers['t1'] = (_) => held.future;
      unawaited(service.downloadAlbum('mare', album));
      await until(() => asked.contains('t1'));

      container().read(_activeServer.notifier).use(_serverB);
      await pumpEventQueue();
      await service.loaded;
      expect(state().batches, isEmpty);
      held.complete();
      answers.clear();
      container().read(_activeServer.notifier).use(_serverA);
      await until(
        () => state().fullyDownloadedIds.length == 5 && state().batches.isEmpty,
        'the rest',
      );
      final rows = await db.select(db.downloads).get();
      expect(rows.map((r) => r.serverId).toSet(), {_serverA});
    });

    test('when the network is, with nothing said meanwhile', () async {
      reachable = false;
      unawaited(service.downloadAlbum('mare', album));
      await until(() => state().waiting == DownloadWait.network, 'a wait');
      expect(asked, ['t0'], reason: 'the others would fail the same way');
      expect(state().lastError, isNull);

      reachable = true;
      network.back.add(null);
      await until(() => state().batches.isEmpty, 'the album');
      expect(await here(), hasLength(5));
      expect(state().waiting, isNull);
    });

    test('a song asked for by itself too', () async {
      reachable = false;
      await service.downloadTrack(_track('t1'));
      await service.downloadTrack(_track('t2'));
      expect(state().batches.values.single, {'t1', 't2'});

      await close();
      reachable = true;
      await open();
      await until(() => state().batches.isEmpty, 'the songs');
      expect(await here(), {'t1', 't2'});
      expect(await queued(), isEmpty);
    });

    test('but not on mobile data, unless it was asked for there', () async {
      reachable = false;
      unawaited(service.downloadAlbum('mare', album));
      await until(() => state().waiting == DownloadWait.network);
      reachable = true;
      network
        ..mobile = true
        ..back.add(null);
      await until(() => state().waiting == DownloadWait.wifi, 'the Wi-Fi');
      expect(await here(), isEmpty);

      // Pressed again, it is asked for here.
      unawaited(service.downloadAlbum('mare', album));
      await until(() => state().batches.isEmpty, 'the album');
      expect(await here(), hasLength(5));

      // Asked for on mobile data, it goes on there.
      reachable = false;
      unawaited(service.downloadAlbum('sera', [_track('s1')]));
      await until(() => state().waiting == DownloadWait.network);
      await service.queueSaved;
      await close();
      reachable = true;
      await open();
      await until(() => state().batches.isEmpty, 'the other');
      expect(await here(), contains('s1'));
    });

    test('and a stop is final', () async {
      reachable = false;
      unawaited(service.downloadAlbum('mare', album));
      await until(() => state().waiting == DownloadWait.network);
      service.cancelBatch('mare');
      await until(() => state().waiting == null);
      expect(await queued(), isEmpty);

      await service.downloadTrack(_track('t9'));
      service.cancelDownload('t9');
      expect(await queued(), isEmpty);

      await close();
      reachable = true;
      asked.clear();
      await open();
      await pumpEventQueue();
      expect(state().batches, isEmpty);
      expect(asked, isEmpty);
      // Nor does the stop outlive itself.
      await service.downloadTrack(_track('t9'));
      expect(await here(), {'t9'});
    });
  });

  test(
    'a server that fails for a moment leaves no hole in the album',
    () async {
      var refusals = 3;
      for (final id in ['t1', 't2', 't3']) {
        answers[id] = (r) async {
          if (refusals-- > 0) r.statusCode = 503;
          r.add(List<int>.filled(256, 1));
        };
      }
      DownloadService.waits = const [Duration(milliseconds: 1)];
      await service.downloadAlbum('mare', album);
      expect(await here(), hasLength(5));
      expect(state().lastError, isNull);
    },
  );

  test(
    'what never comes is said once, for all, and can be asked again',
    () async {
      DownloadService.waits = const [Duration(milliseconds: 1)];
      for (final id in ['t1', 't2']) {
        answers[id] = (r) async => r.statusCode = 500;
      }
      await service.downloadAlbum('mare', album);
      expect(state().lastError?.count, 2);
      expect(state().lastError?.problem, DownloadProblem.busy);
      expect(await here(), {'t0', 't3', 't4'});
      expect(await queued(), isEmpty);

      answers.clear();
      service
        ..clearLastError()
        ..retryFailed();
      await until(() => state().batches.isEmpty);
      expect(await here(), hasLength(5));
    },
  );

  group('not a song', () {
    setUp(() => DownloadService.waits = const [Duration(milliseconds: 1)]);

    for (final (what, answer)
        in <(String, Future<void> Function(HttpResponse))>[
          (
            'a sign-in page',
            (r) async => r
              ..headers.contentType = ContentType.html
              ..write('<html>Welcome to the hotel</html>'),
          ),
          (
            'a page that says it is a file',
            (r) async => r
              ..headers.contentType = ContentType.binary
              ..write('\n <!doctype html>'),
          ),
          ('a word of refusal', (r) async => r.write('Too many downloads')),
          ('nothing at all', (r) async {}),
        ]) {
      test('$what is not kept', () async {
        answers['t1'] = answer;
        await service.downloadTrack(_track('t1'));
        await until(() => state().batches.isEmpty && state().lastError != null);
        expect(state().lastError?.problem, DownloadProblem.notMusic);
        expect(await here(), isEmpty);
        final path = await ServerStoragePaths.songPath(_serverA, 't1', 'mp3');
        expect(File(path).parent.listSync(), isEmpty);
      });
    }

    test('one kept by an earlier version goes', () async {
      await service.downloadTrack(_track('t1'));
      final path = await ServerStoragePaths.songPath(_serverA, 't1', 'mp3');
      await File(path).writeAsString('<html>Welcome</html>');
      await close();
      await open();
      expect(state().fullyDownloadedIds, isEmpty);
      expect(File(path).existsSync(), isFalse);
    });
  });

  test(
    'deleting everything stops what is arriving, and nothing follows',
    () async {
      final held = Completer<void>();
      answers['t2'] = (r) async {
        r.bufferOutput = false;
        r
          ..headers.contentType = ContentType('audio', 'mpeg')
          ..contentLength = 512
          ..add(List<int>.filled(256, 1));
        await r.flush();
        await held.future;
        r.add(List<int>.filled(256, 1));
      };
      final cache = container().read(cacheControllerProvider.notifier);
      unawaited(service.downloadAlbum('mare', album));
      await until(
        () => asked.contains('t2') && (state().progress['t2'] ?? 0) > 0,
      );

      await cache.clearOffline();
      held.complete();
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(asked, ['t0', 't1', 't2']);
      expect(await here(), isEmpty);
      expect(await queued(), isEmpty);
      expect(state().batches, isEmpty);
      expect(state().lastError, isNull);
      final dir = await ServerStoragePaths.songsDir(_serverA);
      expect(dir.listSync(recursive: true).whereType<File>(), isEmpty);
    },
  );

  group('a conversion that ends early, with no length said,', () {
    // 200 seconds at 320 kbit/s: 8 MB.
    const song = MediaEntity(
      id: 'long',
      name: 'Long',
      type: MediaItemType.song,
      codec: 'flac',
      bitRate: 1000000,
      durationTicks: 200 * 10000000,
    );
    void send(int Function() bytes) => answers['long'] = (r) async => r
      ..headers.contentType = ContentType('audio', 'mpeg')
      ..add(List<int>.filled(bytes(), 1));
    Future<int?> size() async =>
        (await db.select(db.downloads).getSingleOrNull())?.size;

    setUp(() async {
      DownloadService.waits = const [Duration(milliseconds: 5)];
      await container()
          .read(playbackSettingsControllerProvider.notifier)
          .setDownloadQuality(AudioQuality.kb320);
    });

    test('is asked for again', () async {
      send(() => asked.length == 1 ? 100000 : 8000000);
      await service.downloadTrack(song);
      await until(() => state().batches.isEmpty, 'the song');
      expect((asked.length, await size()), (2, 8000000));
      expect(state().lastError, isNull);
    });

    test('is not kept when it never comes whole, and is told of', () async {
      send(() => 100000 + asked.length);
      await service.downloadTrack(song);
      await until(() => state().batches.isEmpty, 'the end');
      expect(await here(), isEmpty);
      expect(state().lastError?.name, 'Long');
    });

    test('is a quiet song when it ends at the same byte twice', () async {
      send(() => 100000);
      await service.downloadTrack(song);
      await until(() => state().batches.isEmpty, 'the song');
      expect((asked.length, await size()), (2, 100000));
      expect(state().lastError, isNull);
    });
  });

  group('the room on the device', () {
    // Of 100 GB 5 are kept free.
    DeviceSpace room(int bytes) =>
        DeviceSpace(free: 5 * _gb + bytes, total: 100 * _gb);
    final sera = [for (var i = 0; i < 6; i++) _track('g$i', size: _gb)];

    test('what does not fit is said, and does not start', () async {
      space = room(4 * _gb);
      await service.downloadAlbum('sera', sera, name: 'Sera');
      await until(() => state().batches.isEmpty);
      expect(state().noRoom, (
        name: 'Sera',
        neededBytes: 6 * _gb,
        freeBytes: 4 * _gb,
      ));
      expect(asked, isEmpty);
      expect(await queued(), isEmpty);
      expect(await service.getAllAlbumSnapshots(), isEmpty);
      service.closeNoRoom();
      expect(state().noRoom, isNull);
    });

    test('there is no limit but the disk', () async {
      space = room(6 * _gb);
      await service.downloadAlbum('sera', sera, name: 'Sera');
      expect(await here(), hasLength(6));
    });

    test('where it cannot be known nothing is held back', () async {
      space = null;
      await service.downloadAlbum('sera', sera, name: 'Sera');
      expect(await here(), hasLength(6));
    });

    test('gone in the middle, it is said once and waited for', () async {
      final held = Completer<void>();
      answers['t1'] = (r) async {
        await held.future;
        r.add(List<int>.filled(256, 1));
      };
      final download = service.downloadAlbum('mare', album, name: 'Mare');
      await until(() => asked.contains('t1'));
      space = room(0);
      held.complete();
      await until(() => state().waiting == DownloadWait.room, 'the wait');
      expect(state().noRoom?.name, 'Mare');
      expect(asked, ['t0', 't1'], reason: 'nothing is written without room');
      expect(await queued(), {'t2', 't3', 't4'});

      // Something was deleted.
      space = room(_gb);
      await service.deleteTrack('t0');
      await download;
      expect(await here(), {'t1', 't2', 't3', 't4'});
    });

    test('several songs at once are said once', () async {
      space = room(0);
      await Future.wait([for (final t in sera) service.downloadTrack(t)]);
      expect(state().noRoom?.name, isNull);
      expect(state().noRoom?.neededBytes, 6 * _gb);
      expect(asked, isEmpty);
      expect(await queued(), isEmpty);
    });

    test('the size of what does not say it comes from its length', () async {
      space = room(10 * 1024 * 1024);
      // An hour at 320 kbps: 144 MB.
      await service.downloadTrack(
        _track(
          'long',
        ).copyWith(durationTicks: 3600 * 10000000, bitRate: 320000),
      );
      expect(state().noRoom?.neededBytes, 144000000);
    });
  });

  group('what the app saves by itself', () {
    Future<void> allow(int gb) =>
        container().read(autoSaveGbProvider.notifier).set(gb);

    test('is nothing until it is chosen, and never says anything', () async {
      await service.downloadAutomatically(_track('a1', size: 256));
      expect(asked, isEmpty);
      await allow(2);
      await service.downloadAutomatically(_track('a1', size: 3 * _gb));
      space = const DeviceSpace(free: _gb, total: 20 * _gb);
      await service.downloadAutomatically(_track('a1', size: 256));
      space = const DeviceSpace(
        free: 9 * _gb,
        freeForAutomatic: _gb,
        total: 20 * _gb,
      );
      await service.downloadAutomatically(_track('a1', size: 256));
      expect(asked, isEmpty);
      expect(state().noRoom, isNull);

      space = null;
      await service.downloadAutomatically(_track('a2', size: 256));
      expect((await db.select(db.downloads).get()).single.automatic, isTrue);
      expect(await queued(), isEmpty);

      // Asked for afterwards, it is the user's.
      await service.downloadTrack(_track('a2', size: 256));
      expect((await db.select(db.downloads).get()).single.automatic, isFalse);
      expect(asked, ['a2']);
    });

    test('never comes on mobile data', () async {
      await allow(8);
      network.mobile = true;
      await service.downloadAutomatically(_track('a1', size: 256));
      expect(asked, isEmpty);
      expect(state().askMobile, isNull);
    });
  });

  group('on mobile data', () {
    const mb = 1024 * 1024;
    setUp(() => network.mobile = true);

    test('up to 100 MB nothing is asked', () async {
      await service.downloadTrack(_track('t0', size: 100 * mb));
      expect(state().askMobile, isNull);
      expect(await here(), {'t0'});
    });

    test('over it the user says now', () async {
      final big = [for (var i = 0; i < 3; i++) _track('g$i', size: 50 * mb)];
      final download = service.downloadAlbum('sera', big, name: 'Sera');
      await until(() => state().askMobile != null, 'the question');
      expect(state().askMobile, (name: 'Sera', bytes: 150 * mb));
      expect(asked, isEmpty);
      service.answerMobile(now: true);
      expect(state().askMobile, isNull);
      await download;
      expect(await here(), hasLength(3));
    });

    test('or waits for Wi-Fi, after a launch too', () async {
      final big = [for (var i = 0; i < 3; i++) _track('g$i', size: 50 * mb)];
      unawaited(service.downloadAlbum('sera', big, name: 'Sera'));
      await until(() => state().askMobile != null, 'the question');
      service.answerMobile(now: false);
      await until(() => state().waiting == DownloadWait.wifi, 'the wait');
      expect(await queued(), {'g0', 'g1', 'g2'});

      // What is small goes past it.
      await service.downloadTrack(_track('t0', size: mb));
      expect(await here(), {'t0'});

      await close();
      await open();
      await until(() => state().waiting == DownloadWait.wifi, 'the wait again');
      expect(asked, ['t0']);
      network.mobile = false;
      network.back.add(null);
      await until(() => state().batches.isEmpty);
      expect(await here(), {'t0', 'g0', 'g1', 'g2'});
    });

    test('closed with the question open, it waits for Wi-Fi', () async {
      unawaited(service.downloadTrack(_track('g0', size: 200 * mb)));
      await until(() => state().askMobile != null, 'the question');
      expect(await queued(), {'g0'});
      await close();
      await open();
      await until(() => state().waiting == DownloadWait.wifi, 'the wait');
      expect(asked, isEmpty);
    });

    test('songs pressed one by one are one question', () async {
      final all = [
        for (var i = 0; i < 3; i++)
          service.downloadTrack(_track('g$i', size: 60 * mb)),
      ];
      await until(() => (state().askMobile?.bytes ?? 0) >= 180 * mb);
      expect(state().askMobile?.name, isNull);
      service.answerMobile(now: true);
      await Future.wait(all);
      expect(await here(), {'g0', 'g1', 'g2'});
      expect(state().askMobile, isNull);
    });

    test('one stopped with the question open is gone', () async {
      final download = service.downloadTrack(_track('g0', size: 200 * mb));
      await until(() => state().askMobile != null, 'the question');
      service.cancelDownload('g0');
      service.answerMobile(now: true);
      await download;
      expect(asked, isEmpty);
      expect(await queued(), isEmpty);
    });
  });

  test('a phone that sleeps in the middle takes no try from a song', () async {
    DownloadService.waits = const [Duration(milliseconds: 5)];
    final binding = TestWidgetsFlutterBinding.instance;
    void sleep() {
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        binding.handleAppLifecycleStateChanged(s);
      }
    }

    void wake() {
      for (final s in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        binding.handleAppLifecycleStateChanged(s);
      }
    }

    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    var times = 0;
    answers['t0'] = (r) async {
      r.bufferOutput = false;
      r
        ..headers.contentType = ContentType('audio', 'mpeg')
        ..contentLength = 512
        ..add(List<int>.filled(256, 1));
      await r.flush();
      // More often than the tries a song has.
      if (++times <= 6) {
        sleep();
        wake();
        // Half of what was promised: the connection is cut.
        return;
      }
      r.add(List<int>.filled(256, 1));
    };
    await service.downloadAlbum('mare', [_track('t0')], name: 'Mare');
    expect(times, 7, reason: 'from the start each time');
    expect(await here(), {'t0'});
    expect(state().lastError, isNull);
  });

  test('one stopped before it has a connection asks for none', () async {
    final held = Completer<void>();
    addTearDown(held.complete);
    answers['t0'] = (_) => held.future;
    final download = service.downloadTrack(_track('t0'));
    // The address is asked for, and the copy is about to begin.
    await until(() => asked.contains('t0'));
    service.cancelDownload('t0');
    await download.timeout(const Duration(seconds: 5));
    expect(await here(), isEmpty);
  });

  test('held by the system out of sight, it is awake', () async {
    DownloadService.waits = const [Duration(milliseconds: 5)];
    final binding = TestWidgetsFlutterBinding.instance;
    addTearDown(() {
      for (final s in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        binding.handleAppLifecycleStateChanged(s);
      }
    });
    service.heldBySystem(held: true);
    for (final s in [
      AppLifecycleState.resumed,
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      binding.handleAppLifecycleStateChanged(s);
    }
    var times = 0;
    answers['t0'] = (r) async {
      times++;
      r
        ..bufferOutput = false
        ..headers.contentType = ContentType('audio', 'mpeg')
        ..contentLength = 512
        ..add(List<int>.filled(256, 1));
      await r.flush();
    };
    await service.downloadAlbum('mare', [_track('t0')], name: 'Mare');
    expect(times, 4, reason: 'a song that never comes whole is given up');
    expect(await here(), isEmpty);
  });

  group('what was asked for and is still to come', () {
    test('is every song left, and Stop ends them all', () async {
      final held = Completer<void>();
      answers['t1'] = answers['solo'] = (_) => held.future;
      unawaited(service.downloadAlbum('mare', album, album: entity));
      await until(() => asked.contains('t1'));
      unawaited(service.downloadTrack(_track('solo')));
      await until(() => asked.contains('solo'));
      final left = service.askedDownloads();
      expect(left.ids, {'t1', 't2', 't3', 't4', 'solo'});
      expect((left.name, left.mobile), ('Mare', false));

      service.stopAsked();
      held.complete();
      await until(() => service.askedDownloads().ids.isEmpty, 'the stop');
      await until(() => state().progress.isEmpty, 'the rows');
      expect(state().batches, isEmpty);
      expect(await here(), {'t0'});
      expect(await queued(), isEmpty);
    });

    test('is not what the app saves by itself', () async {
      final held = Completer<void>();
      answers['t0'] = (_) => held.future;
      await container()
          .read(sharedPreferencesProvider)
          .setInt(AutoSaveGb.prefKey, 2);
      container().invalidate(autoSaveGbProvider);
      final saving = service.downloadAutomatically(_track('t0'));
      await until(() => asked.contains('t0'));
      expect(service.askedDownloads().ids, isEmpty);
      service.stopAsked();
      held.complete();
      await saving;
    });
  });

  test('the queue of one server is not another\'s', () async {
    final store = DownloadQueueStore(db);
    await store.save(_serverA, 'x', [_track('1')], name: 'A');
    await store.save(_serverB, 'x', [_track('1')], name: 'B', onMobile: true);
    await store.removeTrack(_serverA, '1');
    expect(await store.load(_serverA), isEmpty);
    final left = (await store.load(_serverB)).single;
    expect((left.name, left.onMobile), ('B', true));
  });

  group('a song "Auto download" is fetching, asked for meanwhile', () {
    setUp(() => container().read(autoSaveGbProvider.notifier).set(8));

    Future<List<DownloadRow>> rows() => db.select(db.downloads).get();

    for (final alone in [true, false]) {
      final how = alone ? 'by itself' : 'with its album';
      test('$how: it is kept as asked for', () async {
        final held = Completer<void>();
        answers['t0'] = (r) async {
          await held.future;
          r.add(List<int>.filled(256, 1));
        };
        unawaited(service.downloadAutomatically(_track('t0')));
        await until(() => asked.contains('t0'));
        final wanted = alone
            ? service.downloadTrack(_track('t0'))
            : service.downloadAlbum('mare', album);
        await pumpEventQueue();
        held.complete();
        await wanted;
        final kept = await rows();
        expect(kept, hasLength(alone ? 1 : 5));
        expect(kept.where((r) => r.automatic), isEmpty);
        expect(await queued(), isEmpty);
      });

      test('$how: when the first try fails, it is asked for again', () async {
        DownloadService.waits = const [Duration(milliseconds: 1)];
        final held = Completer<void>();
        var refused = false;
        answers['t0'] = (r) async {
          await held.future;
          if (!refused) {
            refused = true;
            r.statusCode = 404;
          }
          r.add(List<int>.filled(256, 1));
        };
        unawaited(service.downloadAutomatically(_track('t0')));
        await until(() => asked.contains('t0'));
        final wanted = alone
            ? service.downloadTrack(_track('t0'))
            : service.downloadAlbum('mare', album);
        await pumpEventQueue();
        held.complete();
        await wanted;
        expect(await here(), contains('t0'));
        expect((await rows()).any((r) => r.automatic), isFalse);
      });
    }

    test('and stopped, it stays stopped', () async {
      final held = Completer<void>();
      answers['t0'] = (_) => held.future;
      unawaited(service.downloadAutomatically(_track('t0')));
      await until(() => asked.contains('t0'));
      final wanted = service.downloadTrack(_track('t0'));
      await pumpEventQueue();
      service.cancelDownload('t0');
      await wanted;
      held.complete();
      expect(asked, ['t0']);
      expect(await here(), isEmpty);
      expect(await queued(), isEmpty);
    });
  });

  test('what is here stays playable while the others wait', () async {
    await service.downloadTrack(_track('t0'));
    reachable = false;
    unawaited(service.downloadAlbum('mare', album.reversed.toList()));
    await until(() => state().waiting == DownloadWait.network);
    expect(service.isTrackDownloadedSync('t0'), isTrue);
    expect(state().progress.containsKey('t0'), isFalse);
    expect(service.isTrackDownloadedSync('t1'), isFalse);
  });

  test('deleting an album leaves the page of one that waits', () async {
    await service.downloadTrack(_track('s1'));
    reachable = false;
    unawaited(service.downloadAlbum('mare', album, album: entity));
    await until(() => state().waiting == DownloadWait.network);
    await service.deleteTracks([_track('s1')]);
    expect(await here(), isEmpty);
    expect((await service.getAlbumSnapshot('mare'))?.tracks, hasLength(5));
  });

  test('its only song taken out while the network is asked about', () async {
    final errors = <Object>[];
    await runZonedGuarded(() async {
      reachable = false;
      await service.downloadTrack(_track('t1'));
      await until(() => state().waiting == DownloadWait.network);
      // The next look at the network is held.
      final held = network.held = Completer<void>();
      reachable = true;
      network.back.add(null);
      await until(() => network.asking);
      asked.clear();
      service.cancelDownload('t1');
      held.complete();
      await until(() => state().batches.isEmpty, 'the end');
    }, (e, _) => errors.add(e));
    expect(errors, isEmpty);
    expect(asked, isEmpty);
  });

  group('one song alone that cannot be reached', () {
    setUp(() {
      DownloadService.waits = const [Duration(milliseconds: 1)];
      unreachable.add('t0');
    });

    test('does not hold its album, and is told of', () async {
      await service.downloadAlbum('mare', album);
      expect(await here(), {'t1', 't2', 't3', 't4'});
      expect(state().lastError?.count, 1);
      expect(await queued(), isEmpty);
    });

    test('nor the download after it', () async {
      final bad = service.downloadAlbum('one', [_track('t0')]);
      await service.downloadAlbum('two', [_track('s1'), _track('s2')]);
      expect(await here(), {'s1', 's2'});
      await Future.wait([
        bad,
        service.downloadAlbum('three', [_track('s3')]),
      ]);
      expect(state().lastError, isNotNull);
      expect(await here(), {'s1', 's2', 's3'});
    });

    test('a song already here does not speak for the server', () async {
      unreachable.clear();
      await service.downloadTrack(_track('t1'));
      reachable = false;
      asked.clear();
      unawaited(service.downloadAlbum('mare', album));
      await until(() => asked.length > 40, 'many tries');
      expect(state().lastError, isNull);
      reachable = true;
      await until(() => state().batches.isEmpty, 'the end');
      expect(await here(), hasLength(5));
      expect(state().lastError, isNull);
    });

    test('while a server away for all loses nothing', () async {
      unreachable.clear();
      reachable = false;
      unawaited(service.downloadAlbum('one', album));
      unawaited(service.downloadAlbum('two', [_track('s1')]));
      await until(() => asked.length > 40, 'many tries');
      expect(state().lastError, isNull);
      expect(await queued(), hasLength(6));
      reachable = true;
      await until(() => state().batches.isEmpty, 'both');
      expect(await here(), hasLength(6));
      expect(state().lastError, isNull);
    });
  });
}
