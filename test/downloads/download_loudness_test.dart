// A Plex download keeps the server's loudness. Plex sends a track's `gain`,
// `albumGain`, `peak` and `albumPeak` only with the full item, and a transcoded
// download has no ReplayGain tags of its own. So the download asks for the
// item, once, when the entity has no gain and the backend says the gains are on
// the item only; the offline queue entry takes them from the saved row.
import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/jellyfin/jellyfin_music_service.dart';
import 'package:flumael/infrastructure/servers/plex/plex_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/core/replay_gain_plan.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/playable_track_factory.dart';
import 'package:flumael/player/models/playback_enums.dart';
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

const _server = 'aaaaaaaa-0000-4000-8000-000000000002';

/// A track as a Plex list answers it: no loudness.
const _listRow = MediaEntity(
  id: 'p1',
  name: 'Low Tide',
  type: MediaItemType.song,
  codec: 'flac',
);

/// The same track as `getItem` answers it: the stream's loudness.
const _fullItem = MediaEntity(
  id: 'p1',
  name: 'Low Tide',
  type: MediaItemType.song,
  codec: 'flac',
  trackGain: -7.5,
  albumGain: -6.25,
  trackPeak: 0.98,
  albumPeak: 0.99,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late HttpServer http;
  late ProviderContainer container;
  late FakeMusicService music;
  late DownloadService service;

  setUp(() async {
    // The test binding answers every HttpClient request with a 400; the
    // file comes from a server on localhost here.
    HttpOverrides.global = null;
    tmp = installMemoryPathProvider(prefix: 'flumael_loudness_test_');
    ServerStoragePaths.invalidateKnownDirsForServer(_server);
    // The file the "server" hands out: a few bytes on localhost.
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) {
      request.response
        ..headers.contentType = ContentType('audio', 'mpeg')
        ..add(List<int>.filled(256, 1));
      unawaited(request.response.close());
    });
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    music = FakeMusicService(
      downloadUrlProvider: (id) =>
          ('http://${http.address.host}:${http.port}/$id', 'mp3'),
      items: const {'p1': _fullItem},
    );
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
    await http.close(force: true);
    container.dispose();
    removeMemoryPathProvider(tmp);
  });

  test(
    'Plex says its loudness comes with the item only; Jellyfin does not',
    () {
      expect(PlexMusicService.plexCapabilities.loudnessOnItemOnly, isTrue);
      expect(
        JellyfinMusicService.jellyfinCapabilities.loudnessOnItemOnly,
        isFalse,
      );
    },
  );

  group('the saved row', () {
    test('a list row without gains: the item is read once, and the row '
        'carries its loudness', () async {
      music.loudnessOnItemOnly = true;
      await service.downloadTrack(_listRow);

      expect(music.getItemCalls.where((id) => id == 'p1'), hasLength(1));
      final saved = await service.savedTrack('p1');
      expect(saved, isNotNull);
      expect(saved!.trackGain, -7.5);
      expect(saved.albumGain, -6.25);
      expect(saved.trackPeak, 0.98);
      expect(saved.albumPeak, 0.99);
      // The download's own facts stay the download's.
      expect(saved.container, 'mp3');
      expect(saved.size, 256);
    });

    test('a row that has its gains asks for nothing', () async {
      music.loudnessOnItemOnly = true;
      await service.downloadTrack(
        _listRow.copyWith(trackGain: -3, albumGain: -2),
      );
      expect(music.getItemCalls, isNot(contains('p1')));
      expect((await service.savedTrack('p1'))!.trackGain, -3);
    });

    test('a backend whose lists carry the gains is not asked', () async {
      await service.downloadTrack(_listRow);
      expect(music.getItemCalls, isNot(contains('p1')));
      expect((await service.savedTrack('p1'))!.trackGain, isNull);
    });

    test('a failed read saves the track as it is', () async {
      final failing = _FailingItemService(
        downloadUrlProvider: (id) =>
            ('http://${http.address.host}:${http.port}/$id', 'mp3'),
      )..loudnessOnItemOnly = true;
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(
            container.read(sharedPreferencesProvider),
          ),
          localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
          playbackServiceProvider.overrideWithValue(_FakePlaybackService()),
          currentServerIdProvider.overrideWithValue(_server),
          ownServerIdProvider.overrideWithValue(_server),
          musicServiceProvider.overrideWithValue(failing),
          catalogueServiceProvider.overrideWithValue(failing),
          ownMusicServiceProvider.overrideWithValue(failing),
        ],
      );
      addTearDown(c.dispose);
      final s = c.read(downloadServiceProvider.notifier);
      await pumpEventQueue();
      await s.downloadTrack(_listRow);
      final saved = await s.savedTrack('p1');
      expect(saved, isNotNull);
      expect(saved!.trackGain, isNull);
      expect(c.read(downloadServiceProvider).lastError, isNull);
    });
  });

  group('offline playback', () {
    PlayableTrackFactory factory(Future<MediaEntity?> Function(String) saved) =>
        PlayableTrackFactory(
          service: FakeMusicService(),
          wifiQuality: AudioQuality.max,
          mobileQuality: AudioQuality.max,
          transcodingBitrate: TranscodingBitrate.kb192,
          transcodingCodec: AudioCodec.aac,
          isMobile: false,
          isDownloaded: (_) async => true,
          localPath: (id) async => '/offline/$id',
          savedTrack: saved,
        );

    test('a download queued from a list row takes the saved loudness, and '
        'it reaches the ReplayGain context', () async {
      final track = await factory((_) async => _fullItem).build(_listRow);
      expect(track.playbackSource, 'Offline (Cache)');
      expect(track.track.trackGain, -7.5);
      expect(track.track.albumPeak, 0.99);
      final context = ReplayGainContext.of(
        track,
        [track],
        index: 0,
        shuffle: false,
      );
      expect(context.trackGain, -7.5);
      expect(context.albumGain, -6.25);
      expect(context.trackPeak, 0.98);
    });

    test('an entry with its own gains does not read the row', () async {
      var reads = 0;
      final track = await factory((_) async {
        reads++;
        return _fullItem;
      }).build(_listRow.copyWith(trackGain: -1));
      expect(reads, 0);
      expect(track.track.trackGain, -1);
      expect(track.track.albumGain, isNull);
    });
  });
}

class _FailingItemService extends FakeMusicService {
  _FailingItemService({super.downloadUrlProvider});

  @override
  Future<MediaEntity?> getItem(String itemId) async {
    getItemCalls.add(itemId);
    throw StateError('server said no');
  }
}
