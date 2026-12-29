// What a download leaves when it does not end well: a failure is published
// and clears its progress, one bad track does not hold its batch or the ones
// behind it, a server switch stops everything in flight and files nothing
// under the new server, and a second download of a track on disk keeps what
// the row says of the file.
import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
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

import '../helpers/fake_music_service.dart';
import '../helpers/memory_database.dart';
import '../helpers/memory_path_provider.dart';

class _FakePlaybackService implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

const _serverA = 'aaaaaaaa-0000-4000-8000-000000000011';
const _serverB = 'bbbbbbbb-0000-4000-8000-000000000012';

class _ActiveServer extends Notifier<String> {
  @override
  String build() => _serverA;

  void use(String id) => state = id;
}

final _activeServer = NotifierProvider<_ActiveServer, String>(
  _ActiveServer.new,
);

MediaEntity _track(String id) => MediaEntity(
  id: id,
  name: 'Track $id',
  type: MediaItemType.song,
  codec: 'flac',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late HttpServer http;
  late LocalMusicDatabase db;
  late ProviderContainer container;
  late DownloadService service;
  late FutureOr<(String, String)> Function(String id) url;
  late Future<void> Function(HttpRequest request) answer;

  DownloadState state() => container.read(downloadServiceProvider);

  Future<List<DownloadRow>> rows() => db.select(db.downloads).get();

  /// Every file under the data folder, database and covers aside.
  Future<List<String>> audioFiles() async => [
    for (final id in [_serverA, _serverB])
      for (final e in (await ServerStoragePaths.songsDir(
        id,
      )).listSync(recursive: true))
        if (e is File) e.path,
  ];

  setUp(() async {
    // The test binding answers every HttpClient request with a 400; the
    // files come from a server on localhost here.
    HttpOverrides.global = null;
    tmp = installMemoryPathProvider(prefix: 'flumael_failures_test_');
    for (final id in [_serverA, _serverB]) {
      ServerStoragePaths.invalidateKnownDirsForServer(id);
    }
    answer = (request) async {
      request.response
        ..headers.contentType = ContentType('audio', 'mpeg')
        ..add(List<int>.filled(request.uri.path == '/old' ? 100 : 256, 1));
      await request.response.close();
    };
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) => unawaited(answer(request)));
    url = (id) => ('http://${http.address.host}:${http.port}/$id', 'mp3');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    db = memoryDatabase();
    final music = FakeMusicService(downloadUrlProvider: (id) => url(id));
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(db),
        playbackServiceProvider.overrideWithValue(_FakePlaybackService()),
        currentServerIdProvider.overrideWith((ref) => ref.watch(_activeServer)),
        ownServerIdProvider.overrideWith((ref) => ref.watch(_activeServer)),
        musicServiceProvider.overrideWithValue(music),
        catalogueServiceProvider.overrideWithValue(music),
        ownMusicServiceProvider.overrideWithValue(music),
      ],
    );
    container.listen(downloadServiceProvider, (_, _) {});
    service = container.read(downloadServiceProvider.notifier);
    await service.loaded;
  });

  tearDown(() async {
    await http.close(force: true);
    await pumpEventQueue();
    container.dispose();
    removeMemoryPathProvider(tmp);
  });

  test('no URL is a failure: an error, and no progress left', () async {
    url = (_) => ('', '');
    await service.downloadTrack(_track('t1'));

    expect(state().progress, isEmpty);
    expect(state().lastError?.name, 'Track t1');
  });

  test('a refused request is a failure, and leaves no file', () async {
    answer = (request) async {
      request.response.statusCode = 404;
      await request.response.close();
    };
    await service.downloadTrack(_track('t1'));

    expect(state().lastError?.problem, DownloadProblem.missing);
    expect(state().progress, isEmpty);
    expect(await rows(), isEmpty);
    expect(await audioFiles(), isEmpty);
  });

  test('a track that throws does not hold its batch, nor the next', () async {
    final whole = url;
    url = (id) => id == 'gone' ? throw StateError('no such track') : whole(id);

    final first = service.downloadAlbum('A', [_track('gone'), _track('t2')]);
    final second = service.downloadAlbum('B', [_track('t3')]);
    await Future.wait([first, second]).timeout(const Duration(seconds: 20));

    expect((await rows()).map((r) => r.itemId).toSet(), {'t2', 't3'});
    expect(state().batches, isEmpty);
    expect(state().progress, isEmpty);
  });

  test('a stop during an HTTP copy leaves no file and no error', () async {
    final started = Completer<void>();
    final goOn = Completer<void>();
    answer = (request) async {
      final response = request.response
        ..bufferOutput = false
        ..contentLength = 512
        ..headers.contentType = ContentType('audio', 'mpeg');
      try {
        response.add(List<int>.filled(256, 1));
        await response.flush();
        started.complete();
        await goOn.future;
        response.add(List<int>.filled(256, 1));
        await response.close();
      } catch (_) {
        // The client hung up, which is the point.
      }
    };
    final download = service.downloadTrack(_track('t1'));
    await started.future;
    service.cancelDownload('t1');
    goOn.complete();
    await download;

    expect(state().lastError, isNull);
    expect(state().progress, isEmpty);
    expect(await rows(), isEmpty);
    expect(await audioFiles(), isEmpty);
  });

  test('a server switch stops a single download, wherever it is', () async {
    final asked = Completer<void>();
    final gate = Completer<(String, String)>();
    final whole = url;
    url = (id) {
      asked.complete();
      return gate.future;
    };
    final download = service.downloadTrack(_track('t1'));
    await asked.future;

    container.read(_activeServer.notifier).use(_serverB);
    await pumpEventQueue();
    // The same id on the new server is another track, and downloads.
    url = whole;
    await service.downloadTrack(_track('t1'));
    gate.complete(await whole('old'));
    await download;

    final saved = await rows();
    expect(saved.map((r) => r.serverId), [_serverB]);
    expect(saved.single.size, 256, reason: 'the new server\'s own file');
    expect(await audioFiles(), [
      await ServerStoragePaths.songPath(_serverB, 't1', 'mp3'),
    ]);
    expect(state().lastError, isNull);
    expect(state().fullyDownloadedIds, {'t1'});
  });

  test('a second download of a track keeps what its row says', () async {
    await service.downloadTrack(_track('t1').copyWith(trackGain: -7));
    // As an earlier build, or earlier settings, recorded it.
    await db
        .update(db.downloads)
        .write(
          const DownloadsCompanion(
            qualityLabel: Value(null),
            codec: Value('opus'),
          ),
        );
    final before = (await rows()).single;
    container.read(_activeServer.notifier).use(_serverB);
    await pumpEventQueue();
    container.read(_activeServer.notifier).use(_serverA);
    await pumpEventQueue();
    await service.loaded;

    await service.downloadTrack(_track('t1'));

    final after = (await rows()).single;
    expect(after.qualityLabel, isNull);
    expect(after.codec, 'opus');
    expect(after.format, before.format);
    expect(after.downloadedAt, before.downloadedAt);
    final track = (await service.savedTrack('t1'))!;
    expect(track.codec, 'opus');
    expect(track.container, 'mp3');
    expect(track.trackGain, -7, reason: 'the server analysis is kept');
  });
}
