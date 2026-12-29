import 'dart:typed_data';

import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/track_details.dart';

class NullMusicService implements MusicService {
  @override
  String get name => 'Not Connected';

  @override
  bool get isAuthenticated => false;

  @override
  ServiceCapabilities get capabilities => ServiceCapabilities.none;

  @override
  Future<void> connect({
    required String name,
    required String url,
    required String username,
    required String password,
  }) async {}

  @override
  Future<void> logout() async {}

  @override
  Future<List<MusicLibrary>> fetchLibraries() async => const [];

  @override
  void setLibraryId(String? libraryId) {}

  @override
  Future<LibraryCounts> getCounts() async => LibraryCounts.zero;
  @override
  Future<int> getAlbumsCount() async => 0;
  @override
  Future<int> getArtistsCount() async => 0;
  @override
  Future<int> getSongsCount() async => 0;
  @override
  Future<int> getPlaylistsCount() async => 0;
  @override
  Future<int> getGenresCount() async => 0;

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async => [];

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
  }) async => [];

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async => [];

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) async => [];

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) async => [];

  @override
  @override
  Future<TrackDetails> fetchTrackDetails(String trackId) async =>
      const TrackDetails();

  @override
  Future<MediaEntity?> getItem(String itemId) async => null;
  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async => [];
  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async => [];
  @override
  Future<List<MediaEntity>> getArtistTracks(String artistId) async => [];
  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async => [];
  @override
  Future<List<MediaEntity>> getGenreTracks(
    String genreId, {
    int startIndex = 0,
    int limit = 100,
    SortField? sortBy,
    bool descending = false,
  }) async => [];
  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) async => [];
  @override
  Future<MediaEntity> createPlaylist(
    String name, {
    List<String>? itemIds,
  }) async {
    return MediaEntity(
      id: 'null_playlist_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      type: MediaItemType.playlist,
    );
  }

  @override
  Future<void> addToPlaylist(String playlistId, List<String> itemIds) async {}
  @override
  Future<List<MediaEntity>> getRadio(MediaEntity seed, {int limit = 50}) =>
      throw UnsupportedError('No server: no radio');

  @override
  Future<void> movePlaylistItem(
    String playlistId,
    MediaEntity entry,
    int newIndex, {
    MediaEntity? after,
  }) async {}

  @override
  Future<void> removeFromPlaylist(
    String playlistId,
    List<MediaEntity> entries,
  ) async {}
  @override
  Future<void> deletePlaylist(String playlistId) async {}
  @override
  Future<void> renamePlaylist(String playlistId, String newName) async {}

  @override
  Future<SearchResults> search(String query) async => SearchResults.empty;

  @override
  Future<void> toggleFavorite(String itemId, bool isFavorite) async {}

  @override
  Future<Uint8List?> fetchArtworkBytes(
    String itemId, {
    String? albumId,
    String? version,
  }) async => null;

  @override
  Future<String> getStreamUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
    String? playSessionId,
    String? streamKey,
  }) async => '';

  @override
  Future<(String, String)> getDownloadUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
  }) async => ('', '');

  @override
  Future<String?> getLyrics(String itemId) async => null;

  @override
  Future<void> reportPlaybackStart(
    String itemId, {
    String? playSessionId,
    Duration? duration,
  }) async {}

  @override
  Future<void> reportPlaybackProgress(
    String itemId, {
    required Duration position,
    required bool isPaused,
    required int volume,
    String? playSessionId,
    Duration? duration,
  }) async {}

  @override
  Future<void> reportPlaybackStopped(
    String itemId, {
    required Duration position,
    String? playSessionId,
    Duration? duration,
  }) async {}
}
