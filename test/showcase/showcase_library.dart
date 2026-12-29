import 'dart:typed_data';

import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/track_details.dart';
import 'package:flumael/infrastructure/servers/jellyfin/jellyfin_music_service.dart';

/// The library behind the showcase. Every artist, title, lyric, person and
/// server in it is invented, and so are the covers (`showcase_covers.dart`).
const showcaseServer = MusicServer(
  id: 'showcase',
  name: 'Home server',
  url: 'http://music.example:8096',
  type: 'jellyfin',
);

const artistNames = [
  'Zita Maulen',
  'Kettle Pylon',
  'Ottilie Bausov',
  'Agnes Skauler',
  'Mirko Grieser',
  'Depot Corridor',
  'Ugo Trolek',
  'Striped Gaskets',
  'Semaforo Vannis',
  'Duncan Lakis',
];

/// Album, artist of [artistNames], genre.
const albumNames = [
  ('Damp Gravel', 0, 'Folk'),
  ('Forty Pigeons', 1, 'Electronic'),
  ('Loud Washer', 2, 'Indie'),
  ('Three Turnips', 3, 'Ambient'),
  ('Spare Kettle', 4, 'Rock'),
  ('Six Postcodes', 5, 'Jazz'),
  ('Wobbly Zip', 6, 'Soul'),
  ('Rented Hedge', 7, 'Pop'),
  ('Moka a righe', 8, 'Latin'),
  ('Borrowed Whistle', 9, 'Folk'),
  ('Pylon Wardrobe', 1, 'Electronic'),
  ('Biscuit in the Lift', 5, 'Jazz'),
  ('Mustard Caravan', 3, 'Ambient'),
  ('Nine Wardrobes', 2, 'Indie'),
  ('Raincoat and Whistle', 0, 'Folk'),
  ('Radiator and Plinth', 7, 'Pop'),
  ('Tartan Depot', 4, 'Rock'),
  ('Mandarino di scorta', 8, 'Latin'),
  ('Hedge in the Car Park', 9, 'Electronic'),
  ('Eleven Teaspoons', 6, 'Soul'),
];

const _titles = [
  'Postcode in the Lift',
  'Upstairs Wardrobe',
  'Teaspoon and Parsnip',
  'Fourteen Biscuits',
  'Kettle in the Stairwell',
  'Chequered Tarpaulin',
  'Ladder and Flask',
  'Unpaid Trolley',
  'Pigeon in the Launderette',
  'Folding Doorbell',
  'Crooked Drizzle',
  'Four Cardigans',
  'Thermos in the Bus Depot',
  'Loud Lettuce',
  'Hinge and Mustard',
  'Muddy Corridor',
  'Half-Price Puncture',
  'Zip and Armchair',
  'Six Washers',
  'Reversible Pocket',
  'Cupboard and Pylon',
  'Drizzle in the Front Row',
  'Borrowed Stapler',
  'Queue Caravan',
  'Raincoat in the Lay-by',
  'Three Radiators',
  'Striped Queue',
  'Laundry Caravan',
  'Damp Spanner',
];

const _genres = [
  'Folk',
  'Electronic',
  'Indie',
  'Ambient',
  'Rock',
  'Jazz',
  'Soul',
  'Pop',
  'Latin',
];

const _playlists = [
  'Washing up',
  'Train to work',
  'From my sister',
  'Loud ones',
  'Slow ones',
];

final artists = [
  for (final (i, name) in artistNames.indexed)
    MediaEntity(
      id: 'artist$i',
      name: name,
      type: MediaItemType.artist,
      childCount: 2,
      isFavorite: i < 6,
    ),
];

final albums = [
  for (final (i, (name, artist, genre)) in albumNames.indexed)
    MediaEntity(
      id: 'album$i',
      name: name,
      type: MediaItemType.album,
      artist: artistNames[artist],
      artistId: 'artist$artist',
      artistNames: [artistNames[artist]],
      productionYear: 2026 - (i * 3) % 14,
      childCount: 10,
      isFavorite: i.isEven && i < 14,
      genres: [genre],
    ),
];

List<MediaEntity> tracksOf(MediaEntity album) {
  final n = albums.indexOf(album);
  return [
    for (var t = 0; t < 10; t++)
      MediaEntity(
        id: '${album.id}_$t',
        name: _titles[(n * 7 + t * (n == 0 ? 1 : 3)) % _titles.length],
        type: MediaItemType.song,
        artist: album.artist,
        artistId: album.artistId,
        artistNames: album.artistNames,
        album: album.name,
        albumId: album.id,
        indexNumber: t + 1,
        parentIndexNumber: 1,
        productionYear: album.productionYear,
        durationTicks: (174 + (n * 41 + t * 53) % 140) * 10000000,
        isFavorite: (n + t) % 5 == 1,
        playCount: 64 - t * 5 - n % 7,
        codec: 'flac',
        container: 'flac',
        bitDepth: 24,
        sampleRate: 96000,
      ),
  ];
}

final songs = [for (final a in albums) ...tracksOf(a)];

/// One song from each album in turn: a list with a cover per row.
final mixedSongs = [
  for (var t = 0; t < 10; t++)
    for (final a in albums) tracksOf(a)[t],
];

final playlists = [
  for (final (i, name) in _playlists.indexed)
    MediaEntity(
      id: 'playlist$i',
      name: name,
      type: MediaItemType.playlist,
      childCount: 18 + i * 9,
      isFavorite: i < 2,
    ),
];

/// What stands in the sidebar, in the order of whoever pinned it.
final pinned = [
  favouriteSongsPlaylist(''),
  albums[1],
  playlists[0],
  albums[4],
  playlists[1],
  albums[7],
  playlists[3],
];

final genres = [
  for (final (i, name) in _genres.indexed)
    MediaEntity(
      id: 'genre$i',
      name: name,
      type: MediaItemType.genre,
      childCount: 9 - i,
    ),
];

/// Words for the song the scenes sing along to, [_lineMs] each.
const _words = [
  'I kept the ticket from the tram',
  'The one you folded into four',
  'You had a parcel and some jam',
  "And half a key for someone's door",
  '',
  'Ring the second bell, not the first',
  "The first one hasn't worked since spring",
  'I brought the bread, I brought the worst',
  'Umbrella anyone could bring',
  '',
  'The neighbour starts his drill at nine',
  'We shout our breakfast through the wall',
  'You say the crooked shelf is fine',
  'It hardly ever drops at all',
  '',
  'Ring the second bell, not the first',
  "The first one hasn't worked since spring",
];
const _lineMs = 2300;
const lyricsStart = Duration(seconds: 40);

String showcaseLyrics([Duration from = lyricsStart]) {
  final lines = <String>[];
  var at = from.inMilliseconds;
  for (final line in _words) {
    lines.add('[${_stamp(at)}]$line');
    // Between verses, a breath.
    at += line.isEmpty ? 300 : _lineMs;
  }
  return lines.join('\n');
}

String _stamp(int ms) =>
    '${(ms ~/ 60000).toString().padLeft(2, '0')}:'
    '${(ms % 60000 ~/ 1000).toString().padLeft(2, '0')}.'
    '${(ms % 1000 ~/ 10).toString().padLeft(2, '0')}';

ForYouFeed showcaseFeed() {
  const mixes = [
    (MixKind.dailyMix, 'Daily Mix 1'),
    (MixKind.heavyRotation, 'Heavy Rotation'),
    (MixKind.freshFinds, 'Fresh Finds'),
    (MixKind.rediscover, 'Rediscover'),
    (MixKind.deepCuts, 'Deep Cuts'),
    (MixKind.genre, 'Jazz'),
  ];
  return ForYouFeed(
    serverId: showcaseServer.id,
    day: 0,
    listens: 0,
    mixes: [
      for (final (i, (kind, title)) in mixes.indexed)
        ForYouMixResult(
          id: 'mix$i',
          kind: kind,
          title: title,
          artists: [for (var j = 0; j < 3; j++) artistNames[(i * 3 + j) % 10]],
          tracks: mixedSongs.skip(i * 11).take(24).toList(),
          coverAlbumIds: [
            // The first is written over: one with nothing nearly black in it.
            for (var j = 0; j < 4; j++)
              'album${(i * 7 + j * 3 + (i == 0 ? 0 : 2)) % 20}',
          ],
        ),
    ],
  );
}

MediaEntity? _byId(String id) => [
  ...albums,
  ...artists,
  ...songs,
  ...playlists,
  ...genres,
].where((e) => e.id == id).firstOrNull;

List<MediaEntity> _page(Iterable<MediaEntity> all, int start, int limit) =>
    all.skip(start).take(limit).toList();

bool _matches(MediaEntity e, String? term) =>
    term == null ||
    [
      e.name,
      e.artist ?? '',
      e.album ?? '',
    ].any((s) => s.toLowerCase().contains(term.toLowerCase()));

/// Answers from the lists above, at once.
class ShowcaseLibrary implements MusicService {
  ShowcaseLibrary(this.covers);

  /// By album id; everything else borrows an album's.
  final Map<String, Uint8List> covers;

  @override
  String get name => showcaseServer.name;
  @override
  bool get isAuthenticated => true;
  @override
  ServiceCapabilities get capabilities =>
      JellyfinMusicService.jellyfinCapabilities;
  @override
  Future<LibraryCounts> getCounts() async => LibraryCounts(
    albums: albums.length,
    artists: artists.length,
    songs: songs.length,
  );
  @override
  void setLibraryId(String? libraryId) {}
  @override
  Future<int> getAlbumsCount() async => albums.length;
  @override
  Future<int> getArtistsCount() async => artists.length;
  @override
  Future<int> getSongsCount() async => songs.length;
  @override
  Future<int> getPlaylistsCount() async => playlists.length;
  @override
  Future<int> getGenresCount() async => genres.length;

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async => _page(
    albums.where(
      (a) => (!isFavorite || a.isFavorite!) && _matches(a, searchTerm),
    ),
    startIndex,
    limit,
  );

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
  }) async => _page(
    artists.where(
      (a) => (!isFavorite || a.isFavorite!) && _matches(a, searchTerm),
    ),
    startIndex,
    limit,
  );

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async => _page(
    // The albums played last are read from their songs: not in the order
    // of the ones added last, which are the row below.
    (sortBy == SortField.lastPlayed ? mixedSongs.skip(5) : mixedSongs).where(
      (a) => (!isFavorite || a.isFavorite!) && _matches(a, searchTerm),
    ),
    startIndex,
    limit,
  );

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) async => _page(
    playlists.where(
      (p) => (!favoritesOnly || p.isFavorite!) && _matches(p, searchTerm),
    ),
    startIndex,
    limit,
  );

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) async =>
      _page(genres.where((g) => _matches(g, searchTerm)), startIndex, limit);

  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async => _page(
    albums
        .where((a) => a.genres.contains(_byId(genreId)?.name))
        .map((a) => a.copyWith(imageTag: a.id)),
    startIndex,
    limit,
  );

  @override
  Future<TrackDetails> fetchTrackDetails(String trackId) async =>
      const TrackDetails(
        container: 'flac',
        codec: 'flac',
        bitrate: 2800000,
        sampleRate: 96000,
        bitDepth: 24,
        channels: 2,
        fileSize: 74000000,
      );

  @override
  Future<MediaEntity?> getItem(String itemId) async => _byId(itemId);

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async {
    final album = _byId(albumId);
    return album == null ? const [] : tracksOf(album);
  }

  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async =>
      _page(albums.where((a) => a.artistId == artistId), startIndex, limit);

  @override
  Future<List<MediaEntity>> getArtistTracks(String artistId) async =>
      songs.where((s) => s.artistId == artistId).toList();

  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) async =>
      mixedSongs.skip(playlistId.codeUnits.last * 7 % 60).take(18).toList();

  @override
  Future<SearchResults> search(String query) async => SearchResults(
    songs: mixedSongs.where((e) => _matches(e, query)).take(8).toList(),
    albums: albums.where((e) => _matches(e, query)).take(6).toList(),
    artists: artists.where((e) => _matches(e, query)).take(5).toList(),
    playlists: playlists.where((e) => _matches(e, query)).take(3).toList(),
  );

  @override
  Future<Uint8List?> fetchArtworkBytes(
    String itemId, {
    String? albumId,
    String? version,
  }) async => covers[albumId ?? itemId];

  @override
  Future<String?> getLyrics(String itemId) async => null;

  @override
  Future<List<MusicLibrary>> fetchLibraries() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} in the showcase');
}
