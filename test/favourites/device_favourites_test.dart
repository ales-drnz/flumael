// The favourites that stay on this device: what lists them, what a heart
// writes, and what the server hears of it.
import 'package:drift/native.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/favourites/favourites_place.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/favourite_songs_provider.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

MediaEntity _song(int i, {bool favourite = false}) => MediaEntity(
  id: 's$i',
  name: 'Song $i',
  type: MediaItemType.song,
  isFavorite: favourite,
  artworkVersion: 'v1',
);

class _Server extends NullMusicService {
  /// What it has as favourites, in its own order.
  List<MediaEntity> songs = [for (var i = 0; i < 450; i++) _song(i)];
  final toggled = <(String, bool)>[];
  bool away = false;

  @override
  ServiceCapabilities get capabilities => const ServiceCapabilities();

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async {
    if (away && startIndex > 0) throw Exception('gone');
    return songs.skip(startIndex).take(limit).toList();
  }

  @override
  Future<void> toggleFavorite(String itemId, bool isFavorite) async =>
      toggled.add((itemId, isFavorite));
}

class _ServerId extends Notifier<String> {
  @override
  String build() => 'one';

  void go(String id) => state = id;
}

final _serverId = NotifierProvider<_ServerId, String>(_ServerId.new);

void main() {
  late SharedPreferences prefs;
  late LocalMusicDatabase db;
  late _Server server;
  late ProviderContainer c;

  void launch() {
    c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(db),
        ownServerIdProvider.overrideWith((ref) => ref.watch(_serverId)),
        ownMusicServiceProvider.overrideWithValue(server),
        activeRoomLibraryProvider.overrideWithValue(null),
      ],
    );
    addTearDown(c.dispose);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    server = _Server();
    launch();
  });

  bool heart(MediaEntity e) => c
      .read(favoritesRepositoryProvider)
      .effectiveFavorite(e.id, serverIsFavorite: e.isFavorite);
  FavouritesPlace place() => c.read(favouritesOnDeviceProvider.notifier);
  Future<void> loaded() async {
    c.read(favoritesRepositoryProvider);
    await pumpEventQueue();
  }

  Future<List<String>> songs() async => [
    for (final t in await favouriteSongsNow(c)) t.id,
  ];

  test('on the server by default, which hears of every heart', () async {
    await toggleFavoriteIn(c, _song(900));
    expect(server.toggled, [('s900', true)]);
    expect(await songs(), hasLength(451));
    expect((await songs()).first, 's900', reason: 'the last added comes first');
  });

  test('copied, all of them are here in their order', () async {
    await place().keepHere(copy: true);
    await loaded();
    expect(await songs(), [for (var i = 0; i < 450; i++) 's$i']);
    expect(heart(_song(3)), isTrue);
  });

  test('from nothing, what the server says does not count', () async {
    await place().keepHere();
    await loaded();
    expect(await songs(), isEmpty);
    expect(heart(_song(3, favourite: true)), isFalse);
  });

  test('a heart stays here and is there at the next launch', () async {
    await place().keepHere();
    await loaded();
    await toggleFavoriteIn(c, _song(1));
    await toggleFavoriteIn(c, _song(2));
    await toggleFavoriteIn(c, _song(1, favourite: true));
    expect(server.toggled, isEmpty);

    launch();
    await loaded();
    expect(await songs(), ['s2']);
    expect(heart(_song(2)), isTrue);
    expect(heart(_song(1, favourite: true)), isFalse);
    // Its cover's version would grow old here.
    expect((await favouriteSongsNow(c)).single.artworkVersion, isNull);
  });

  test('a change heard from the server does not touch those here', () async {
    await place().keepHere();
    await loaded();
    await toggleFavoriteIn(c, _song(1));
    c
        .read(favoritesRepositoryProvider.notifier)
        .applyServerFavorite('s1', false);
    expect(heart(_song(1)), isTrue);
  });

  test('a copy that fails changes nothing', () async {
    server.away = true;
    await expectLater(place().keepHere(copy: true), throwsException);
    expect(c.read(favouritesOnDeviceProvider), isFalse);
    expect(await place().hasKept(), isFalse);
  });

  test('back to the server, those of this device wait', () async {
    await place().keepHere();
    await loaded();
    await toggleFavoriteIn(c, _song(1));
    await place().useServer();
    expect(heart(_song(3, favourite: true)), isTrue);
    expect(heart(_song(1)), isFalse);
    expect(await place().hasKept(), isTrue);
    await place().keepHere();
    await loaded();
    expect(await songs(), ['s1']);
  });

  test('each server has its own', () async {
    await place().keepHere();
    await loaded();
    await toggleFavoriteIn(c, _song(1));
    c.read(_serverId.notifier).go('two');
    expect(c.read(favouritesOnDeviceProvider), isFalse);
    expect(heart(_song(1)), isFalse);
    await place().keepHere();
    await loaded();
    expect(await songs(), isEmpty);
  });

  test('the dates of before go to the server in use, once', () async {
    await prefs.setStringList('favorites_repo', ['s7|2026-01-02T00:00:00.000']);
    launch();
    expect(heart(_song(7)), isTrue);
    expect(prefs.getStringList('favorites_repo'), isNull);
    c.read(_serverId.notifier).go('two');
    expect(heart(_song(7)), isFalse);
    c.read(_serverId.notifier).go('one');
    expect(heart(_song(7)), isTrue);
  });

  group('compared with the server at launch', () {
    FavoritesRepository repo() => c.read(favoritesRepositoryProvider.notifier);

    setUp(() async {
      // s7 and s900 were made favourites here, long ago; the server has the
      // first alone.
      await prefs.setStringList('favorites_repo', [
        's7|2026-01-02T00:00:00.000',
        's900|2026-01-03T00:00:00.000',
      ]);
      launch();
      expect(heart(_song(900)), isTrue);
    });

    test('one taken away elsewhere goes, and stays away', () async {
      await repo().followServer(server);
      expect(heart(_song(900)), isFalse);
      expect(heart(_song(7)), isTrue);
      launch();
      expect(heart(_song(900)), isFalse);
      expect(heart(_song(7)), isTrue);
    });

    test('a list that could not be read whole changes nothing', () async {
      server.away = true;
      await expectLater(repo().followServer(server), throwsException);
      expect(heart(_song(900)), isTrue);
    });

    test('one added a moment ago stays', () async {
      await toggleFavoriteIn(c, _song(901));
      await repo().followServer(server);
      expect(heart(_song(901)), isTrue);
      expect(heart(_song(900)), isFalse);
    });

    test('those of this device are not compared', () async {
      await place().keepHere();
      await loaded();
      await toggleFavoriteIn(c, _song(902));
      await repo().followServer(server);
      expect(heart(_song(902)), isTrue);
    });
  });
}
