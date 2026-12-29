// When the feed is built: once a day, by itself. A server that is down costs
// nothing that was already there.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart' as native;
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed_store.dart';
import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/for_you/taste_answers_store.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/player/providers/play_event_providers.dart';
import 'package:flumael/shared/providers/taste_answers_provider.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'listener_simulation.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.root);
  final String root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
  @override
  Future<String?> getApplicationCachePath() async => root;
}

class _Server extends SimServer {
  _Server() : super(SimLibrary(), const {}, const {});
  bool down = false;

  /// Holds the answers back until it completes.
  Completer<void>? gate;

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) {
    if (down) throw const SocketException('down');
    return super.getSongs(limit: limit, sortBy: sortBy);
  }

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) async {
    if (down) throw const SocketException('down');
    await gate?.future;
    return super.getGenres();
  }
}

class _Network extends DeviceNetwork {
  final back = StreamController<void>.broadcast(sync: true);

  @override
  Future<bool> onMobileData() async => false;
  @override
  Stream<void> get connections => back.stream;
}

void main() {
  late Directory temp;
  late LocalMusicDatabase db;
  late _Server server;
  late ProviderContainer container;
  late _Network network;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('for_you_feed_provider');
    PathProviderPlatform.instance = _Paths(temp.path);
    ServerStoragePaths.resetRootsForTesting();
    db = LocalMusicDatabase.forTesting(native.NativeDatabase.memory());
    server = _Server();
    network = _Network();
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        ownServerIdProvider.overrideWithValue('s'),
        ownMusicServiceProvider.overrideWithValue(server),
        localMusicDatabaseProvider.overrideWithValue(db),
        deviceNetworkProvider.overrideWithValue(network),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
    temp.deleteSync(recursive: true);
  });

  Future<ForYouFeed> read() {
    container.invalidate(forYouFeedProvider);
    return container.read(forYouFeedProvider.future);
  }

  /// Leaves the feed on disk as if made yesterday.
  Future<void> age() async {
    final today = (await ForYouFeedStore(() => 's').load())!;
    await container
        .read(forYouFeedStoreProvider)
        .save(
          ForYouFeed(
            mixes: today.mixes,
            serverId: 's',
            day: today.day - 1,
            listens: today.listens,
          ),
        );
  }

  test('built once, then read back all day without a request', () async {
    final feed = await read();
    expect(feed.mixes, isNotEmpty);
    expect(feed.day, ForYouFeed.dayOf(DateTime.now()));
    final asked = server.requests;
    // Another launch too, which counts its listens from nothing.
    container.read(playEventRevisionProvider.notifier).bump();
    expect((await read()).mixes.first.tracks, feed.mixes.first.tracks);
    expect(server.requests, asked);
  });

  test('answers build it again at once, and only new ones do', () async {
    await read();
    final keep = container.read(tasteAnswersControllerProvider.notifier).keep;
    final genre = (await server.getGenres()).first;
    final answers = TasteAnswers(genres: {genreKey(genre.name): genre.name});
    await keep('s', answers);
    final asked = server.requests;
    final feed = await container.read(forYouFeedProvider.future);
    expect(server.requests, greaterThan(asked));
    expect(feed.answers, answers.signature);

    final built = server.requests;
    // Read back from the disk, as at the next launch.
    container.invalidate(tasteAnswersControllerProvider);
    await read();
    expect(server.requests, built);
  });

  test('answers for another server change nothing here', () async {
    await read();
    final asked = server.requests;
    await container
        .read(tasteAnswersControllerProvider.notifier)
        .keep('other', const TasteAnswers(genres: {'rock': 'Rock'}));
    await read();
    expect(server.requests, asked);
    expect((await TasteAnswersStore.load('other')).hasGenre('rock'), isTrue);
  });

  test('a new day builds it again', () async {
    await read();
    await age();
    final asked = server.requests;
    final feed = await read();
    expect(server.requests, greaterThan(asked));
    expect(feed.day, ForYouFeed.dayOf(DateTime.now()));
  });

  test("yesterday's are in sight while today's are made", () async {
    final before = await read();
    await age();
    // Another launch: nothing in memory.
    container.read(forYouFeedStoreProvider).reset();
    container
      ..invalidate(savedForYouFeedProvider)
      ..invalidate(forYouFeedProvider);
    final gate = server.gate = Completer();
    final other = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        ownServerIdProvider.overrideWithValue('s'),
        ownMusicServiceProvider.overrideWithValue(server),
        localMusicDatabaseProvider.overrideWithValue(db),
        deviceNetworkProvider.overrideWithValue(network),
      ],
    );
    addTearDown(other.dispose);
    other
      ..listen(forYouCardsProvider, (_, _) {})
      ..listen(forYouFirstBuildProvider, (_, _) {});
    await other.read(savedForYouFeedProvider.future);
    await pumpEventQueue();
    expect(other.read(forYouFeedProvider).hasValue, isFalse);
    expect(
      [for (final m in other.read(forYouCardsProvider)) m.id],
      [for (final m in before.mixes) m.id],
    );
    expect(other.read(forYouFirstBuildProvider), isFalse);

    gate.complete();
    final today = await other.read(forYouFeedProvider.future);
    expect(today.day, ForYouFeed.dayOf(DateTime.now()));
    expect(other.read(forYouCardsProvider), same(today.mixes));
  });

  test('the first ones ever are said to be on their way', () async {
    final gate = server.gate = Completer();
    container.listen(forYouFirstBuildProvider, (_, _) {});
    await container.read(savedForYouFeedProvider.future);
    await pumpEventQueue();
    expect(container.read(forYouFirstBuildProvider), isTrue);
    gate.complete();
    await container.read(forYouFeedProvider.future);
    await pumpEventQueue();
    expect(container.read(forYouFirstBuildProvider), isFalse);
  });

  test('a server that is down leaves the one of yesterday', () async {
    final before = await read();
    await age();
    server.down = true;
    final feed = await read();
    expect(
      [for (final m in feed.mixes) m.id],
      [for (final m in before.mixes) m.id],
    );
    // Still yesterday's: the next occasion tries again.
    server.down = false;
    expect((await read()).day, ForYouFeed.dayOf(DateTime.now()));
  });

  test("today's come as soon as the network is back", () async {
    await read();
    await age();
    server.down = true;
    container.invalidate(forYouFeedProvider);
    container.listen(forYouFeedProvider, (_, _) {});
    final old = await container.read(forYouFeedProvider.future);
    final today = ForYouFeed.dayOf(DateTime.now());
    expect(old.day, today - 1);
    expect(network.back.hasListener, isTrue);

    server.down = false;
    network.back.add(null);
    expect((await container.read(forYouFeedProvider.future)).day, today);
    // Nothing is waited for any more.
    await pumpEventQueue();
    expect(network.back.hasListener, isFalse);
    final asked = server.requests;
    network.back.add(null);
    await container.read(forYouFeedProvider.future);
    expect(server.requests, asked);
  });

  test('a feed is written whole or not at all', () async {
    await read();
    final dir = await ServerStoragePaths.songsDir('s');
    final file = File('${dir.path}/${ForYouFeedStore.fileName}');
    final before = file.readAsStringSync();
    final open = file.openSync();
    addTearDown(open.closeSync);
    await age();
    // Who was reading the old one still reads it to the end.
    expect(utf8.decode(open.readSync(open.lengthSync())), before);
    expect(file.readAsStringSync(), isNot(before));
    expect(
      [for (final f in dir.listSync()) f.path].where((p) => p.endsWith('.tmp')),
      isEmpty,
    );
  });
}
