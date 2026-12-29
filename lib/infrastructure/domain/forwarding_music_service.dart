import 'dart:typed_data';

import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/track_details.dart';

/// A library that answers as [whole] does, but for what it overrides. Of the
/// roles it has the covers' alone: the others are asked of the server's own
/// service.
abstract class ForwardingMusicService implements MusicService, LargeCovers {
  ForwardingMusicService(this.whole);

  /// All the server has.
  final MusicService whole;

  @override
  ServiceCapabilities get capabilities => whole.capabilities;

  @override
  Future<LibraryCounts> getCounts() => whole.getCounts();

  @override
  Future<int> getAlbumsCount() => whole.getAlbumsCount();

  @override
  Future<int> getArtistsCount() => whole.getArtistsCount();

  @override
  Future<int> getSongsCount() => whole.getSongsCount();

  @override
  Future<int> getGenresCount() => whole.getGenresCount();

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) => whole.getAlbums(
    startIndex: startIndex,
    limit: limit,
    searchTerm: searchTerm,
    sortBy: sortBy,
    descending: descending,
    isFavorite: isFavorite,
    played: played,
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
  }) => whole.getArtists(
    startIndex: startIndex,
    limit: limit,
    searchTerm: searchTerm,
    sortBy: sortBy,
    descending: descending,
    isFavorite: isFavorite,
    played: played,
    enrich: enrich,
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
  }) => whole.getSongs(
    startIndex: startIndex,
    limit: limit,
    searchTerm: searchTerm,
    sortBy: sortBy,
    descending: descending,
    isFavorite: isFavorite,
    played: played,
  );

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) => whole.getGenres(
    startIndex: startIndex,
    limit: limit,
    searchTerm: searchTerm,
    enrich: enrich,
  );

  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) => whole.getGenreAlbums(
    genreId,
    startIndex: startIndex,
    limit: limit,
    sortBy: sortBy,
    descending: descending,
  );

  @override
  Future<List<MediaEntity>> getGenreTracks(
    String genreId, {
    int startIndex = 0,
    int limit = 100,
    SortField? sortBy,
    bool descending = false,
  }) => whole.getGenreTracks(
    genreId,
    startIndex: startIndex,
    limit: limit,
    sortBy: sortBy,
    descending: descending,
  );

  @override
  Future<SearchResults> search(String query) => whole.search(query);

  @override
  String get name => whole.name;

  @override
  bool get isAuthenticated => whole.isAuthenticated;

  @override
  Future<void> connect({
    required String name,
    required String url,
    required String username,
    required String password,
  }) => whole.connect(
    name: name,
    url: url,
    username: username,
    password: password,
  );

  @override
  Future<void> logout() => whole.logout();

  @override
  Future<List<MusicLibrary>> fetchLibraries() => whole.fetchLibraries();

  @override
  void setLibraryId(String? libraryId) => whole.setLibraryId(libraryId);

  @override
  Future<int> getPlaylistsCount() => whole.getPlaylistsCount();

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) => whole.getPlaylists(
    startIndex: startIndex,
    limit: limit,
    searchTerm: searchTerm,
    sortBy: sortBy,
    descending: descending,
    favoritesOnly: favoritesOnly,
  );

  @override
  Future<TrackDetails> fetchTrackDetails(String trackId) =>
      whole.fetchTrackDetails(trackId);

  @override
  Future<MediaEntity?> getItem(String itemId) => whole.getItem(itemId);

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) =>
      whole.getAlbumTracks(albumId);

  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) => whole.getArtistAlbums(
    artistId,
    startIndex: startIndex,
    limit: limit,
    sortBy: sortBy,
    descending: descending,
  );

  @override
  Future<List<MediaEntity>> getArtistTracks(String artistId) =>
      whole.getArtistTracks(artistId);

  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) =>
      whole.getPlaylistTracks(playlistId);

  @override
  Future<MediaEntity> createPlaylist(String name, {List<String>? itemIds}) =>
      whole.createPlaylist(name, itemIds: itemIds);

  @override
  Future<void> addToPlaylist(String playlistId, List<String> itemIds) =>
      whole.addToPlaylist(playlistId, itemIds);

  @override
  Future<void> removeFromPlaylist(
    String playlistId,
    List<MediaEntity> entries,
  ) => whole.removeFromPlaylist(playlistId, entries);

  @override
  Future<void> movePlaylistItem(
    String playlistId,
    MediaEntity entry,
    int newIndex, {
    MediaEntity? after,
  }) => whole.movePlaylistItem(playlistId, entry, newIndex, after: after);

  @override
  Future<void> deletePlaylist(String playlistId) =>
      whole.deletePlaylist(playlistId);

  @override
  Future<void> renamePlaylist(String playlistId, String newName) =>
      whole.renamePlaylist(playlistId, newName);

  @override
  Future<List<MediaEntity>> getRadio(MediaEntity seed, {int limit = 50}) =>
      whole.getRadio(seed, limit: limit);

  @override
  Future<void> toggleFavorite(String itemId, bool isFavorite) =>
      whole.toggleFavorite(itemId, isFavorite);

  @override
  Future<Uint8List?> fetchArtworkBytes(
    String itemId, {
    String? albumId,
    String? version,
  }) => whole.fetchArtworkBytes(itemId, albumId: albumId, version: version);

  @override
  Future<Uint8List?> fetchLargeArtwork(String itemId, {String? version}) async {
    final Object server = whole;
    return server is LargeCovers
        ? server.fetchLargeArtwork(itemId, version: version)
        : null;
  }

  @override
  Future<String> getStreamUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
    String? playSessionId,
    String? streamKey,
  }) => whole.getStreamUrl(
    itemId,
    maxStreamingBitrate: maxStreamingBitrate,
    audioCodec: audioCodec,
    playSessionId: playSessionId,
    streamKey: streamKey,
  );

  @override
  Future<(String url, String extension)> getDownloadUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
  }) => whole.getDownloadUrl(
    itemId,
    maxStreamingBitrate: maxStreamingBitrate,
    audioCodec: audioCodec,
  );

  @override
  Future<String?> getLyrics(String itemId) => whole.getLyrics(itemId);

  @override
  Future<void> reportPlaybackStart(
    String itemId, {
    String? playSessionId,
    Duration? duration,
  }) => whole.reportPlaybackStart(
    itemId,
    playSessionId: playSessionId,
    duration: duration,
  );

  @override
  Future<void> reportPlaybackProgress(
    String itemId, {
    required Duration position,
    required bool isPaused,
    required int volume,
    String? playSessionId,
    Duration? duration,
  }) => whole.reportPlaybackProgress(
    itemId,
    position: position,
    isPaused: isPaused,
    volume: volume,
    playSessionId: playSessionId,
    duration: duration,
  );

  @override
  Future<void> reportPlaybackStopped(
    String itemId, {
    required Duration position,
    String? playSessionId,
    Duration? duration,
  }) => whole.reportPlaybackStopped(
    itemId,
    position: position,
    playSessionId: playSessionId,
    duration: duration,
  );
}
