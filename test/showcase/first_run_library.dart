import 'dart:async';
import 'dart:typed_data';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/plex_link.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/taste_answers_provider.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter_riverpod/misc.dart' show Override;

import '../friends/friend_fakes.dart';
import '../welcome/welcome_fakes.dart' show SetupPlexServer;
import 'showcase_covers.dart';
import 'showcase_library.dart'
    show ShowcaseLibrary, albumNames, artistNames, tracksOf;

const _artists = [
  ...artistNames,
  'Ladder Elbow',
  'Zerbino Peilkano',
  'Renzo Griemek',
  'Gearbox Toast',
  'Loredana Stossi',
  'Loredana Kiesa',
  'Tartan Pavements',
  'Pavement Zip',
  'Bollard Hinge',
  'Ugo Molker',
  'Agnes Zaussa',
  'Pia Veisu',
  'Ottilie Funis',
  'Hilde Mendelli',
  'Fatou Nunen',
  'Duncan Seissez',
  'Thermos Caravan',
  'Caravan Depot',
  'Tovaglia Greinnez',
  'Ugo Braundi',
  'Tabacchi Tielki',
  'Zita Fonno',
  'Left-Hand Gaskets',
  'Zita Prurten',
  'Maud Veirer',
  'Stig Beitov',
  'Wobbly Spanners',
  'Stig Grielek',
  'Gravel Toast',
  'Zerbino Nussoy',
  // One or two records each.
  'Unpaid Parsnips',
  'Hilde Prossum',
  'Kees Zenda',
  'Semaforo Nienek',
  'Fatou Mirgen',
  'Rosalba Stallij',
  'Zita Naundij',
  'Rosalba Trarek',
  'Spanner Wardrobe',
  'Anguria Nendi',
  'Ottilie Neilo',
  'Renzo Zielken',
  'Piet Geitij',
  'Kees Prasen',
  'Pia Zatov',
  'Pia Laundov',
  'Benno Stumu',
  'Mirko Skulli',
  'Mirko Faussij',
  'Ugo Susselli',
  'Wanda Fieller',
  'Fatou Kaukez',
  'Kees Sallov',
  'Capolinea Passov',
  'Zerbino Bumoy',
  'Maud Lautelli',
  'Ugo Votum',
  'Mirko Barano',
  'Radiator Scaffold',
  'Zip Gravel',
  'Tartan Gaskets',
  'Rosalba Stinis',
  'Wanda Prelken',
  'Ugo Treilkez',
  'Bretella Neitum',
  'Agnes Zielek',
  'Mustard Lettuce',
  'Mirko Braner',
  'Stig Vaumov',
  'Biscuit Laundry',
  'Elbow Kerb',
  'Cardigan Hinge',
  'Clipboard Corridor',
  'Ottilie Molker',
  'Pigeon Allotment',
  'Stapler Lettuce',
  'Maud Sussum',
  'Mustard Sardine',
  'Second-Best Pockets',
  'Bottone Deinis',
  'Marek Lassek',
  'Agnes Pruso',
  'Ugo Naser',
  'Armchair Raincoat',
  'Benno Zaumum',
  'Marrow Queue',
];

/// Album, artist, genre.
const _albums = [
  ...albumNames,
  ('Left-Hand Flask', 0, 'Folk'),
  ('Lettuce Cardigan', 17, 'Rock'),
  ('Teaspoon in the Basement', 24, 'Latin'),
  ('Caravan and Pocket', 31, 'Ambient'),
  ('Four Kettles', 38, 'Pop'),
  ('Turnip and Lettuce', 0, 'Indie'),
  ('Left-Hand Elbow', 22, 'Soul'),
  ('Mandarino fuori servizio', 1, 'Electronic'),
  ('Gravel Ladder', 29, 'Electronic'),
  ('Folding Ladder', 36, 'Jazz'),
  ('Pigeon in the Cupboard', 13, 'Electronic'),
  ('Kettle Radiator', 2, 'Jazz'),
  ('Cassetto del terzo piano', 27, 'Folk'),
  ('Flask Turnip', 34, 'Rock'),
  ('Roundabout and Bucket', 11, 'Latin'),
  ('Pocket and Raincoat', 18, 'Ambient'),
  ('Fourteen Pavements', 3, 'Pop'),
  ('Zip in the Bus Depot', 32, 'Indie'),
  ('Gravel in the Basement', 39, 'Soul'),
  ('Lettuce Trolley', 16, 'Indie'),
  ('Elbow Wardrobe', 23, 'Soul'),
  ('Three Bollards', 4, 'Electronic'),
  ('Ladder in the Car Park', 1, 'Electronic'),
  ('Corridor and Marrow', 37, 'Jazz'),
  ('Wobbly Pylon', 14, 'Folk'),
  ('Cupboard Pigeon', 21, 'Rock'),
  ('Loud Thermos', 28, 'Latin'),
  ('Lavagna in affitto', 5, 'Ambient'),
  ('Lino in the Launderette', 12, 'Pop'),
  ('Allotment Gasket', 19, 'Ambient'),
  ('Trolley Sardine', 26, 'Pop'),
  ('Muddy Cardigan', 33, 'Indie'),
  ('Six Pavements', 6, 'Soul'),
  ('Kerb and Roundabout', 17, 'Electronic'),
  ('Chequered Sardine', 24, 'Jazz'),
  ('Clipboard and Postcode', 31, 'Folk'),
  ('Marrow Doorbell', 38, 'Rock'),
  ('Whistle and Gasket', 1, 'Electronic'),
  ('Cortile fuori servizio', 7, 'Latin'),
  ('Radiator Puncture', 22, 'Rock'),
  ('Postcode and Clipboard', 29, 'Latin'),
  ('Toast and Whistle', 36, 'Ambient'),
  ('Reversible Receipt', 13, 'Pop'),
  ('Crooked Laundry', 8, 'Indie'),
  ('Reversible Lino', 27, 'Soul'),
  ('Raincoat and Sardine', 34, 'Electronic'),
  ('Lift in the Stairwell', 11, 'Jazz'),
  ('Scaffold and Wardrobe', 18, 'Folk'),
  ('Pavement and Zip', 9, 'Jazz'),
  ('Chequered Lettuce', 32, 'Folk'),
  ('Raincoat Bucket', 39, 'Rock'),
  ('Ladder and Lift', 16, 'Latin'),
  ('Muddy Caravan', 1, 'Electronic'),
  ('Muddy Trolley', 23, 'Ambient'),
  ('Teaspoon Hinge', 0, 'Pop'),
  ('Raincoat Receipt', 37, 'Indie'),
  ('Ascensore di scorta', 14, 'Soul'),
  ('Elbow Bucket', 21, 'Electronic'),
  ('Striped Radiator', 28, 'Soul'),
  ('Rented Pavement', 0, 'Electronic'),
  ('Plastic Allotment', 12, 'Jazz'),
  ('Pocket in the Cupboard', 19, 'Folk'),
  ('Tollbooth and Trolley', 26, 'Rock'),
  ('Ladder in the Cupboard', 33, 'Latin'),
  ('Four Staplers', 2, 'Ambient'),
  ('Corridor Elbow', 17, 'Pop'),
  ('Bollard Plinth', 24, 'Indie'),
  ('Hedge Stapler', 1, 'Electronic'),
  ('Zerbino a righe', 31, 'Pop'),
  ('Cardigan and Tarpaulin', 38, 'Indie'),
  ('Striped Allotment', 3, 'Soul'),
  ('Upstairs Receipt', 22, 'Electronic'),
  ('Bollard Pylon', 29, 'Jazz'),
  ('Ladder and Pavement', 36, 'Folk'),
  ('Pigeon Gasket', 13, 'Rock'),
  ('Wobbly Toast', 4, 'Latin'),
  ('Kettle in the Cupboard', 27, 'Ambient'),
  ('Thermos Tarpaulin', 34, 'Latin'),
  ('Caravan Lift', 11, 'Ambient'),
  ('Semaforo di zia', 18, 'Pop'),
  ('Cortile di seconda mano', 5, 'Indie'),
  ('Stapler in the Lift', 32, 'Soul'),
  ('Dogana fuori servizio', 1, 'Electronic'),
  ('Kerb in the Stairwell', 39, 'Electronic'),
  ('Napkin Tarpaulin', 16, 'Jazz'),
  ('Four Pavements', 23, 'Folk'),
  ('Trolley and Elbow', 6, 'Rock'),
  ('Spare Tarpaulin', 37, 'Folk'),
  ('Fourteen Stopwatches', 14, 'Rock'),
  ('Tabacchi del terzo piano', 21, 'Latin'),
  ('Mandarino da riparare', 28, 'Ambient'),
  ('Chequered Doorbell', 7, 'Pop'),
  ('Ringhio a righe', 12, 'Indie'),
  ('Forty Allotments', 19, 'Soul'),
  ('Pavement and Stapler', 26, 'Electronic'),
  ('Four Postcodes', 33, 'Jazz'),
  ('Postcode Biscuit', 8, 'Electronic'),
  ('Thermos Gasket', 1, 'Electronic'),
  ('Washer and Armchair', 17, 'Jazz'),
  ('Washer Puncture', 24, 'Folk'),
  ('Teaspoon and Doorbell', 31, 'Rock'),
  ('Forchetta di scorta', 38, 'Latin'),
  ('Flask Allotment', 9, 'Ambient'),
  ('Postcode and Teaspoon', 22, 'Pop'),
  ('Borrowed Mustard', 29, 'Indie'),
];

const _genres = [
  'Folk', 'Electronic', 'Indie', 'Ambient', 'Rock', 'Jazz', 'Soul', 'Pop', //
  'Latin', 'Classical', 'Hip-Hop', 'Blues', 'R&B', 'Reggae', 'Country',
  'Metal', 'Punk', 'House', 'Funk', 'Soundtrack', 'Cantautori', 'World',
  'Disco', 'Lo-fi',
];

/// The library of who opens the app for the first time: larger than the
/// showcase's, and never played.
class FirstRunLibrary extends ShowcaseLibrary {
  FirstRunLibrary(super.covers);

  static final int _known = _artists.indexOf('Unpaid Parsnips');

  static final albums = [
    for (final (i, (name, artist, genre)) in [
      ..._albums,
      for (var i = 0; i < 2 * (_artists.length - _known); i++)
        (
          '${_albums[i * 3 % _albums.length].$1.split(' ').first} '
              '${_albums[(i * 7 + 5) % _albums.length].$1.split(' ').last}',
          _known + i % (_artists.length - _known),
          _genres[i * 5 % _genres.length],
        ),
    ].indexed)
      MediaEntity(
        id: 'album$i',
        name: name,
        type: MediaItemType.album,
        artist: _artists[artist],
        artistId: 'artist$artist',
        artistNames: [_artists[artist]],
        productionYear: 2026 - (i * 3) % 14,
        childCount: 10,
        genres: [genre],
      ),
  ];

  static final artists = [
    for (final (i, name) in _artists.indexed)
      MediaEntity(id: 'artist$i', name: name, type: MediaItemType.artist),
  ];

  /// How many of the albums were read so far, for a folder.
  int read = albums.length;

  /// Read once: inside `runAsync`.
  static Future<void> pictures(Map<String, Uint8List> covers) async {
    for (final (i, a) in albums.indexed) {
      covers[a.id] = await coverOf(i);
    }
    for (final (i, a) in artists.indexed) {
      covers[a.id] = await portraitOf(i);
    }
  }

  List<MediaEntity> _of(Iterable<MediaEntity> all, int start, int limit) =>
      all.skip(start).take(limit).toList();

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async => isFavorite || played == PlayedFilter.played
      ? const []
      : _of(albums.take(read), startIndex, limit);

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
  }) async => isFavorite || played == PlayedFilter.played
      ? const []
      : _of(artists, startIndex, limit);

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async => const [];

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) async => [
    for (final (i, name) in _genres.indexed)
      MediaEntity(id: 'genre$i', name: name, type: MediaItemType.genre),
  ];

  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
    PlayedFilter played = PlayedFilter.any,
  }) async => _of(
    albums.where(
      (a) => a.genres.first == _genres[int.parse(genreId.substring(5))],
    ),
    startIndex,
    limit,
  );

  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async =>
      _of(albums.where((a) => a.artistId == artistId), startIndex, limit);

  @override
  Future<MediaEntity?> getItem(String itemId) async =>
      [...albums, ...artists].where((e) => e.id == itemId).firstOrNull;

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async => [
    for (final a in albums)
      if (a.id == albumId) ...tracksOf(a),
  ];

  @override
  Future<SearchResults> search(String query) async => SearchResults(
    artists: [
      for (final a in artists)
        if (a.name.toLowerCase().contains(query.toLowerCase())) a,
    ].take(12).toList(),
  );
}

/// The very first launch over [FirstRunLibrary]. The real sign-in and the real
/// questions; only the servers are made up.
class FirstRun {
  FirstRun({this.servers = 1, this.answers = true});

  /// How many the Plex account has.
  final int servers;

  /// Whether the server at an address answers.
  final bool answers;

  List<Override> overrides(Map<String, Uint8List> covers) => [
    musicServiceControllerProvider.overrideWith(
      () => _NoServers(FirstRunLibrary(covers), servers),
    ),
    serverPingProvider.overrideWith((ref, server) async {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      return answers;
    }),
    tasteAnswersControllerProvider.overrideWith(_Answers.new),
    forYouFeedProvider.overrideWith(
      (ref) async =>
          _feed(await ref.watch(tasteAnswersControllerProvider.future)),
    ),
    friendsControllerProvider.overrideWith(
      () => FakeFriends(const FriendsState(loaded: true)),
    ),
  ];

  /// The first day's mixes: one of the artists picked, one for each genre.
  static ForYouFeed _feed(TasteAnswers taste) {
    final picked = {for (final a in taste.artists) a.id};
    final mixes = <ForYouMixResult>[];
    final used = <String>{};
    void mix(MixKind kind, String title, Iterable<MediaEntity> from) {
      final some = from.where((a) => used.add(a.id)).take(8).toList();
      if (some.length < 3) return;
      mixes.add(
        ForYouMixResult(
          id: 'mix${mixes.length}',
          kind: kind,
          title: title,
          artists: {for (final a in some) a.artist!}.take(4).toList(),
          tracks: [for (final a in some) ...tracksOf(a).take(3)],
          coverAlbumIds: [for (final a in some.take(3)) a.id],
        ),
      );
    }

    mix(
      MixKind.dailyMix,
      'Daily Mix 1',
      FirstRunLibrary.albums.where((a) => picked.contains(a.artistId)),
    );
    for (final name in taste.genres.values) {
      mix(
        MixKind.genre,
        name,
        FirstRunLibrary.albums.where((a) => a.genres.first == name),
      );
    }
    return ForYouFeed(serverId: 'first', day: 0, listens: 0, mixes: mixes);
  }
}

class _Answers extends TasteAnswersController {
  @override
  Future<TasteAnswers> build() async => TasteAnswers.none;

  @override
  Future<void> keep(String serverId, TasteAnswers answers) async =>
      state = AsyncData(answers);
}

class _NoServers extends MusicServiceController {
  _NoServers(this._library, this._count);

  final FirstRunLibrary _library;
  final int _count;

  @override
  Future<MusicServiceControllerState> build() async =>
      const MusicServiceControllerState();
  @override
  MusicService? get service => isAuthenticated ? _library : null;
  @override
  bool get isAuthenticated => state.value?.currentServer != null;
  @override
  Future<PlexLink> linkPlex() async => _Link(_count);

  @override
  Future<void> addSignedIn({
    required String name,
    required String url,
    required String type,
    required String token,
  }) async {
    final server = MusicServer(id: 'first', name: name, url: url, type: type);
    state = AsyncData(
      MusicServiceControllerState(servers: [server], currentServer: server),
    );
  }

  @override
  Future<void> login({
    required String name,
    required String url,
    required String username,
    required String password,
    String type = 'jellyfin',
    dynamic indexingOptions,
    dynamic attempt,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (type == 'local' || type == 'samba') _library.read = 0;
    await addSignedIn(name: name, url: url, type: type, token: '');
  }
}

/// A person who types the code two and a half seconds after seeing it.
class _Link implements PlexLink {
  _Link(this._count);

  final int _count;

  Future<void> _wait(int ms) => Future.delayed(Duration(milliseconds: ms));

  @override
  Future<String> code() async {
    await _wait(240);
    return 'K7RM';
  }

  @override
  Future<List<PlexLinkServer>> servers() async {
    await _wait(3600);
    return [
      SetupPlexServer(
        'Studio',
        localAddresses: const ['http://192.168.1.5:32400'],
      ),
      if (_count > 1) SetupPlexServer('Casa al mare', owned: false),
    ];
  }

  @override
  Future<({String url, String token})> reach(
    PlexLinkServer server, {
    bool elsewhere = false,
  }) async {
    await _wait(500);
    return (url: 'http://studio.lan', token: '');
  }

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
