import 'dart:io';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/null_music_service.dart';

MediaEntity artist(String id, [String? name]) =>
    MediaEntity(id: id, name: name ?? id, type: MediaItemType.artist);

MediaEntity album(
  String id, {
  String? name,
  String by = 'a',
  int? year,
  List<String> genres = const [],
}) => MediaEntity(
  id: id,
  name: name ?? id,
  type: MediaItemType.album,
  artist: 'Artist $by',
  artistId: by,
  productionYear: year,
  genres: genres,
);

MediaEntity song(
  String id, {
  String? name,
  String on = 'x',
  String by = 'a',
  int? plays,
  List<String> genres = const [],
}) => MediaEntity(
  id: id,
  name: name ?? id,
  type: MediaItemType.song,
  artist: 'Artist $by',
  artistId: by,
  album: 'Album $on',
  albumId: on,
  playCount: plays,
  genres: genres,
);

/// A server with [albums] and [songs]; it counts what it is asked.
class FakeServer extends NullMusicService {
  FakeServer({
    this.albums = const [],
    this.songs = const [],
    this.artists = const [],
    this.genres = const [],
  });

  List<MediaEntity> albums;
  List<MediaEntity> songs;
  List<MediaEntity> artists;
  List<MediaEntity> genres;

  /// What every request throws.
  Exception? away;
  final asked = <String>[];

  /// How many more requests it answers before it goes.
  int? awayAfter;

  void _ask(String what) {
    asked.add(what);
    if (awayAfter case final n?) {
      if (n == 0) throw const SocketException('away');
      awayAfter = n - 1;
    }
    if (away case final e?) throw e;
  }

  @override
  bool get isAuthenticated => true;

  @override
  Future<MediaEntity?> getItem(String itemId) async {
    _ask('item $itemId');
    return [
      ...albums,
      ...songs,
      ...artists,
    ].where((e) => e.id == itemId).firstOrNull;
  }

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async {
    _ask('tracks $albumId');
    return [
      for (final s in songs)
        if (s.albumId == albumId) s,
    ];
  }

  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async {
    _ask('albums of $artistId');
    return [
      for (final a in albums)
        if (a.artistId == artistId) a,
    ].skip(startIndex).take(limit).toList();
  }

  @override
  Future<List<MediaEntity>> getArtistTracks(String artistId) async {
    _ask('songs of $artistId');
    return [
      for (final s in songs)
        if (s.artistId == artistId) s,
    ];
  }

  List<MediaEntity> _named(List<MediaEntity> all, String? term) => [
    for (final e in all)
      if (e.name.toLowerCase().contains(term?.toLowerCase() ?? '')) e,
  ];

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async {
    _ask('albums');
    return _named(albums, searchTerm);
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
  }) async {
    _ask('artists');
    return _named(artists, searchTerm);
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
  }) async {
    _ask('songs');
    return _named(songs, searchTerm);
  }

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) async {
    _ask('genres');
    return genres.skip(startIndex).take(limit).toList();
  }
}
