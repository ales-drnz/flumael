// What keeps the songs on the device and the index of them together: what the
// app saved by itself goes within its limit and nothing else does, the disk and
// the index are compared without ever taking a folder that is away for an empty
// one, and what the system holds is neither lost nor in the way of the rest.
import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart' show SqliteException;
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/downloads/download_failure.dart';
import 'package:flumael/infrastructure/downloads/download_index_store.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/storage/cache_controller.dart';
import 'package:flumael/infrastructure/storage/cache_settings_provider.dart';
import 'package:flumael/infrastructure/storage/device_space.dart';
import 'package:flumael/infrastructure/storage/orphan_sweep.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/infrastructure/storage/songs_in_use.dart';
import 'package:flumael/infrastructure/storage/storage_usage.dart';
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

class _Servers extends MusicServiceController {
  @override
  MusicServiceControllerState build() => MusicServiceControllerState(
    servers: [
      for (final id in [_a, _b])
        MusicServer(id: id, name: id, url: 'http://x', type: 'jellyfin'),
    ],
    deviceId: 'device',
  );
}

class _Playback implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Network extends DeviceNetwork {
  @override
  Future<bool> onMobileData() async => false;
  @override
  Stream<void> get connections => const Stream.empty();
}

const _a = 'aaaaaaaa-1111-4222-8333-444444444444';
const _b = 'bbbbbbbb-1111-4222-8333-444444444444';
const _mb = 1024 * 1024;
const _gb = 1024 * _mb;

MediaEntity _track(String id) => MediaEntity(
  id: id,
  name: id,
  type: MediaItemType.song,
  albumId: 'al$id',
  codec: 'flac',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late LocalMusicDatabase db;
  late DownloadIndexStore rows;
  late ProviderContainer c;
  late SharedPreferences prefs;
  late List<String> asked;
  final locked = <String>[];

  setUp(() {
    HttpOverrides.global = null;
    tmp = installMemoryPathProvider(prefix: 'flumael_kept_songs_');
    for (final id in [_a, _b]) {
      ServerStoragePaths.invalidateKnownDirsForServer(id);
    }
    db = memoryDatabase();
    rows = DownloadIndexStore(db);
    asked = [];
  });

  tearDown(() {
    for (final path in locked) {
      Process.runSync('chmod', ['755', path]);
    }
    locked.clear();
    removeMemoryPathProvider(tmp);
  });

  /// Nothing can be deleted from [dir]: what a file held open is like.
  void lock(Directory dir) {
    Process.runSync('chmod', ['555', dir.path]);
    locked.add(dir.path);
  }

  /// A song of [size] on disk, sparse, played [age] ago, with its row unless
  /// [automatic] is null.
  Future<File> song(
    String id, {
    String server = _a,
    String ext = 'flac',
    int size = 1000,
    bool? automatic = false,
    Duration age = Duration.zero,
    MediaEntity? track,
  }) async {
    final file = File(await ServerStoragePaths.songPath(server, id, ext));
    final out = await file.open(mode: FileMode.write);
    await out.writeFrom([1, 2, 3]);
    await out.truncate(size);
    await out.close();
    await file.setLastModified(DateTime.now().subtract(age));
    if (automatic != null) {
      await rows.upsert(
        server,
        DownloadEntry.of(
          (track ?? _track(id)).copyWith(size: size),
          format: ext,
          ext: ext,
          bitrate: track?.bitRate,
          automatic: automatic,
        ),
      );
    }
    return file;
  }

  Future<DownloadService> boot({
    Map<String, Object> saved = const {'auto_save_gb': 32},
    DeviceSpace? Function()? space,
  }) async {
    SharedPreferences.setMockInitialValues(saved);
    prefs = await SharedPreferences.getInstance();
    final music = FakeMusicService(
      downloadUrlProvider: (id) {
        asked.add(id);
        throw const SocketException('unreachable');
      },
    );
    c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(db),
        deviceNetworkProvider.overrideWithValue(_Network()),
        deviceSpaceReaderProvider.overrideWithValue(() async => space?.call()),
        playbackServiceProvider.overrideWithValue(_Playback()),
        currentServerIdProvider.overrideWithValue(_a),
        ownServerIdProvider.overrideWithValue(_a),
        musicServiceProvider.overrideWithValue(music),
        catalogueServiceProvider.overrideWithValue(music),
        ownMusicServiceProvider.overrideWithValue(music),
        musicServiceControllerProvider.overrideWith(_Servers.new),
      ],
    );
    addTearDown(c.dispose);
    c.listen(downloadServiceProvider, (_, _) {});
    final service = c.read(downloadServiceProvider.notifier);
    await service.loaded;
    await pumpEventQueue();
    return service;
  }

  Future<Map<String, bool>> automatic() async => {
    for (final r in await db.select(db.downloads).get()) r.itemId: r.automatic,
  };

  void play(List<String> ids, {String server = _a}) {
    final stop = c
        .read(songsInUseProvider)
        .register(() => [for (final id in ids) (serverId: server, itemId: id)]);
    addTearDown(stop);
  }

  group('what the app saved by itself', () {
    test('goes within its limit, the least recently played first, over all the '
        'servers', () async {
      final kept = await song(
        'asked',
        size: 3 * _gb,
        age: const Duration(days: 9),
      );
      final old = await song(
        'old',
        size: _gb,
        automatic: true,
        age: const Duration(days: 4),
      );
      final other = await song(
        'other',
        server: _b,
        size: _gb,
        automatic: true,
        age: const Duration(days: 3),
      );
      final young = await song('new', size: _gb, automatic: true);
      final service = await boot();
      expect(await service.autoSaveOver(2), _gb);
      expect(await service.autoSaveOver(8), 0);
      expect(await service.autoSaveOver(0), 3 * _gb);
      expect(old.existsSync(), isTrue, reason: 'asking deletes nothing');

      await c.read(autoSaveGbProvider.notifier).set(2);
      await service.enforceAutoSave();
      expect(old.existsSync(), isFalse);
      expect([kept, other, young].every((f) => f.existsSync()), isTrue);
      await c.read(autoSaveGbProvider.notifier).set(0);
      await service.enforceAutoSave();
      expect(await automatic(), {'asked': false});
      expect(other.existsSync(), isFalse);
      expect(kept.existsSync(), isTrue);
    });

    test('never goes while it is in a queue, on disk too', () async {
      final playing = await song(
        'playing',
        size: _gb,
        automatic: true,
        age: const Duration(days: 4),
      );
      final saved = await song(
        'saved',
        server: _b,
        size: _gb,
        automatic: true,
        age: const Duration(days: 3),
      );
      final free = await song('free', size: _gb, automatic: true);
      final service = await boot();
      play(['playing']);
      addTearDown(
        c
            .read(songsInUseProvider)
            .registerSaved(
              (id) async => [if (id == _b) (serverId: _b, itemId: 'saved')],
            ),
      );
      expect(await service.autoSaveOver(0), _gb);
      await c.read(autoSaveGbProvider.notifier).set(0);
      await service.enforceAutoSave();
      expect(playing.existsSync(), isTrue);
      expect(saved.existsSync(), isTrue);
      expect(free.existsSync(), isFalse);
    });

    test('asked for while the others go, it stays', () async {
      for (var i = 0; i < 60; i++) {
        await song(
          't$i',
          size: 100 * _mb,
          automatic: true,
          age: Duration(hours: 100 - i),
        );
      }
      final service = await boot();
      unawaited(c.read(autoSaveGbProvider.notifier).set(0));
      while (service.isTrackDownloadedSync('t0')) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      await service.downloadTrack(_track('t59'));
      await service.enforceAutoSave();
      expect(await automatic(), {'t59': false});
      expect(File(await service.getLocalPath('t59')).existsSync(), isTrue);
      expect(asked, isEmpty);
    });

    test('one the system holds keeps its row', () async {
      final held = await song('held', automatic: true);
      final service = await boot();
      lock(held.parent);
      await c.read(autoSaveGbProvider.notifier).set(0);
      await service.enforceAutoSave();
      expect(held.existsSync(), isTrue);
      expect(await automatic(), {'held': true});
    });

    test('makes room for what is asked for, no more than it needs', () async {
      final old = await song(
        'old',
        size: _gb,
        automatic: true,
        age: const Duration(days: 4),
      );
      final young = await song('new', size: _gb, automatic: true);
      final service = await boot(
        // 20 GB, of which one stays free.
        space: () => DeviceSpace(
          free: _gb + (old.existsSync() ? 0 : _gb),
          total: 20 * _gb,
        ),
      );
      await service.downloadTrack(_track('t').copyWith(size: 500 * _mb));
      expect(asked, ['t']);
      expect(old.existsSync(), isFalse);
      expect(young.existsSync(), isTrue);

      // Not even all of it would do: nothing goes.
      await service.downloadTrack(_track('u').copyWith(size: 5 * _gb));
      expect(c.read(downloadServiceProvider).noRoom?.name, 'u');
      expect(young.existsSync(), isTrue);
    });
  });

  group('the old limit', () {
    Future<void> three() async {
      await song(
        'old',
        size: 6 * _gb,
        automatic: true,
        age: const Duration(days: 4),
      );
      await song(
        'mid',
        size: 6 * _gb,
        automatic: true,
        age: const Duration(days: 2),
      );
      await song('new', size: _gb, automatic: true);
    }

    test('becomes the next choice up, and deletes nothing', () async {
      await three();
      await boot(
        saved: {
          'auto_download_enabled': true,
          'offline_songs_limit_gb': 4,
          'image_cache_limit_mb': 64,
        },
      );
      expect(c.read(autoSaveGbProvider), 8);
      expect(prefs.getKeys(), {'auto_save_gb'});
      expect(await automatic(), {'old': false, 'mid': true, 'new': true});
      await c.read(downloadServiceProvider.notifier).enforceAutoSave();
      expect((await automatic()).length, 3);
    });

    test('with the switch off, all that is here was asked for', () async {
      await three();
      await boot(saved: {'offline_songs_limit_gb': 4});
      expect(c.read(autoSaveGbProvider), 0);
      expect(prefs.getInt('auto_save_gb'), 0);
      expect((await automatic()).values.toSet(), {false});
    });

    test('each has its choice', () async {
      Future<int> of(int? limit) async {
        SharedPreferences.setMockInitialValues({
          'auto_download_enabled': true,
          'offline_songs_limit_gb': ?limit,
        });
        return AutoSaveGb.fromOld(await SharedPreferences.getInstance());
      }

      expect(
        [
          for (final gb in [1, 2, 4, 8, 16, 32, 64, 0, null]) await of(gb),
        ],
        [2, 2, 8, 8, 32, 32, 32, 32, 8],
      );
    });
  });

  group('the disk and the index', () {
    test('every kind of file counts, and goes with "Delete all"', () async {
      final files = [
        await song('w', ext: 'asf', size: 5 * _mb),
        await song('m', ext: 'mpc', size: 5 * _mb),
        await song('auto', size: _mb, automatic: true),
        await song('b', server: _b, ext: 'tta', size: _mb),
      ];
      await boot();
      final before = await c.read(storageUsageProvider.future);
      expect((before.asked, before.automatic), (11 * _mb, _mb));
      expect(
        [for (final s in before.servers) (s.serverId, s.asked, s.automatic)],
        [
          (_a, (bytes: 10 * _mb, count: 2), (bytes: _mb, count: 1)),
          (_b, (bytes: _mb, count: 1), (bytes: 0, count: 0)),
        ],
      );
      final queue = File(
        '${(await ServerStoragePaths.songsDir(_a)).path}/queue_state.json',
      )..writeAsStringSync('{}');

      await c.read(cacheControllerProvider.notifier).clearOffline();
      expect(files.any((f) => f.existsSync()), isFalse);
      expect(await automatic(), isEmpty);
      expect(queue.existsSync(), isTrue);
      expect((await c.read(storageUsageProvider.future)).servers, isEmpty);
    });

    test('a wipe goes on past a file the system holds, and keeps it', () async {
      final held = await song('held');
      final other = await song('free');
      final service = await boot();
      lock(held.parent);
      await c.read(cacheControllerProvider.notifier).clearOfflineForServer(_a);
      expect(other.existsSync(), isFalse);
      expect(await automatic(), {'held': false});
      expect(service.isTrackDownloadedSync('held'), isTrue);
    });

    test('a file with no row goes after an hour; one that is not a song, '
        'never', () async {
      await song('known');
      const old = Duration(hours: 2);
      final stranger = await song('stranger', automatic: null, age: old);
      final young = await song('young', automatic: null);
      final foreign = File('${stranger.parent.path}/notes of mine.txt')
        ..writeAsStringSync('mine')
        ..setLastModifiedSync(DateTime(2020));
      final covers = Directory(
        '${(await ServerStoragePaths.songsDir(_a)).path}/offline_covers/al',
      )..createSync(recursive: true);
      final left = File('${covers.path}/x.jpg.1.tmp')
        ..writeAsBytesSync([1])
        ..setLastModifiedSync(DateTime(2020));
      // No rows at all: the index was lost, not the music.
      final lost = await song('lost', server: _b, automatic: null, age: old);
      final service = await boot();
      await service.reconcile([_a, _b]);
      expect(stranger.existsSync(), isFalse);
      expect(left.existsSync(), isFalse);
      expect([young, foreign, lost].every((f) => f.existsSync()), isTrue);
      expect(await automatic(), {'known': false});
    });

    test('a file that is gone takes its row, and a size is put right, on '
        'every server', () async {
      await song('here', server: _b);
      final gone = await song('gone', server: _b);
      final grown = await song('grown', server: _b);
      final service = await boot();
      gone.deleteSync();
      grown.openSync(mode: FileMode.append)
        ..truncateSync(3000)
        ..closeSync();
      await service.reconcile([_a, _b]);
      expect((await automatic()).keys, {'here', 'grown'});
      final usage = await c.read(storageUsageProvider.future);
      expect(usage.servers.single.asked, (bytes: 4000, count: 2));
    });

    test('a folder that is away empties nothing', () async {
      for (var i = 0; i < 5; i++) {
        await song('t$i', automatic: i.isEven);
      }
      final dir = await ServerStoragePaths.songsDir(_a);
      final away = dir.renameSync('${dir.path}.away');
      ServerStoragePaths.invalidateKnownDirsForServer(_a);
      final service = await boot(saved: {'auto_save_gb': 0});
      await service.reconcile([_a]);
      await service.enforceAutoSave();
      expect(await automatic(), hasLength(5));

      if (dir.existsSync()) dir.deleteSync(recursive: true);
      away.renameSync(dir.path);
      await service.rowsChanged(_a);
      await service.reconcile([_a]);
      expect(service.isTrackDownloadedSync('t1'), isTrue);
      expect(await automatic(), hasLength(5));
    });

    test('a song cut short is asked for again', () async {
      // Three minutes at 1000 kbps: 22.5 MB.
      final whole = _track(
        'cut',
      ).copyWith(bitRate: 1000000, durationTicks: 180 * 10000000);
      final file = await song('cut', size: 22500000, track: whole);
      file.openSync(mode: FileMode.append)
        ..truncateSync(_mb)
        ..closeSync();
      final service = await boot();
      expect(service.isTrackDownloadedSync('cut'), isFalse);
      expect(file.existsSync(), isFalse);
      await pumpEventQueue();
      expect(c.read(downloadServiceProvider).batches.values.single, {'cut'});
    });
  });

  test('a delete that fails, on any server, keeps the row', () async {
    final here = await song('a1');
    final there = await song('b1', server: _b);
    final service = await boot();
    lock(here.parent);
    lock(there.parent);
    for (final (server, id) in [(_a, 'a1'), (_b, 'b1')]) {
      await expectLater(
        service.deleteTrackForServer(server, id),
        throwsA(isA<FileSystemException>()),
      );
    }
    expect((await automatic()).keys, {'a1', 'b1'});
    expect(service.isTrackDownloadedSync('a1'), isTrue);
  });

  test('a server removed with a file held loses the rest at once, and that '
      'at a later launch', () async {
    SharedPreferences.setMockInitialValues({});
    final held = await song('held');
    final free = await song('free');
    final cover = File(await ServerStoragePaths.artworkPath(_a, 'cover'))
      ..writeAsBytesSync([1]);
    lock(held.parent);
    await expectLater(
      ServerStoragePaths.deleteServer(_a),
      throwsA(isA<FileSystemException>()),
    );
    expect(held.existsSync(), isTrue);
    expect(free.existsSync(), isFalse);
    expect(cover.existsSync(), isFalse);

    await noteUnfinishedRemoval(_a);
    await finishRemovals({});
    expect(held.existsSync(), isTrue);
    Process.runSync('chmod', ['755', held.parent.path]);
    await finishRemovals({_a});
    expect(held.existsSync(), isTrue, reason: 'it was added again');
    await noteUnfinishedRemoval(_a);
    await finishRemovals({});
    expect(held.parent.parent.existsSync(), isFalse);
  });

  test('a database with no room is a full disk', () {
    final full = SqliteException(
      extendedResultCode: 13,
      message: 'database or disk is full',
    );
    expect(downloadProblemOf(full), DownloadProblem.diskFull);
  });

  group('the free space', () {
    test('a twentieth stays free, between 1 and 10 GB', () {
      int reserve(int gb) => DeviceSpace(free: 0, total: gb * _gb).reserve;
      expect(
        [reserve(8), reserve(100), reserve(2000)],
        [_gb, 5 * _gb, 10 * _gb],
      );
      const space = DeviceSpace(
        free: 30 * _gb,
        freeForAutomatic: 12 * _gb,
        total: 100 * _gb,
      );
      expect((space.room, space.roomForAutomatic), (25 * _gb, 7 * _gb));
      expect(const DeviceSpace(free: 1, total: _gb).room, 0);
    });

    test('is what the system says', () async {
      final space = (await readDeviceSpace())!;
      final df = await Process.run('df', [
        '-B1',
        '--output=avail,size',
        tmp.path,
      ]);
      final [avail, size] = [
        for (final n
            in '${df.stdout}'.split('\n')[1].trim().split(RegExp(r'\s+')))
          int.parse(n),
      ];
      expect(space.total, size);
      expect(space.free, closeTo(avail, 200 * _mb));
      expect(space.freeForAutomatic, space.free);
    }, skip: !Platform.isLinux);
  });
}
