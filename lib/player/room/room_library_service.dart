import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/track_details.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';

/// A room host's library, as a `MusicService` — what the whole app browses
/// while a guest is in room mode (see `activeRoomLibraryProvider`).
///
/// Every read is a request to the host ([RoomLibraryOps]) over the room's
/// socket; the host answers from its own server, cached and rate-limited
/// there. Covers come from the host's `/art`. **Read-only**: anything that
/// would change the library (favourites, playlists) throws
/// [UnsupportedError], and nothing here streams or downloads — a guest
/// hears the host's tracks through the room ([RoomAdd] and friends), never
/// by opening them itself.
///
/// The ids it returns are the host's. They mean nothing to the guest's own
/// server, which is why everything that would look them up there — the
/// player's queue build, downloads, play reporting — is kept away from them.
class RoomLibraryService implements MusicService {
  RoomLibraryService({
    required RoomClient? Function() client,
    required this.serverId,
    required String Function() hostName,
  }) : _client = client,
       _hostName = hostName;

  final RoomClient? Function() _client;
  final String Function() _hostName;

  /// The virtual server id this library is cached under (the room's
  /// artwork namespace).
  final String serverId;

  ({int at, Future<Map<String, int>> value})? _counts;
  static final Stopwatch _clock = Stopwatch()..start();

  // ── Transport ────────────────────────────────────────────────────────

  /// Asks the host; a "busy" answer is retried twice, a moment apart.
  Future<Object?> _request(
    String op, [
    Map<String, dynamic> args = const {},
  ]) async {
    for (var attempt = 0; ; attempt++) {
      final client = _client();
      if (client == null) throw const RoomRequestFailed();
      try {
        return await client.request(op, args);
      } on RoomRequestFailed catch (e) {
        if (e.error != RoomRequestError.busy || attempt >= 2) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 300 * (attempt + 1)));
      }
    }
  }

  static List<MediaEntity> _list(Object? data) => [
    if (data is List)
      for (final e in data)
        if (e is Map) MediaEntity.fromJson(Map<String, dynamic>.from(e)),
  ];

  Future<List<MediaEntity>> _page(
    String op, {
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    PlayedFilter played = PlayedFilter.any,
    bool? enrich,
    String? id,
  }) async => _list(
    await _request(op, {
      'id': ?id,
      'start': startIndex,
      'limit': limit.clamp(1, roomLibraryMaxLimit),
      if (searchTerm != null && searchTerm.isNotEmpty) 'q': searchTerm,
      'sort': ?sortBy?.wire,
      if (descending) 'desc': true,
      if (played != PlayedFilter.any) 'played': played.name,
      'enrich': ?enrich,
    }),
  );

  // ── Identity ─────────────────────────────────────────────────────────

  @override
  String get name => _hostName();

  @override
  bool get isAuthenticated => true;

  /// The orders the host's own library honours, as its `caps` answer said; null
  /// until then, or from a host that does not say it (every order is offered,
  /// and the host answers one it cannot honour by name).
  Map<SortScope, Set<SortField>>? hostSorts;

  /// A host's library is browsed and queued from, never changed or
  /// downloaded: its favourites are the host's, its ids mean nothing to
  /// this device's own server. No radio: that would need the host's server,
  /// and the room protocol has no op for it.
  @override
  ServiceCapabilities get capabilities => ServiceCapabilities(
    readOnly: true,
    favourites: false,
    playlistEdit: false,
    downloads: false,
    preScaledArtwork: true,
    sorts: hostSorts,
  );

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

  // ── Counts ───────────────────────────────────────────────────────────

  @override
  Future<LibraryCounts> getCounts() async {
    final c = await _allCounts();
    return LibraryCounts(
      albums: c['albums'] ?? 0,
      artists: c['artists'] ?? 0,
      songs: c['songs'] ?? 0,
    );
  }

  /// One request for the five counts (the Library asks for them one by
  /// one), kept for a few seconds.
  Future<Map<String, int>> _allCounts() {
    final now = _clock.elapsedMilliseconds;
    final c = _counts;
    if (c != null && now - c.at < 10000) return c.value;
    final value = _request(RoomLibraryOps.counts).then(
      (d) => {
        if (d is Map)
          for (final e in d.entries)
            if (e.value is num) '${e.key}': (e.value as num).toInt(),
      },
    );
    _counts = (at: now, value: value);
    value.ignore();
    unawaited(value.then<void>((_) {}, onError: (Object _) => _counts = null));
    return value;
  }

  @override
  Future<int> getAlbumsCount() async => (await _allCounts())['albums'] ?? 0;
  @override
  Future<int> getArtistsCount() async => (await _allCounts())['artists'] ?? 0;
  @override
  Future<int> getSongsCount() async => (await _allCounts())['songs'] ?? 0;
  @override
  Future<int> getPlaylistsCount() async =>
      (await _allCounts())['playlists'] ?? 0;
  @override
  Future<int> getGenresCount() async => (await _allCounts())['genres'] ?? 0;

  // ── Lists ────────────────────────────────────────────────────────────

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
    if (isFavorite) return const [];
    return _page(
      RoomLibraryOps.albums,
      startIndex: startIndex,
      limit: limit,
      searchTerm: searchTerm,
      sortBy: sortBy,
      descending: descending,
      played: played,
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
  }) async {
    if (isFavorite) return const [];
    return _page(
      RoomLibraryOps.artists,
      startIndex: startIndex,
      limit: limit,
      searchTerm: searchTerm,
      sortBy: sortBy,
      descending: descending,
      played: played,
      enrich: enrich ? null : false,
    );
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
    if (isFavorite) return const [];
    return _page(
      RoomLibraryOps.songs,
      startIndex: startIndex,
      limit: limit,
      searchTerm: searchTerm,
      sortBy: sortBy,
      descending: descending,
      played: played,
    );
  }

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) async {
    if (favoritesOnly) return const [];
    return _page(
      RoomLibraryOps.playlists,
      startIndex: startIndex,
      limit: limit,
      searchTerm: searchTerm,
      sortBy: sortBy,
      descending: descending,
    );
  }

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) => _page(
    RoomLibraryOps.genres,
    startIndex: startIndex,
    limit: limit,
    searchTerm: searchTerm,
    enrich: enrich ? null : false,
  );

  // ── Details ──────────────────────────────────────────────────────────

  /// Technical details come from the host's server; a guest's Info shows
  /// the entity's own tags instead.
  @override
  Future<TrackDetails> fetchTrackDetails(String trackId) =>
      Future.error(UnsupportedError('no track details in a room library'));

  @override
  Future<MediaEntity?> getItem(String itemId) async {
    final data = await _request(RoomLibraryOps.item, {'id': itemId});
    return data is Map
        ? MediaEntity.fromJson(Map<String, dynamic>.from(data))
        : null;
  }

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async =>
      _list(await _request(RoomLibraryOps.albumTracks, {'id': albumId}));

  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) => _page(
    RoomLibraryOps.artistAlbums,
    id: artistId,
    startIndex: startIndex,
    limit: limit,
    sortBy: sortBy,
    descending: descending,
  );

  @override
  Future<List<MediaEntity>> getArtistTracks(String artistId) async =>
      _list(await _request(RoomLibraryOps.artistTracks, {'id': artistId}));

  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) => _page(
    RoomLibraryOps.genreAlbums,
    id: genreId,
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
  }) => _page(
    RoomLibraryOps.genreTracks,
    id: genreId,
    startIndex: startIndex,
    limit: limit,
    sortBy: sortBy,
    descending: descending,
  );

  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) async =>
      _list(await _request(RoomLibraryOps.playlistTracks, {'id': playlistId}));

  @override
  Future<SearchResults> search(String query) async {
    if (query.trim().isEmpty) return SearchResults.empty;
    final data = await _request(RoomLibraryOps.searchAll, {'q': query});
    return SearchResults.fromMap({
      if (data is Map)
        for (final e in data.entries) '${e.key}': _list(e.value),
    });
  }

  @override
  Future<String?> getLyrics(String itemId) async {
    final data = await _request('lyrics', {'id': itemId});
    return data is String ? data : null;
  }

  // ── Read-only ────────────────────────────────────────────────────────

  static Never _readOnly(String what) =>
      throw UnsupportedError('a room library is read-only: $what');

  @override
  Future<MediaEntity> createPlaylist(String name, {List<String>? itemIds}) =>
      Future.error(UnsupportedError('a room library is read-only'));

  @override
  Future<void> addToPlaylist(String playlistId, List<String> itemIds) async =>
      _readOnly('addToPlaylist');

  @override
  Future<void> removeFromPlaylist(
    String playlistId,
    List<MediaEntity> entries,
  ) async => _readOnly('removeFromPlaylist');

  @override
  Future<List<MediaEntity>> getRadio(MediaEntity seed, {int limit = 50}) =>
      throw UnsupportedError('A room library has no radio');

  @override
  Future<void> movePlaylistItem(
    String playlistId,
    MediaEntity entry,
    int newIndex, {
    MediaEntity? after,
  }) async => _readOnly('movePlaylistItem');

  @override
  Future<void> deletePlaylist(String playlistId) async =>
      _readOnly('deletePlaylist');

  @override
  Future<void> renamePlaylist(String playlistId, String newName) async =>
      _readOnly('renamePlaylist');

  @override
  Future<void> toggleFavorite(String itemId, bool isFavorite) async =>
      _readOnly('toggleFavorite');

  /// The room plays the host's tracks from the host; a guest never opens
  /// one itself.
  @override
  Future<String> getStreamUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
    String? playSessionId,
    String? streamKey,
  }) => Future.error(UnsupportedError('a room library is not streamed'));

  @override
  Future<(String url, String extension)> getDownloadUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
  }) => Future.error(UnsupportedError('a room library is not downloaded'));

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

  // ── Artwork ──────────────────────────────────────────────────────────

  static const int _maxArtBytes = 10 * 1024 * 1024;

  /// The host's `/art`: its cache's 512 px JPEG.
  @override
  Future<Uint8List?> fetchArtworkBytes(
    String itemId, {
    String? albumId,
    String? version,
  }) async {
    final client = _client();
    if (client == null) {
      throw const ArtworkTransientException('room library: not connected');
    }
    final http = _http ??= HttpClient()
      ..connectionTimeout = const Duration(seconds: 5)
      ..idleTimeout = const Duration(seconds: 15);
    try {
      final req = await http.getUrl(client.artUrl(itemId, albumId: albumId));
      final res = await req.close().timeout(const Duration(seconds: 10));
      if (res.statusCode == HttpStatus.notFound) {
        await res.drain<void>();
        return null;
      }
      if (res.statusCode != HttpStatus.ok) {
        await res.drain<void>();
        throw ArtworkTransientException('room art ${res.statusCode}');
      }
      final b = BytesBuilder(copy: false);
      await for (final chunk in res.timeout(const Duration(seconds: 10))) {
        b.add(chunk);
        if (b.length > _maxArtBytes) {
          throw const ArtworkTransientException('room art too large');
        }
      }
      final bytes = b.takeBytes();
      return bytes.isEmpty ? null : bytes;
    } on ArtworkTransientException {
      rethrow;
    } catch (e) {
      throw ArtworkTransientException('room art unreachable', e);
    }
  }

  /// One client for every cover, so a grid of them reuses its connections to
  /// the host.
  HttpClient? _http;

  /// Closes the covers' client — when the room is left.
  void close() {
    _http?.close(force: true);
    _http = null;
  }
}
