// The offline cover store (`<persistentRoot>/<serverId>/offline_covers/`).
//
// One cover per album is kept beside the audio, and no tag is written into the
// file. What this suite pins is that a download leaves exactly that behind,
// that it is found again with no server, that a file with no stored cover still
// yields its embedded one (and is parsed once), and that the cover goes when
// the last track of its album does.
//
// The download goes over a real loopback HTTP server: the already-downloaded
// shortcut in `downloadTrack` skips the post-download steps, cover included.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

/// See `download_service_metadata_test.dart`: keeps
/// `PlaybackSettingsController` from reaching the audio engine.
class _FakePlaybackService implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

const _server = 'cccccccc-0000-4000-8000-000000000003';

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
  late HttpServer http;
  late ProviderContainer container;
  late DownloadService service;
  late FakeMusicService music;
  final cover = Uint8List.fromList(List.generate(2048, (i) => i % 256));

  Future<File> coverFile(String albumKey) async =>
      File(await ServerStoragePaths.offlineCoverPath(_server, albumKey));

  setUp(() async {
    // The test binding answers every HTTP request with 400.
    HttpOverrides.global = null;
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) {
      request.response
        ..statusCode = 200
        ..add(List<int>.filled(4096, 1));
      request.response.close();
    });

    tmp = installMemoryPathProvider(prefix: 'flumael_cover_test_');
    ServerStoragePaths.invalidateKnownDirsForServer(_server);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    music = FakeMusicService(
      preScaled: true,
      artworkProvider: (_) => cover,
      downloadUrlProvider: (id) =>
          ('http://${http.address.host}:${http.port}/$id', 'mp3'),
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
    container.dispose();
    await http.close(force: true);
    removeMemoryPathProvider(tmp);
  });

  test('a download leaves one cover per album, readable offline', () async {
    await service.downloadTrack(_track('t1', albumId: 'alb1'));
    await service.downloadTrack(_track('t2', albumId: 'alb1'));

    expect(await (await coverFile('alb1')).readAsBytes(), cover);
    // Keyed by album: the second track neither fetched nor wrote again.
    expect(music.artworkCalls, ['alb1']);
    expect(await service.readOfflineArtwork('t2'), cover);

    final covers = Directory(
      '${(await ServerStoragePaths.songsDir(_server)).path}/'
      '${ServerStoragePaths.offlineCoversDirName}',
    );
    final files = covers.listSync(recursive: true).whereType<File>().toList();
    expect(files, hasLength(1), reason: 'no temp file left behind');
  });

  test('a track without an album keys its cover by its own id', () async {
    await service.downloadTrack(_track('solo'));
    expect(await (await coverFile('solo')).exists(), isTrue);
    expect(await service.readOfflineArtwork('solo'), cover);
  });

  test('the cover goes with the last track of its album, not before', () async {
    await service.downloadTrack(_track('t1', albumId: 'alb1'));
    await service.downloadTrack(_track('t2', albumId: 'alb1'));

    await service.deleteTrack('t1');
    expect(await (await coverFile('alb1')).exists(), isTrue);

    await service.deleteTrack('t2');
    expect(await (await coverFile('alb1')).exists(), isFalse);
  });

  test('a pre-store download yields its embedded cover, once', () async {
    await service.downloadTrack(_track('old', albumId: 'albOld'));
    // No cover file, and the audio file carrying the cover in its tags.
    await (await coverFile('albOld')).delete();
    final audio = File(await service.getLocalPath('old'));
    final embedded = Uint8List.fromList(
      List.generate(900, (i) => 255 - i % 256),
    );
    await audio.writeAsBytes(_mp3WithPicture(embedded));

    expect(await service.readOfflineArtwork('old'), embedded);
    expect(
      await (await coverFile('albOld')).readAsBytes(),
      embedded,
      reason: 'copied into the store so the file is parsed only once',
    );
  });

  test('nothing to find means null, not a throw', () async {
    expect(await service.readOfflineArtwork('never-downloaded'), isNull);
  });
}

/// An `.mp3`-named file is what the harness downloads, so the "legacy" file
/// is written as MP3 with an ID3v2.3 APIC frame.
Uint8List _mp3WithPicture(Uint8List image) {
  final apic = [0, ...ascii.encode('image/jpeg'), 0, 3, 0, ...image];
  final size = apic.length;
  final frame = [
    ...ascii.encode('APIC'),
    (size >> 24) & 0xFF,
    (size >> 16) & 0xFF,
    (size >> 8) & 0xFF,
    size & 0xFF,
    0,
    0,
    ...apic,
  ];
  final tag = frame.length;
  return Uint8List.fromList([
    ...ascii.encode('ID3'),
    3,
    0,
    0,
    (tag >> 21) & 0x7F,
    (tag >> 14) & 0x7F,
    (tag >> 7) & 0x7F,
    tag & 0x7F,
    ...frame,
    ...List<int>.filled(256, 0),
  ]);
}
