import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter/foundation.dart';

/// How big a library is, asked for at once (`MusicService.getCounts`).
@immutable
class LibraryCounts {
  const LibraryCounts({
    required this.albums,
    required this.artists,
    required this.songs,
  });

  final int albums;
  final int artists;
  final int songs;

  static const zero = LibraryCounts(albums: 0, artists: 0, songs: 0);

  @override
  bool operator ==(Object other) =>
      other is LibraryCounts &&
      other.albums == albums &&
      other.artists == artists &&
      other.songs == songs;

  @override
  int get hashCode => Object.hash(albums, artists, songs);

  @override
  String toString() =>
      'LibraryCounts(albums: $albums, artists: $artists, songs: $songs)';
}

/// What `MusicService.search` found, kind by kind.
///
/// Named fields instead of a map by kind, so every backend and every reader
/// spells the kinds the same way.
@immutable
class SearchResults {
  const SearchResults({
    this.songs = const [],
    this.albums = const [],
    this.artists = const [],
    this.playlists = const [],
  });

  final List<MediaEntity> songs;
  final List<MediaEntity> albums;
  final List<MediaEntity> artists;
  final List<MediaEntity> playlists;

  static const empty = SearchResults();

  SearchResults copyWith({
    List<MediaEntity>? songs,
    List<MediaEntity>? albums,
    List<MediaEntity>? artists,
    List<MediaEntity>? playlists,
  }) => SearchResults(
    songs: songs ?? this.songs,
    albums: albums ?? this.albums,
    artists: artists ?? this.artists,
    playlists: playlists ?? this.playlists,
  );

  /// The keys of the room protocol's `searchAll` answer.
  static const songsKey = 'songs';
  static const albumsKey = 'albums';
  static const artistsKey = 'artists';
  static const playlistsKey = 'playlists';

  /// Kind → results, under the wire keys above.
  Map<String, List<MediaEntity>> toMap() => {
    songsKey: songs,
    albumsKey: albums,
    artistsKey: artists,
    playlistsKey: playlists,
  };

  /// Reads a map under the wire keys; anything else is ignored.
  factory SearchResults.fromMap(Map<String, List<MediaEntity>> map) =>
      SearchResults(
        songs: map[songsKey] ?? const [],
        albums: map[albumsKey] ?? const [],
        artists: map[artistsKey] ?? const [],
        playlists: map[playlistsKey] ?? const [],
      );
}
