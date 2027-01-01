import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed_store.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/outside_player.dart';
import 'package:flumael/player/audio/services/queue_persistence.dart';
import 'package:flumael/player/car/car_covers.dart';
import 'package:flumael/player/car/car_id.dart';
import 'package:flumael/player/car/car_library.dart';
import 'package:flumael/player/car/car_search.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/providers/play_event_providers.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/shared/utils/engine_pictures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart' show FakeRoomGuest;
import '../helpers/fake_music_service.dart';
import '../helpers/memory_database.dart';
import '../helpers/memory_path_provider.dart';
import 'player_harness.dart'
    show FakeEngine, FakePlayer, QuietDownloads, paused;

MediaEntity _of(MediaItemType type, String id, [String? name]) => MediaEntity(
  id: id,
  name: name ?? '${type.name} $id',
  type: type,
  artist: type == MediaItemType.artist ? null : 'Somebody',
);

MediaEntity _song(String id) => _of(MediaItemType.song, id);
List<MediaEntity> _many(MediaItemType type, int n) => [
  for (var i = 0; i < n; i++) _of(type, '${type.name}$i', 'Name $i'),
];

class _Playback implements PlaybackService {
  @override
  final FakeEngine player = FakeEngine();
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(paused);
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  List<int>? startRanks;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Saved implements QueuePersistence {
  final back = Completer<void>();
  @override
  Future<void> get restored => back.future;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Plays at once what it is asked for.
class _Player extends FakePlayer {
  _Player(this.playback) : super(paused);
  final _Playback playback;
  final sources = <QueueSource?>[];

  @override
  void play() {
    calls.add('play');
    playback.player.answer();
  }

  @override
  Future<void> playAlbum(
    List<MediaEntity> tracks, {
    int? initialIndex,
    bool own = false,
    QueueSource? from,
    int? ask,
  }) async {
    calls.add('${tracks.map((t) => t.id).join(',')} from $initialIndex');
    sources.add(from);
    final queue = [
      for (final track in tracks)
        PlayableTrack(
          track: track,
          mediaId: 'http://server/${track.id}',
          playSessionId: track.id,
          playbackSource: 'Streaming',
          serverId: 's1',
        ),
    ];
    final at = initialIndex ?? 0;
    playback.queue.add(queue);
    playback.snapshot.add(paused.copyWith(queueIndex: at));
    playback.current.add(queue[at]);
    playback.player.answer();
  }
}

class _Downloads extends QuietDownloads {
  final songs = <MediaEntity>[];
  final lists = <AlbumSnapshot>[];

  @override
  Future<MediaEntity?> savedTrack(String itemId) async =>
      songs.where((s) => s.id == itemId).firstOrNull;
  @override
  List<MediaEntity> downloadedTracksSync() => songs;
  @override
  bool isTrackDownloadedSync(String itemId) => songs.any((s) => s.id == itemId);
  @override
  Future<AlbumSnapshot?> getAlbumSnapshot(String albumId) async =>
      lists.where((l) => l.album.id == albumId).firstOrNull;
  @override
  Future<List<AlbumSnapshot>> getAllAlbumSnapshots() async => lists;
}

class _Pins extends PinsController {
  _Pins(this.pins);
  final List<MediaEntity> pins;
  @override
  List<MediaEntity>? build() => pins;
}

class _Server extends FakeMusicService {
  final asked = <String>[];
  List<MediaEntity> albums = const [];
  List<MediaEntity> artists = const [];
  List<MediaEntity> playlists = const [];
  List<MediaEntity> played = const [];
  Map<String, List<MediaEntity>> tracks = const {};

  /// Thrown by every answer, or null.
  Object? fails;

  /// Never answers.
  bool hangs = false;
  RequestScope? scope;
  bool onDevice = false;
  bool radios = false;
  SearchResults results = SearchResults.empty;
  List<MediaEntity> genres = const [];

  @override
  ServiceCapabilities get capabilities => onDevice
      ? const ServiceCapabilities(indexed: true, downloads: false)
      : ServiceCapabilities(radio: radios);

  Future<List<MediaEntity>> _answer(String what, List<MediaEntity> all) {
    asked.add(what);
    scope = RequestScope.current;
    if (hangs) return Completer<List<MediaEntity>>().future;
    if (fails case final e?) return Future.error(e);
    return Future.value(all);
  }

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) {
    final all = isFavorite
        ? albums.skip(5).take(3).toList()
        : descending
        ? albums.reversed.toList()
        : albums;
    return _answer(
      'albums $limit ${isFavorite ? 'favourites' : sortBy?.name}',
      all.take(limit).toList(),
    );
  }

  @override
  Future<List<MediaEntity>> getArtists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
    bool enrich = true,
  }) {
    expect(enrich, isFalse, reason: 'a request for each artist');
    return _answer('artists $limit', artists.take(limit).toList());
  }

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) => _answer(
    isFavorite ? 'favourites' : 'played $limit',
    isFavorite ? tracks['@favourites'] ?? const [] : this.played,
  );

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) => _answer('playlists $limit', playlists.take(limit).toList());

  /// What was looked for, whole: like the servers, by a part of a name.
  @override
  Future<SearchResults> search(String query) async {
    await _answer('search $query', const []);
    List<MediaEntity> named(List<MediaEntity> all) => [
      for (final e in all)
        if (nameKey(e.name).contains(nameKey(query))) e,
    ];
    return SearchResults(
      songs: named(results.songs),
      albums: named(results.albums),
      artists: named(results.artists),
      playlists: named(results.playlists),
    );
  }

  @override
  Future<List<MediaEntity>> getRadio(MediaEntity seed, {int limit = 50}) =>
      _answer('radio ${seed.id}', tracks['radio'] ?? const []);
  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) => _answer('genres $searchTerm', genres);
  @override
  Future<List<MediaEntity>> getGenreTracks(
    String genreId, {
    int startIndex = 0,
    int limit = 100,
    SortField? sortBy,
    bool descending = false,
  }) => _answer('genre $genreId', tracks[genreId] ?? const []);

  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) =>
      _answer('playlist $playlistId', tracks[playlistId] ?? const []);
  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) =>
      _answer('album $albumId', tracks[albumId] ?? const []);
  @override
  Future<List<MediaEntity>> getArtistTracks(String artistId) =>
      _answer('artist $artistId', tracks[artistId] ?? const []);
  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) => _answer('albums of $artistId', albums.take(limit).toList());
}

const _guest = RoomGuestState(
  phase: RoomGuestPhase.joined,
  address: RoomAddress('10.0.0.9', 45654),
);

final _car = Provider<CarLibrary>((ref) => throw UnimplementedError());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Playback playback;
  late _Player player;
  late _Saved saved;
  late _Server server;
  late _Downloads downloads;
  late List<String> problems;
  late FakeRoomGuest guest;
  late Uint8List? Function(ArtworkRef) cover;

  setUp(() {
    final root = installMemoryPathProvider();
    addTearDown(() => removeMemoryPathProvider(root));
    playback = _Playback();
    player = _Player(playback);
    saved = _Saved()..back.complete();
    server = _Server();
    downloads = _Downloads();
    problems = [];
    guest = FakeRoomGuest();
    cover = (_) => null;
    CarLibrary.patience = const Duration(seconds: 6);
    CarLibrary.shortPatience = const Duration(seconds: 3);
  });

  Future<ProviderContainer> open({
    String? own = 's1',
    bool offline = false,
    Stream<bool>? network,
    String? language,
    List<MediaEntity> pins = const [],
  }) async {
    SharedPreferences.setMockInitialValues({'language': ?language});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        playbackServiceProvider.overrideWithValue(playback),
        queuePersistenceProvider.overrideWithValue(saved),
        ownServerIdProvider.overrideWithValue(own),
        ownMusicServiceProvider.overrideWithValue(server),
        collectionLibraryProvider.overrideWithValue(null),
        downloadServiceProvider.overrideWith(() => downloads),
        pinsProvider.overrideWith(() => _Pins(pins)),
        roomGuestProvider.overrideWith(() => guest),
        deviceOfflineProvider.overrideWith(
          (ref) => network ?? Stream.value(offline),
        ),
        artworkBytesProvider.overrideWith((ref, art) async => cover(art)),
        _car.overrideWith((ref) {
          final car = CarLibrary(ref, player, onProblem: problems.add);
          ref.onDispose(car.dispose);
          return car;
        }),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<void> feed(Map<String, List<String>> mixes) =>
      ForYouFeedStore(() => 's1').save(
        ForYouFeed(
          serverId: 's1',
          day: 1,
          listens: 0,
          mixes: [
            for (final MapEntry(key: id, value: songs) in mixes.entries)
              ForYouMixResult(
                id: id,
                kind: MixKind.dailyMix,
                title: 'Mix $id',
                artists: const ['One', 'Two', 'Three', 'Four'],
                tracks: [for (final s in songs) _song(s)],
                coverAlbumIds: ['cover $id'],
              ),
          ],
        ),
      );

  void download(MediaItemType type, String id, List<String> songs) {
    downloads.songs.addAll(songs.map(_song));
    downloads.lists.add(
      AlbumSnapshot(
        album: _of(type, id),
        tracks: [for (final s in songs) _song(s), _song('$id not here')],
      ),
    );
  }

  List<String> titles(CarAnswer a) => [for (final i in a.items) i.title];

  group('the tabs', () {
    test('without a server say what to do', () async {
      final car = (await open(own: null)).read(_car);
      final answer = await car.children('root');
      expect(answer.items, isEmpty);
      expect(answer.error, 'No music has been added yet.');
    });

    test('are four where there is something in each', () async {
      await feed({
        'a': ['1'],
      });
      download(MediaItemType.album, 'al', ['1']);
      final car = (await open()).read(_car);
      final answer = await car.children('root');
      expect(titles(answer), ['For You', 'Playlists', 'Library', 'Downloads']);
      expect(server.asked, isEmpty, reason: 'at once, whatever the server');
    });

    test('leave out what has nothing', () async {
      final car = (await open()).read(_car);
      expect(titles(await car.children('root')), ['Playlists', 'Library']);
    });

    test('without a network are what was downloaded', () async {
      await feed({
        'a': ['1'],
      });
      final container = await open(offline: true);
      final car = container.read(_car);
      final none = await car.children('root');
      expect(none.items, isEmpty);
      expect(none.error, startsWith('You are offline'));

      download(MediaItemType.album, 'al', ['7']);
      expect(titles(await car.children('root')), ['Library', 'Downloads']);
    });

    test('of a folder on this device need no network', () async {
      server.onDevice = true;
      final car = (await open(offline: true)).read(_car);
      expect(titles(await car.children('root')), ['Playlists', 'Library']);
    });
  });

  group('lists', () {
    test('For You has the mixes, then what was played last', () async {
      await feed({
        'a': ['1', '2'],
      });
      server.played = [_song('7'), _song('8')];
      final car = (await open()).read(_car);
      final answer = await car.children('forYou/s1');
      expect(titles(answer), ['Mix a', 'song 7', 'song 8']);
      expect(answer.items.first.style, CarStyle.grid);
      expect(answer.items.first.subtitle, 'One, Two, Three');
      expect(answer.items.last.section, 'Recently played');

      expect(await car.play('${answer.items.last.id}'), isTrue);
      expect(player.calls, ['7,8 from 1']);
      expect(server.asked, ['played 20'], reason: 'read once');
    });

    test('a slow server does not hold the mixes back', () async {
      CarLibrary.shortPatience = const Duration(milliseconds: 50);
      await feed({
        'a': ['1'],
      });
      server.hangs = true;
      final car = (await open()).read(_car);
      expect(titles(await car.children('forYou/s1')), ['Mix a']);
    });

    test('playlists begin with the favourite songs and the pinned', () async {
      server.playlists = _many(MediaItemType.playlist, 5);
      final pin = _of(MediaItemType.playlist, 'playlist3', 'Name 3');
      final car = (await open(
        pins: [_of(MediaItemType.album, 'al'), pin],
      )).read(_car);
      final answer = await car.children('playlists/s1');
      expect(titles(answer), [
        'Favourite songs',
        'Name 3',
        'Name 0',
        'Name 1',
        'Name 2',
        'Name 4',
      ]);
      expect(
        await car.children('playlists/s1', limit: 2),
        isA<CarAnswer>().having((a) => a.items, 'items', hasLength(2)),
      );
    });

    test('a small library is whole, by letter', () async {
      server.albums = [
        // As a server that leaves out the article puts them.
        _of(MediaItemType.album, '1', 'The Alders'),
        _of(MediaItemType.album, '2', 'Birch'),
        _of(MediaItemType.album, '3', '44 steps'),
        _of(MediaItemType.album, '4', 'Túnel'),
      ];
      final car = (await open()).read(_car);
      final answer = await car.children('albums/s1');
      expect(
        [for (final i in answer.items) (i.section, i.title)],
        [
          ('#', '44 steps'),
          ('B', 'Birch'),
          ('T', 'The Alders'),
          ('T', 'Túnel'),
        ],
      );
      expect({for (final i in answer.items) i.style}, {CarStyle.cover});
      expect(server.asked, hasLength(1));
    });

    test('a large one is never read whole', () async {
      server.albums = _many(MediaItemType.album, 50000);
      final car = (await open()).read(_car);
      final answer = await car.children('albums/s1', limit: 1000000);
      expect(answer.items, hasLength(CarLibrary.most));
      final ids = {for (final i in answer.items) i.id};
      expect(ids, hasLength(CarLibrary.most), reason: 'nothing twice');
      final sections = <String?>[];
      for (final i in answer.items) {
        if (sections.lastOrNull != i.section) sections.add(i.section);
      }
      expect(sections, ['Favourites', 'Recently played', 'Recently added']);
      expect(server.asked, hasLength(4));
      for (final asked in server.asked) {
        expect(int.parse(asked.split(' ')[1]), lessThanOrEqualTo(101));
      }
    });

    test('an artist opens on albums, and those on songs', () async {
      server
        ..artists = [_of(MediaItemType.artist, 'ar')]
        ..albums = [_of(MediaItemType.album, 'al')]
        ..tracks = {
          'al': [_song('1')],
        };
      final car = (await open()).read(_car);
      final artist = (await car.children('artists/s1')).items.single;
      final album = (await car.children('${artist.id}')).items.single;
      final song = (await car.children('${album.id}')).items.single;
      expect(song.id.song, '1');
      expect(
        [artist.style, album.style, song.style],
        [CarStyle.row, CarStyle.cover, CarStyle.row],
      );
      expect(song.id.asList, album.id);
    });

    test('a server that never answers ends in a sentence', () async {
      CarLibrary.patience = const Duration(milliseconds: 60);
      server.hangs = true;
      final car = (await open()).read(_car);
      final answer = await car.children('albums/s1');
      expect(answer.error, "The server can't be reached right now.");
      expect(server.scope!.isCancelled, isTrue);
    });

    test('a server away leaves what was downloaded', () async {
      server.fails = const SocketException('away');
      download(MediaItemType.playlist, 'pl', ['1']);
      final car = (await open()).read(_car);
      expect(titles(await car.children('playlists/s1')), ['playlist pl']);
      expect(titles(await car.children('playlist/s1/pl')), ['song 1']);
      expect((await car.children('artists/s1')).error, isNotNull);
    });

    test('an artist away has the albums that are downloaded', () async {
      server.artists = [_of(MediaItemType.artist, 'ar', 'Somebody')];
      final car = (await open()).read(_car);
      await car.children('artists/s1');
      server.fails = const SocketException('away');
      final none = await car.children('artist/s1/ar');
      expect(none.items, isEmpty);
      expect(none.error, "The server can't be reached right now.");

      void saved(String id, {String? artist, String? artistId}) {
        downloads.songs.add(_song(id));
        downloads.lists.add(
          AlbumSnapshot(
            album: MediaEntity(
              id: id,
              name: id,
              type: MediaItemType.album,
              artist: artist,
              artistId: artistId,
            ),
            tracks: [_song(id)],
          ),
        );
      }

      saved('by-id', artist: 'Spelt otherwise', artistId: 'ar');
      saved('by-name', artist: 'Somebody');
      saved('namesake', artist: 'Somebody', artistId: 'other');
      saved('another', artist: 'Another', artistId: 'other');
      final answer = await car.children('artist/s1/ar');
      expect(answer.error, isNull);
      expect(titles(answer), ['by-id', 'by-name']);
      final songs = await car.children('${answer.items.first.id}');
      expect(titles(songs), ['song by-id']);
    });

    test('an artist without a network has them too', () async {
      downloads.songs.add(_song('1'));
      downloads.lists.add(
        AlbumSnapshot(
          album: _of(MediaItemType.album, 'al').copyWith(artistId: 'ar'),
          tracks: [_song('1')],
        ),
      );
      final car = (await open(offline: true)).read(_car);
      expect(titles(await car.children('artist/s1/ar')), ['album al']);
      final none = await car.children('artist/s1/other');
      expect(none.error, startsWith('You are offline'));
      expect(server.asked, isEmpty);
    });

    test('an error of the server is not passed off as empty', () async {
      server.fails = StateError('odd');
      download(MediaItemType.playlist, 'pl', ['1']);
      final car = (await open()).read(_car);
      final answer = await car.children('playlists/s1');
      expect(answer.items, isEmpty);
      expect(answer.error, startsWith("The server didn't respond"));
    });

    test('one overtaken is given up, the tabs are not', () async {
      CarLibrary.patience = const Duration(milliseconds: 200);
      server.hangs = true;
      final car = (await open()).read(_car);
      final tab = car.children('playlists/s1');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final ofTab = server.scope!;
      final first = car.children('album/s1/a');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final ofFirst = server.scope!;
      final second = car.children('album/s1/b');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(ofFirst.isCancelled, isTrue);
      expect(ofTab.isCancelled, isFalse);
      await (tab, first, second).wait;
    });

    test('the same list asked twice at once is read once', () async {
      final car = (await open()).read(_car);
      await (car.children('albums/s1'), car.children('albums/s1')).wait;
      expect(server.asked, hasLength(1));
    });
  });

  group('playing', () {
    test('a mix, whole or from a song', () async {
      await feed({
        'a': ['1', '2'],
        'b': ['3', '4'],
      });
      final car = (await open()).read(_car);
      expect(await car.play('mix/s1/b'), isTrue);
      final songs = await car.children('mix/s1/b');
      expect(await car.play('${songs.items.last.id}'), isTrue);
      expect(player.calls, ['3,4 from 0', '3,4 from 1']);
      expect(player.sources.last!.isMix, isTrue);
      expect(server.asked, isEmpty);
    });

    group('what is not there', () {
      late CarLibrary car;
      setUp(() async {
        await feed({
          'a': ['1', '2'],
        });
        car = (await open()).read(_car);
      });

      test('is said at once', () async {
        // Over a song that plays.
        playback.player.wasPlaying = true;
        playback.player.answer = playback.player.fail;
        final took = Stopwatch()..start();
        expect(await car.play('mix/s1/a'), isFalse);
        expect(
          await car.search(CarSearch.of(const {})),
          isFalse,
          reason: 'the queue left',
        );
        expect(took.elapsed, lessThan(OutsidePlayer.opening));
        expect(problems, List.filled(2, "This can't be played right now."));
      });

      test('is said when repeating too', () async {
        playback.player.answer = () => playback.player
          ..fail(more: true)
          ..fail(more: true);
        expect(await car.play('mix/s1/a'), isFalse);
        expect(problems, hasLength(1));
      });

      test('is passed over for the next', () async {
        playback.player.answer = () {
          playback.player.fail(more: true);
          Timer(const Duration(milliseconds: 20), playback.player.begin);
        };
        expect(await car.play('mix/s1/a'), isTrue);
        expect(problems, isEmpty);
      });

      test('is not a song slow to come', () async {
        playback.player.answer = () {};
        expect(await car.play('mix/s1/a'), isTrue);
        expect(problems, isEmpty);
      });
    });

    test('a playlist from its third song', () async {
      server
        ..playlists = [_of(MediaItemType.playlist, 'pl', 'Evening')]
        ..tracks = {
          'pl': [for (var i = 1; i <= 150; i++) _song('$i')],
        };
      final car = (await open()).read(_car);
      await car.children('playlists/s1');
      final songs = await car.children('playlist/s1/pl');
      expect(songs.items, hasLength(100));
      expect(await car.play('${songs.items[2].id}'), isTrue);
      expect(player.calls.single, endsWith('150 from 2'), reason: 'all of it');
      expect(player.sources.single!.name, 'Evening');
      expect(server.asked.where((a) => a == 'playlist pl'), hasLength(1));
      expect(
        car.playingId(playback.current.value, player.sources.single!.on('s1')),
        '${songs.items[2].id}',
      );
    });

    group('a song that is twice in a playlist', () {
      late CarLibrary car;
      late CarAnswer shown;
      String? playing() =>
          car.playingId(playback.current.value, player.sources.last?.on('s1'));

      setUp(() async {
        server.tracks = {
          'pl': [_song('1'), _song('2'), _song('1'), _song('3')],
        };
        // Has a name for the player to say, as when it is opened from its tab.
        server.playlists = [_of(MediaItemType.playlist, 'pl')];
        car = (await open()).read(_car);
        await car.children('playlists/s1');
        shown = await car.children('playlist/s1/pl');
      });

      test('plays from the one pressed, and only that is marked', () async {
        expect({for (final i in shown.items) i.id}, hasLength(4));
        expect(await car.play('${shown.items[2].id}'), isTrue);
        expect(player.calls.last, '1,2,1,3 from 2');
        expect(playing(), '${shown.items[2].id}');
        expect(await car.play('${shown.items[0].id}'), isTrue);
        expect(player.calls.last, '1,2,1,3 from 0');
        expect(playing(), '${shown.items[0].id}');
      });

      test('is marked by its place from before a shuffle', () async {
        await car.play('${shown.items[2].id}');
        // Shown as 3, 1 (the first), 2, 1 (the second), with the last playing.
        final q = playback.queue.value;
        playback.queue.add([q[3], q[0], q[1], q[2]]);
        playback.startRanks = [3, 0, 1, 2];
        playback.snapshot.add(paused.copyWith(queueIndex: 3));
        expect(playing(), '${shown.items[2].id}');
        playback.snapshot.add(paused.copyWith(queueIndex: 1));
        expect(playing(), '${shown.items[0].id}');
      });

      test('in a list that changed is the nearest', () async {
        server.tracks = {
          'pl': [_song('1'), _song('4'), _song('2'), _song('1')],
        };
        await car.children('playlist/s1/pl');
        await car.play('${shown.items[2].id}');
        expect(player.calls.last, endsWith('from 3'));
        expect(await car.play('${shown.items[3].id}'), isFalse);
      });

      test('keeps its place where only some are downloaded', () async {
        download(MediaItemType.album, 'al', ['1']);
        server.fails = const SocketException('away');
        downloads.lists.add(
          AlbumSnapshot(
            album: _of(MediaItemType.playlist, 'pl'),
            tracks: [_song('1'), _song('2'), _song('1'), _song('3')],
          ),
        );
        final here = await car.children('playlist/s1/pl');
        expect(titles(here), ['song 1', 'song 1']);
        expect(await car.play('${here.items.last.id}'), isTrue);
        expect(player.calls.last, '1,1 from 1');
      });
    });

    test('a song stays the one pressed as the network goes', () async {
      server.tracks = {
        'pl': [_song('2'), _song('1'), _song('3'), _song('1')],
      };
      downloads.songs.add(_song('1'));
      final network = StreamController<bool>();
      addTearDown(network.close);
      final container = await open(network: network.stream);
      network.add(false);
      final car = container.read(_car);
      final shown = await car.children('playlist/s1/pl');
      expect(shown.items, hasLength(4));
      final watch = container.listen(deviceOfflineProvider, (_, _) {});
      network.add(true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(await car.play('${shown.items.last.id}'), isTrue);
      expect(player.calls.last, '1,1 from 1');
      expect(await car.play('${shown.items.first.id}'), isFalse);
      expect(problems.single, startsWith('You are offline'));
      watch.close();
    });

    test('the favourite songs', () async {
      server.tracks = {
        '@favourites': [_song('1'), _song('2')],
      };
      final car = (await open()).read(_car);
      final list = (await car.children('playlists/s1')).items.first;
      expect(titles(await car.children('${list.id}')), ['song 1', 'song 2']);
      expect(await car.play('${list.id.songOf('2', 1)}'), isTrue);
      expect(player.sources.single!.id, '@favourites');
    });

    test('a download without a network, and only what is here', () async {
      download(MediaItemType.album, 'al', ['1', '2']);
      server.fails = const SocketException('away');
      final car = (await open(offline: true)).read(_car);
      final lists = await car.children('downloads/s1');
      expect(titles(lists), ['Downloaded songs', 'album al']);
      final songs = await car.children('${lists.items.last.id}');
      expect(titles(songs), ['song 1', 'song 2']);
      expect(await car.play('${songs.items.last.id}'), isTrue);
      expect(await car.play('savedSongs/s1//1/0'), isTrue);
      expect(player.calls, ['1,2 from 1', '1,2 from 0']);
      expect(server.asked, isEmpty);
    });

    test('what was played last is remembered without a network', () async {
      download(MediaItemType.album, 'al', ['1', '2']);
      final container = await open(offline: true);
      final log = container.read(playEventStoreProvider);
      for (final (i, id) in ['1', 'elsewhere', '2'].indexed) {
        await log.record(
          PlayEvent(
            trackId: id,
            startedAt: DateTime(2026, 5, 1, 10, i),
            playedMs: 60000,
          ),
        );
      }
      final car = container.read(_car);
      expect(titles(await car.children('forYou/s1')), ['song 2', 'song 1']);
    });

    test('waits for the queue left', () async {
      saved = _Saved();
      await feed({
        'a': ['1'],
      });
      final car = (await open()).read(_car);
      final answer = car.play('mix/s1/a');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(player.calls, isEmpty);
      saved.back.complete();
      expect(await answer, isTrue);
      expect(player.calls, hasLength(1));
    });

    test('the last thing asked for wins', () async {
      server.tracks = {
        'a': [_song('1')],
        'b': [_song('2')],
      };
      final car = (await open()).read(_car);
      await (car.play('album/s1/a'), car.play('album/s1/b')).wait;
      expect(player.calls, ['2 from 0']);
      expect(problems, isEmpty);
    });

    test('a server away is said', () async {
      server.fails = const SocketException('away');
      final car = (await open()).read(_car);
      expect(await car.play('album/s1/a'), isFalse);
      expect(problems, ["The server can't be reached right now."]);
    });
  });

  group('a voice', () {
    Future<bool> say(CarLibrary car, Map<String, String?> of) =>
        car.search(CarSearch.of(of));
    MediaEntity by(MediaEntity e, String artist, {String? album}) =>
        e.copyWith(artist: artist, albumId: album);

    setUp(() {
      server
        ..results = SearchResults(
          songs: [
            by(_of(MediaItemType.song, 's1', 'Perché no (Live)'), 'One'),
            by(_of(MediaItemType.song, 's2', 'Perché no'), 'Two', album: 'al'),
            by(_of(MediaItemType.song, 's3', 'Perché no'), 'One'),
          ],
          albums: [by(_of(MediaItemType.album, 'al', 'Harbour'), 'Two')],
          artists: [_of(MediaItemType.artist, 'ar', 'The Alders')],
          playlists: [_of(MediaItemType.playlist, 'pl', 'Alders and more')],
        )
        ..tracks = {
          'al': [_song('a1'), _song('s2'), _song('a3')],
          'ar': [_song('b1'), _song('b2')],
          'pl': [_song('c1')],
          'g': [_song('g1')],
          'radio': [_song('r1'), _song('s3'), _song('r2')],
        };
    });

    test('names a song, and its album goes on after it', () async {
      final car = (await open()).read(_car);
      expect(
        await say(car, {'query': 'x', 'title': 'perche no', 'artist': 'two'}),
        isTrue,
      );
      expect(player.calls, ['a1,s2,a3 from 1']);
      expect(server.asked.first, 'search perche no');
    });

    test('names a song, and its radio goes on after it', () async {
      server.radios = true;
      final car = (await open()).read(_car);
      expect(await say(car, {'title': 'Perché no', 'artist': 'One'}), isTrue);
      expect(player.calls, ['s3,r1,r2 from 0']);
      expect(car.playingId(playback.current.value, null), isNull);
    });

    test('says all in one', () async {
      final car = (await open()).read(_car);
      // The artist, before a playlist whose name has it.
      expect(await say(car, {'query': 'the alders'}), isTrue);
      expect(await say(car, {'query': 'HARBOUR'}), isTrue);
      expect(await say(car, {'query': 'Harbour by Two'}), isTrue);
      expect(await say(car, {'query': 'Alders and more'}), isTrue);
      expect(player.calls, [
        'b1,b2 from 0',
        'a1,s2,a3 from 0',
        'a1,s2,a3 from 0',
        'c1 from 0',
      ]);
      expect(player.sources.last!.name, 'Alders and more');
    });

    test('names a list by its field', () async {
      final car = (await open()).read(_car);
      expect(await say(car, {'album': 'harbour', 'artist': 'two'}), isTrue);
      expect(await say(car, {'playlist': 'alders and more'}), isTrue);
      expect(await say(car, {'artist': 'alders'}), isTrue);
      expect(player.calls, ['a1,s2,a3 from 0', 'c1 from 0', 'b1,b2 from 0']);
      // Another's album of that name is not it.
      expect(await say(car, {'album': 'harbour', 'artist': 'six'}), isFalse);
    });

    test('names a mix of the day, or a genre', () async {
      await feed({
        'a': ['1', '2'],
      });
      server.genres = [_of(MediaItemType.genre, 'g', 'Folk Rock')];
      final car = (await open()).read(_car);
      expect(await say(car, {'query': 'mix a'}), isTrue);
      expect(await say(car, {'genre': 'folk'}), isTrue);
      expect(player.calls, ['1,2 from 0', 'g1 from 0']);
    });

    test('names nothing here: it is said, and what plays stays', () async {
      final car = (await open()).read(_car);
      expect(await say(car, {'query': 'something else'}), isFalse);
      expect(await say(car, {'query': '???'}), isFalse);
      expect(player.calls, isEmpty);
      expect(problems, List.filled(2, "That isn't in your music."));
    });

    test('names nothing at all: the queue left, else the first mix', () async {
      await feed({
        'a': ['1', '2'],
      });
      final car = (await open()).read(_car);
      expect(await say(car, {'query': ' ', 'title': null}), isTrue);
      expect(player.calls, ['1,2 from 0']);
      expect(await say(car, {}), isTrue);
      expect(player.calls, ['1,2 from 0', 'play']);
      expect(server.asked, isEmpty);
    });

    test('without a network finds the downloads', () async {
      downloads.songs.addAll([
        for (final (id, album, at) in [
          ('d3', 'B', 1),
          ('d2', 'A', 2),
          ('d1', 'A', 1),
        ])
          _song(id).copyWith(
            artist: 'The Alders',
            artistId: 'ar',
            album: album,
            indexNumber: at,
            genres: ['Folk'],
          ),
      ]);
      final car = (await open(offline: true)).read(_car);
      expect(await say(car, {'artist': 'The Alders'}), isTrue);
      expect(await say(car, {'query': 'song d2'}), isTrue);
      expect(await say(car, {'genre': 'folk'}), isTrue);
      expect(player.calls.first, 'd1,d2,d3 from 0');
      expect(player.calls[1], 'd3,d2,d1 from 1');
      expect(player.calls, hasLength(3));
      expect(await say(car, {'query': 'harbour'}), isFalse);
      expect(server.asked, isEmpty);
    });

    test('is answered in time by a server that does not', () async {
      CarLibrary.patience = const Duration(milliseconds: 60);
      server.hangs = true;
      download(MediaItemType.album, 'al', ['1']);
      final car = (await open()).read(_car);
      expect(await say(car, {'query': 'harbour'}), isFalse);
      expect(problems.single, "The server can't be reached right now.");
      expect(await say(car, {'query': 'album al'}), isTrue);
      expect(player.calls, ['1 from 0']);
    });

    test('does not take a guest out of a room', () async {
      guest = FakeRoomGuest(_guest);
      final car = (await open()).read(_car);
      expect(await say(car, {'query': 'harbour'}), isFalse);
      expect(await say(car, {}), isFalse);
      expect(problems, everyElement(startsWith('You are listening in a room')));
      expect(player.calls, isEmpty);
      expect(guest.calls, isEmpty);
    });
  });

  test('the first words are in the language that was picked', () async {
    // With no window, and nothing read before them.
    final car = (await open(own: null, language: 'it')).read(_car);
    expect(
      (await car.children('root')).error,
      'Non è ancora stata aggiunta nessuna musica.',
    );
  });

  test('an id that is stale or made up opens and plays nothing', () async {
    await feed({
      'a': ['1'],
    });
    server.albums = [_of(MediaItemType.album, 'al')];
    final car = (await open()).read(_car);
    for (final id in <Object?>[
      null,
      7,
      '',
      'nothing',
      'nothing/s1',
      'root/s1',
      'album/s1',
      'album/s1/',
      'albums/s1/al',
      'album/s1/..%2F..%2Fadmin',
      'album/s1/%zz',
      'album/s1/a/b/c',
      'mix/s1/a/1',
      'mix/s1/a/1/-1',
      'mix/s1/a/1/0x0',
      'mix/s1/a/1/0/0',
      'album/gone/al',
      'mix/s1/yesterday',
      'saved/s1/al',
      'x' * 5000,
    ]) {
      expect((await car.children(id)).items, isEmpty, reason: '$id');
      expect(await car.play(id), isFalse, reason: '$id');
    }
    expect(await car.play('mix/s1/a/9/0'), isFalse, reason: 'no such song');
    expect(player.calls, isEmpty);
    expect(server.asked, isEmpty);
  });

  test('an id is read back as it was written', () {
    for (final id in [
      CarId.root,
      const CarId(CarList.downloads, server: 's1'),
      const CarId(CarList.playlist, server: 's1', of: '@favourites'),
      const CarId(CarList.recent, server: 's1', song: '9', place: 12),
      const CarId(CarList.mix, server: 's1', of: 'genre_a/b c', song: '9'),
    ]) {
      expect(CarId.parse('$id'), id);
    }
  });

  test("a room's guest is told, and stays in it", () async {
    await feed({
      'a': ['1'],
    });
    guest = FakeRoomGuest(_guest);
    final container = await open();
    final car = container.read(_car);
    for (final id in ['root', 'forYou/s1', 'downloads/s1']) {
      final answer = await car.children(id);
      expect(answer.items, isEmpty);
      expect(answer.error, startsWith('You are listening in a room'));
    }
    expect(await car.play('mix/s1/a'), isFalse);
    expect(problems.single, startsWith('You are listening in a room'));
    expect(player.calls, isEmpty);
    expect(guest.calls, isEmpty);

    guest.value = null;
    expect(await car.play('mix/s1/a'), isTrue);
  });

  test('a removed server leaves nothing', () async {
    await feed({
      'a': ['1'],
    });
    cover = (_) => throw StateError('asked for');
    final car = (await open()).read(_car);
    final mix = (await car.children('forYou/s1')).items.first;
    final key = car.artKeyOf(mix);
    await car.children('${mix.id}');
    car.forget('s1');
    expect((await car.children('forYou/s1')).items, isEmpty);
    expect(await car.play('${mix.id}'), isFalse);
    expect(await car.cover(key, 100), isNull);
    expect(player.calls, isEmpty);

    // Another came into use, and then this one was added again.
    car.forget();
    expect((await car.children('forYou/s1')).items, isNotEmpty);
  });

  group('covers', () {
    // Out of sight, as the app is with only the car to look at.
    setUp(() => debugEngineDecodes = false);
    tearDown(() => debugEngineDecodes = null);

    final picture = Uint8List.fromList(
      img.encodePng(img.Image(width: 300, height: 200)),
    );

    test(
      'are square, of the size asked for, and only what was listed',
      () async {
        cover = (_) => picture;
        final container = await open();
        final covers = CarCovers(container);
        final key = covers.keyOf(
          const ArtworkRef(serverId: 's1', itemId: 'secret'),
        );
        expect(key, isNot(contains('secret')));
        expect(
          covers.keyOf(const ArtworkRef(serverId: 's1', itemId: 'secret')),
          key,
        );
        Future<(int, int)?> size(Object? key, Object? size) async {
          final bytes = await covers.read(key, size);
          final image = bytes == null ? null : img.decodeImage(bytes);
          return image == null ? null : (image.width, image.height);
        }

        expect(await size(key, 120), (120, 120));
        expect(await size(key, 100000), (200, 200), reason: 'never larger');
        expect(await size(key, -5), (32, 32));
        expect(await size('secret', 120), isNull);
        expect(await size(null, 120), isNull);
        expect(await size(key, null), isNull);
      },
    );

    test('are bounded, and one that fails is none', () async {
      cover = (_) => Uint8List.fromList([1, 2, 3]);
      final covers = CarCovers(await open());
      String key(int i) =>
          covers.keyOf(ArtworkRef(serverId: 's1', itemId: '$i'))!;
      final first = key(0);
      final keys = [for (var i = 1; i <= CarCovers.most; i++) key(i)];
      expect(await covers.read(first, 100), isNull);
      expect(key(0), isNot(first), reason: 'the oldest was let go');
      expect(
        await Future.wait([
          for (final k in keys.reversed.take(12)) covers.read(k, 100),
        ]),
        everyElement(isNull),
      );
    });
  });
}
