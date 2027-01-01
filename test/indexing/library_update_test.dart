// "Update library" as the app runs it: the notice that shows it, a folder gone
// back to, and the quiet look for what is new.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_factory.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/library_check_provider.dart';
import 'package:flumael/infrastructure/servers/local/folder_bookmarks.dart';
import 'package:flumael/infrastructure/servers/local/local_indexing_service.dart';
import 'package:flumael/infrastructure/servers/local/local_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_options.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/providers/image_cache_generation.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_music_service.dart';
import '../helpers/memory_database.dart';
import '../helpers/memory_path_provider.dart';
import '../helpers/tagged_mp3.dart';

const _bookmarks = MethodChannel('com.flumael/bookmarks');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;
  late LocalMusicDatabase db;
  late Directory folder;
  late SharedPreferences prefs;

  setUp(() async {
    installMemoryPathProvider(prefix: 'flumael_update_test_');
    folder = Directory.systemTemp.createTempSync('flumael_update_');
    db = memoryDatabase();
    SharedPreferences.setMockInitialValues({
      'music_service_config': jsonEncode({
        'deviceId': 'd',
        'servers': [
          {'id': 'f', 'name': 'Folder', 'url': folder.path, 'type': 'local'},
        ],
        'currentServerId': null,
      }),
    });
    prefs = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(db),
      ],
    );
  });

  tearDown(() async {
    FolderBookmarks.debugIsNeeded = null;
    await pumpEventQueue();
    container.dispose();
    folder.deleteSync(recursive: true);
  });

  Future<void> song(String path) async {
    final file = File('${folder.path}/$path')
      ..parent.createSync(recursive: true);
    await file.writeAsBytes(List.filled(64, 7));
  }

  LocalIndexingState indexing() => container.read(localIndexingProvider);

  Future<void> until(FutureOr<bool> Function() done) async {
    for (var i = 0; i < 200 && !await done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    expect(await done(), isTrue);
  }

  Future<int> songs() async => (await db.select(db.localTracks).get()).length;

  LocalMusicService library() => LocalMusicService(
    db: db,
    serverId: 'f',
    serverName: 'Folder',
    rootPath: folder.path,
    indexingNotifier: container.read(localIndexingProvider.notifier),
  );

  test('going back to a folder that was read leaves no notice on, and finds '
      'what is new', () async {
    await song('Ann/Sea/01.mp3');
    final controller = container.read(musicServiceControllerProvider.notifier);
    await container.read(musicServiceControllerProvider.future);
    final server = container
        .read(musicServiceControllerProvider)
        .value!
        .servers
        .single;
    await controller.connectToServer(server);
    await until(() async => await songs() == 1 && !indexing().isIndexing);

    await controller.logout();
    await song('Ann/Sky/01.mp3');
    controller.debugForgetLooks();
    await controller.connectToServer(server);
    await until(() async => await songs() == 2);
    await until(() => !indexing().isIndexing);

    // And the button answers.
    await song('Ann/Sun/01.mp3');
    final Object service = controller.service!;
    await (service as LocalMusicService).startIndexing(force: true);
    expect(await songs(), 3);
    expect(indexing().isIndexing, isFalse);
  });

  group('a folder', () {
    late Directory second;
    late Completer<void> gate;
    late List<_Held> held;
    late MusicServiceController controller;
    var holds = 0;

    /// The next [holds] services read slowly, until [gate] opens, and are slow
    /// to stop too.
    setUp(() async {
      holds = 0;
      held = [];
      gate = Completer();
      second = Directory.systemTemp.createTempSync('flumael_update_2_');
      addTearDown(() => second.deleteSync(recursive: true));
      File('${second.path}/new.mp3').writeAsBytesSync(List.filled(64, 7));
      await song('Ann/Sea/01.mp3');
      container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          localMusicDatabaseProvider.overrideWithValue(db),
          musicServiceFactoryProvider.overrideWith(
            (ref) => _SlowFactory(ref, (server) {
              if (holds-- <= 0) return null;
              final folder = _Held(
                gate.future,
                db: db,
                serverId: server.id,
                serverName: server.name,
                folder: server.url,
                indexingNotifier: ref.read(localIndexingProvider.notifier),
              );
              held.add(folder);
              return folder;
            }),
          ),
        ],
      );
      await container.read(musicServiceControllerProvider.future);
      controller = container.read(musicServiceControllerProvider.notifier);
    });

    MusicServer named(String id) => container
        .read(musicServiceControllerProvider)
        .value!
        .servers
        .firstWhere((s) => s.id == id);

    Future<List<String>> paths() async => [
      for (final t in await db.select(db.localTracks).get()) t.filePath,
    ];

    test(
      'changed while it is read has only the songs of the new one',
      () async {
        holds = 1;
        await controller.connectToServer(named('f'));
        await until(() => held.single.reading);
        await controller.updateServer(id: 'f', url: second.path);
        // Nor does "Update library" go before it.
        final Object now = controller.service!;
        unawaited((now as IndexedLibrary).startIndexing(force: true));
        // Long enough for the new one, had it not waited.
        await Future<void>.delayed(const Duration(milliseconds: 400));
        expect(await paths(), isEmpty);
        gate.complete();
        await until(
          () async => (await paths()).contains('${second.path}/new.mp3'),
        );
        await until(() => !indexing().isIndexing);
        expect(held.single.stopped, isTrue);
        expect(await paths(), ['${second.path}/new.mp3']);
      },
    );

    test('changed right after it was read is read again', () async {
      await controller.connectToServer(named('f'));
      await until(() async => await songs() == 1 && !indexing().isIndexing);
      await controller.updateServer(id: 'f', url: second.path);
      await until(() async => '${await paths()}' == '[${second.path}/new.mp3]');
    });

    test('left while it is read is not read any more, and leaves nothing when '
        'it is removed', () async {
      holds = 1;
      await controller.connectToServer(named('f'));
      await until(() => held.single.reading);
      await controller.login(
        name: 'Second',
        url: second.path,
        username: '',
        password: '',
        type: 'local',
      );
      expect(held.single.stopped, isTrue);
      await until(() async => (await paths()).isNotEmpty);
      final removed = controller.removeServer('f');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      gate.complete();
      await removed;
      await pumpEventQueue();
      expect(await paths(), ['${second.path}/new.mp3']);

      // Whoever still holds it cannot start it again.
      await held.single.startIndexing(force: true);
      await held.single.lookForChanges();
      expect(await songs(), 1);
    });

    test('just added is not looked at again at once', () async {
      await controller.login(
        name: 'Second',
        url: second.path,
        username: '',
        password: '',
        type: 'local',
      );
      await until(() async => await songs() == 1 && !indexing().isIndexing);
      File('${second.path}/b.mp3').writeAsBytesSync(List.filled(64, 7));
      await controller.lookForChanges();
      expect(await songs(), 1);
    });
  });

  test('asked for a library it already has, it shows no run', () async {
    await song('Ann/Sea/01.mp3');
    await library().startIndexing();
    final seen = <bool>[];
    container.listen(localIndexingProvider, (_, s) => seen.add(s.isIndexing));
    await library().startIndexing();
    expect(seen, isEmpty);
  });

  test('a quiet look shows itself only with something to read', () async {
    await song('Ann/Sea/01.mp3');
    final service = library();
    await service.startIndexing();
    final revision = indexing().revision;
    final seen = <bool>[];
    container.listen(
      localIndexingProvider.select((s) => s.isIndexing),
      (_, now) => seen.add(now),
    );
    await service.lookForChanges();
    expect(seen, isEmpty);
    expect(indexing().revision, revision, reason: 'no list is read again');

    await song('Ann/Sky/01.mp3');
    await service.lookForChanges();
    await pumpEventQueue();
    expect(seen, [true, false]);
    expect(indexing().revision, greaterThan(revision));
  });

  test('"Update library" during a quiet look is seen, and reads all', () async {
    await song('Ann/Sea/01.mp3');
    final service = library();
    await service.startIndexing();
    await song('Ann/Sky/01.mp3');
    final quiet = service.lookForChanges();
    final asked = service.startIndexing(force: true);
    await Future.wait([quiet, asked]);
    expect(await songs(), 2);
    expect(indexing().isIndexing, isFalse);
  });

  test('stopped at once, a run ends and can be asked for again', () async {
    await song('Ann/Sea/01.mp3');
    final service = library();
    final run = service.startIndexing();
    await Future<void>.delayed(Duration.zero);
    service.cancelIndexing();
    await run.timeout(const Duration(seconds: 10));
    expect(indexing().isIndexing, isFalse);
    await service.startIndexing(force: true);
    expect(await songs(), 1);
  });

  test('a folder that is away is not said to be up to date', () {
    container.read(localIndexingProvider.notifier)
      ..startIndexing('f')
      ..finishIndexing('f', const IndexingOutcome(failed: true));
    expect(indexing().isIndexing, isFalse);
    expect(indexing().lastIndexedAt, isEmpty);
  });

  test('nor is one whose songs could not be written', () async {
    await song('Ann/Sea/01.mp3');
    await db.customStatement(
      'CREATE TRIGGER full BEFORE INSERT ON local_tracks '
      "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
    );
    await library().startIndexing(force: true);
    expect(await songs(), 0);
    expect(indexing().lastIndexedAt, isEmpty);
  });

  for (final (what, had, rebuild) in [
    ('changed in the files', true, false),
    ('put in files that had none', false, false),
    ('changed, seen by a rebuild', true, true),
  ]) {
    test('a cover $what is made again', () async {
      final picture = File('test/fixtures/audio/cover.jpg').readAsBytesSync();
      final file = File('${folder.path}/01.mp3');
      Future<void> write(List<int>? picture) => file.writeAsBytes(
        taggedMp3(artist: 'Ann', album: 'Sea', title: 'A', picture: picture),
      );
      await write(had ? picture : null);
      final service = library();
      await service.startIndexing();
      final album = (await db.select(db.localTracks).get()).single.albumId!;
      Future<String?> cover() => ArtworkCacheService.getOrFetch(
        service: service,
        serverId: 'f',
        itemId: album,
      );
      final before = await cover();
      expect(before, had ? isNotNull : isNull);
      // Told from the one made next.
      if (before != null) File(before).writeAsBytesSync([1]);

      final generation = container.read(imageCacheGenerationProvider);
      await write([...picture, 0, 0]);
      await file.setLastModified(DateTime(2024));
      await service.startIndexing(force: true, override: rebuild);
      await until(
        () => container.read(imageCacheGenerationProvider) > generation,
      );
      expect(File((await cover())!).lengthSync(), greaterThan(1));
    });
  }

  test('a new image in a folder has its cover made again', () async {
    await song('Ann/Sea/01.mp3');
    final service = library();
    await service.startIndexing();
    final album = (await db.select(db.localTracks).get()).single.albumId!;
    // The app was told once that there is no cover.
    expect(
      await ArtworkCacheService.getOrFetch(
        service: service,
        serverId: 'f',
        itemId: album,
      ),
      isNull,
    );
    expect(
      await ArtworkCacheService.isKnownMissing(serverId: 'f', itemId: album),
      isTrue,
    );
    final generation = container.read(imageCacheGenerationProvider);
    File(
      'test/fixtures/audio/cover.jpg',
    ).copySync('${folder.path}/Ann/Sea/cover.jpg');

    await service.lookForChanges();
    await until(
      () => container.read(imageCacheGenerationProvider) > generation,
    );
    expect(
      await ArtworkCacheService.isKnownMissing(serverId: 'f', itemId: album),
      isFalse,
    );
    expect(
      (await db.select(db.localTracks).get()).single.folderImagePath,
      endsWith('cover.jpg'),
    );

    // One already on disk is not kept for the old image either.
    final file = File(await ServerStoragePaths.artworkPath('f', album));
    await file.writeAsBytes([1]);
    await ArtworkCacheService.forgetCover('f', album);
    expect(file.existsSync(), isFalse);
  });

  group('on iOS', () {
    late List<MethodCall> calls;
    var open = true;

    setUp(() {
      FolderBookmarks.debugIsNeeded = true;
      calls = [];
      open = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_bookmarks, (call) async {
            calls.add(call);
            return switch (call.method) {
              'pickFolder' => {
                'path': folder.path,
                'bookmark': Uint8List.fromList([1, 0, 200, 3]),
              },
              'resolveBookmark' => {'path': folder.path, 'granted': open},
              _ => null,
            };
          });
    });

    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_bookmarks, null),
    );

    String? stored(String id) => prefs.getString('folder_bookmark_$id');

    test(
      'the folder is kept from when it is added to when it is removed',
      () async {
        await container.read(musicServiceControllerProvider.future);
        final controller = container.read(
          musicServiceControllerProvider.notifier,
        );
        final path = await FolderBookmarks.pickFolder();
        await controller.login(
          name: 'Phone',
          url: path!,
          username: '',
          password: '',
          type: 'local',
        );
        final server = container
            .read(musicServiceControllerProvider)
            .value!
            .currentServer!;
        expect(base64Decode(stored(server.id)!), [1, 0, 200, 3]);

        await controller.logout();
        expect(stored(server.id), isNotNull, reason: 'only disconnected');

        // Away this time: the next launch tries again.
        open = false;
        await controller.connectToServer(server);
        expect(stored(server.id), isNotNull);

        open = true;
        calls.clear();
        await controller.connectToServer(server);
        expect(calls.single.method, 'resolveBookmark');
        expect(calls.single.arguments, [1, 0, 200, 3]);

        await controller.removeServer(server.id);
        expect(stored(server.id), isNull);
      },
    );
  });

  test('a look that found the folder away is made again when there is a '
      'network', () async {
    await song('disk/01.mp3');
    final disk = Directory('${folder.path}/disk');
    await prefs.setString(
      'music_service_config',
      jsonEncode({
        'deviceId': 'd',
        'servers': [
          {'id': 'f', 'name': 'Folder', 'url': disk.path, 'type': 'local'},
        ],
        'currentServerId': 'f',
      }),
    );
    final network = _Network();
    final app = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(db),
        deviceNetworkProvider.overrideWithValue(network),
      ],
    );
    addTearDown(app.dispose);
    await app.read(musicServiceControllerProvider.future);
    await until(() async => await songs() == 1);
    await app.read(localIndexingProvider.notifier).whenIdle('f');
    app.read(musicServiceControllerProvider.notifier).debugForgetLooks();

    final away = disk.renameSync('${folder.path}/away');
    app.read(libraryCheckProvider);
    await until(() => app.read(localIndexingProvider.notifier).hasFailed('f'));
    await pumpEventQueue();
    away.renameSync(disk.path);
    await song('disk/02.mp3');
    network.back.add(null);
    await until(() async => await songs() == 2);

    // That one counts.
    await app.read(localIndexingProvider.notifier).whenIdle('f');
    await song('disk/03.mp3');
    network.back.add(null);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(await songs(), 2);
  });

  test(
    'a share is looked at once in a while, and never on mobile data',
    () async {
      const network = MethodChannel('dev.fluttercommunity.plus/connectivity');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var on = 'mobile';
      messenger.setMockMethodCallHandler(network, (_) async => [on]);
      addTearDown(() => messenger.setMockMethodCallHandler(network, null));
      // Something of it is in the index already.
      await db
          .into(db.localTracks)
          .insert(
            LocalTracksCompanion.insert(
              id: 't',
              serverId: 'nas',
              filePath: 'a.mp3',
              title: 'A',
              titleKey: const Value('a'),
            ),
          );
      await prefs.setString(
        'music_service_config',
        jsonEncode({
          'deviceId': 'd',
          'servers': [
            {'id': 'nas', 'name': 'Nas', 'url': 'nas/music', 'type': 'samba'},
          ],
          'currentServerId': 'nas',
        }),
      );
      final share = _Share();
      final app = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          localMusicDatabaseProvider.overrideWithValue(db),
          musicServiceFactoryProvider.overrideWith(
            (ref) => _Factory(ref, share),
          ),
        ],
      );
      addTearDown(app.dispose);
      app.read(libraryCheckProvider);
      await until(() => app.read(musicServiceControllerProvider).hasValue);
      await pumpEventQueue();
      expect(share.looks, 0);

      void comeBack() {
        final binding = TestWidgetsFlutterBinding.instance
          ..handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      }

      on = 'wifi';
      comeBack();
      await until(() => share.looks == 1);
      comeBack();
      await pumpEventQueue();
      expect(share.looks, 1, reason: 'it was a moment ago');
    },
  );
}

class _Network extends DeviceNetwork {
  final back = StreamController<void>.broadcast();

  @override
  Stream<void> get connections => back.stream;
}

class _Factory extends MusicServiceFactory {
  _Factory(super.ref, this.library);

  final _Share library;

  @override
  Future<MusicService?> create(
    MusicServer server, {
    required String deviceId,
    IndexingOptions? indexingOptions,
  }) async => library;
}

class _SlowFactory extends MusicServiceFactory {
  _SlowFactory(super.ref, this.slow);

  final MusicService? Function(MusicServer server) slow;

  @override
  Future<MusicService?> create(
    MusicServer server, {
    required String deviceId,
    IndexingOptions? indexingOptions,
  }) async =>
      slow(server) ??
      await super.create(
        server,
        deviceId: deviceId,
        indexingOptions: indexingOptions,
      );
}

/// A folder whose run writes what it read once [gate] opens, stopped or not.
class _Held extends LocalMusicService {
  _Held(
    this.gate, {
    required super.db,
    required super.serverId,
    required super.serverName,
    required this.folder,
    required super.indexingNotifier,
  }) : super(rootPath: folder);

  final Future<void> gate;
  final String folder;
  bool reading = false;
  bool stopped = false;

  @override
  LocalIndexingService createIndexingService() =>
      _HeldRun(this, db: db, serverId: serverId, rootPath: folder);
}

class _HeldRun extends LocalIndexingService {
  _HeldRun(
    this.of, {
    required this.db,
    required this.serverId,
    required super.rootPath,
  }) : super(
         db: db,
         serverId: serverId,
         onProgress: ({required scanned, required total, currentFile}) {},
         onDone: (_) {},
       );

  final _Held of;
  final LocalMusicDatabase db;
  final String serverId;

  @override
  void cancel() => of.stopped = true;

  @override
  Future<void> startIndexing({
    bool force = false,
    bool override = false,
    bool quiet = false,
  }) async {
    of.reading = true;
    await of.gate;
    await db
        .into(db.localTracks)
        .insert(
          LocalTracksCompanion.insert(
            id: 'old',
            serverId: serverId,
            filePath: '${of.folder}/old.mp3',
            title: 'Old',
          ),
        );
    of.reading = false;
  }
}

class _Share extends FakeMusicService implements IndexedLibrary {
  int looks = 0;

  @override
  Future<void> lookForChanges() async => looks++;

  @override
  bool retire() => false;

  @override
  Future<List<MediaEntity>> filedNow(List<MediaEntity> tracks) async => tracks;
}
