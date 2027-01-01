import 'dart:async';
import 'dart:math';

import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/infrastructure/domain/library_changes.dart';
import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/playlist_groups.dart';
import 'package:flumael/infrastructure/domain/radio_mix.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/composite_tag_codec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/track_details.dart';
import 'package:flumael/infrastructure/servers/plex/plex_mapper.dart';
import 'package:flumael/infrastructure/servers/plex/plex_transcode_session_manager.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/connection/server_addresses.dart';
import 'package:flumael/infrastructure/servers/shared/connection/server_transport.dart';
import 'package:flumael/infrastructure/servers/shared/library_change_feed.dart';
import 'package:flumael/infrastructure/servers/shared/play_reports.dart';
import 'package:flumael/infrastructure/servers/shared/random_seeds.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// Builds the [PlexFilter] conditions this service sends to Plex.
///
/// `dart_plex` owns the wire format — the operator-in-the-parameter-
/// name encoding (`?genre=6`, `?userRating>>=0`, `?unwatched=1`) lives in
/// `PlexFilter`, so this class only decides *which* conditions the app's
/// concepts map onto.
abstract final class _PlexFilters {
  /// `userRating > 0`.
  ///
  /// Plex has no boolean "favorite" for music. [PlexMusicService.toggleFavorite]
  /// writes rating 10 and `PlexMapper` reads any positive rating back as a
  /// favorite, so the filter has to match that same "> 0" definition —
  /// `PlexFilter.rated()` is exactly it. `dart_plex` suggests
  /// `ratingAbove(9)` for UIs where only a full 10 counts; that is a
  /// different product decision from the one `PlexMapper` already encodes,
  /// so changing it means changing both together.
  static PlexFilter favorite() => PlexFilter.rated();

  /// The `genre` condition for a genre id carried on a [MediaEntity].
  ///
  /// Plex tag ids are numeric; `MediaEntity.id` is a string because the
  /// shared contract has to hold Jellyfin's GUIDs too. Returns null when
  /// the round-trip doesn't hold — `PlexFilter.genre` needs a real tag id
  /// and a bad one would silently widen the query to the whole section.
  static PlexFilter? genre(String genreId) {
    final tagId = int.tryParse(genreId);
    return tagId == null ? null : PlexFilter.genre(tagId);
  }

  /// The condition for a [PlayedFilter], or nothing for [PlayedFilter.any].
  static List<PlexFilter> forPlayed(PlayedFilter played) => switch (played) {
    PlayedFilter.any => const [],
    PlayedFilter.played => [PlexFilter.played()],
    PlayedFilter.unplayed => [PlexFilter.unplayed()],
  };

  /// The conditions for the favourite + play-state pair every list
  /// endpoint accepts. Plex ANDs them.
  static List<PlexFilter> forList({
    required bool isFavorite,
    required PlayedFilter played,
  }) => [if (isFavorite) favorite(), ...forPlayed(played)];

  /// Narrows a search box's text to the section listing.
  static List<PlexFilter> forSearch(String? searchTerm) =>
      (searchTerm == null || searchTerm.isEmpty)
      ? const []
      : [PlexFilter.titleContains(searchTerm)];
}

class PlexMusicService
    implements
        MusicService,
        TranscodeSessionOwner,
        LiveLibrary,
        StreamingServer,
        LargeCovers,
        LatePlays,
        SeveralLibraries {
  PlexMusicService(PlexClient client, {ServerAddresses? addresses})
    : _root = client,
      _addresses = addresses,
      transcodes = PlexTranscodeSessionManager(client);

  final PlexClient _root;

  /// Where the server is, when it has several addresses.
  final ServerAddresses? _addresses;

  @override
  Future<String> openable(String url, {bool again = false}) async {
    if (again) {
      try {
        await _root.library.sections();
      } catch (_) {
        // The stream says by itself what is wrong.
      }
    }
    return openableStream(url, addresses: _addresses, token: () => _root.token);
  }

  /// One view of [_root] per [RequestScope], cancelled with the scope.
  final Expando<PlexClient> _scopedClients = Expando();

  /// The client a request goes through: [_root], or inside a
  /// [RequestScope] a view of it whose requests the scope cancels (a page
  /// left, a filter changed, a newer search). Playback, the queue build
  /// and the artwork pipeline run outside any scope and are never
  /// cancelled.
  PlexClient get _client {
    final scope = RequestScope.current;
    if (scope == null) return _root;
    return _scopedClients[scope] ??= () {
      final token = PlexCancelToken();
      scope.onCancel(token.cancel);
      return _root.withCancelToken(token);
    }();
  }

  /// Audio transcode session lifecycle (HLS/DASH register, lazy resolution
  /// when mpv opens the track, keep-alive ping, transcoded-download URL
  /// builder). Owns its own state.
  ///
  /// Callers outside the [MusicService] contract reach for this via
  /// `service.transcodes`: `MusicServiceController` pushes the user's
  /// protocol preference, the player's source resolver resolves marker URLs,
  /// and `QueueStreams` pings the server while paused.
  @override
  final PlexTranscodeSessionManager transcodes;

  /// Every order the section API knows. Albums and artists carry their own
  /// `viewCount` / `lastViewedAt` (Plex counts a play on the track and its
  /// parents), so play-count and last-played orders are real ones there; a
  /// playlist has its own `lastViewedAt` but no year.
  static const _allSorts = {
    SortField.name,
    SortField.year,
    SortField.dateAdded,
    SortField.playCount,
    SortField.lastPlayed,
    SortField.random,
  };

  static const plexCapabilities = ServiceCapabilities(
    playlistReorder: true,
    radio: true,
    serverTranscode: true,
    preScaledArtwork: true,
    loudnessOnItemOnly: true,
    sorts: {
      SortScope.albums: _allSorts,
      SortScope.artists: {
        SortField.name,
        SortField.dateAdded,
        SortField.playCount,
        SortField.lastPlayed,
        SortField.random,
      },
      SortScope.songs: _allSorts,
      SortScope.playlists: {
        SortField.name,
        SortField.dateAdded,
        SortField.lastPlayed,
        SortField.random,
      },
      SortScope.artistAlbums: _allSorts,
      SortScope.genreAlbums: _allSorts,
      SortScope.genreTracks: _allSorts,
    },
  );

  @override
  ServiceCapabilities get capabilities => plexCapabilities;

  // Cached after first fetch — reset on logout
  String? _musicSectionId;
  String? _machineIdentifier;

  // Cache of fully-parsed entities keyed by itemId, from `library.item` —
  // the only endpoint that includes Stream sub-objects (sampling rate, bit
  // depth, the lyrics stream). Insertion-ordered and trimmed from the
  // oldest end: cleared wholesale, it would turn the later lookups of a long
  // queue back into network requests.
  final Map<String, MediaEntity> _trackDetailCache = {};
  static const _trackDetailCacheMax = 256;

  void _cacheEntity(String itemId, MediaEntity entity) {
    // Tracks only. Albums and playlists change under the user (a track
    // removed, a composite rebuilt) and are refetched on purpose — a cached
    // playlist would keep its old track count after an edit.
    if (entity.type != MediaItemType.song) return;
    _trackDetailCache.remove(itemId);
    _trackDetailCache[itemId] = entity;
    while (_trackDetailCache.length > _trackDetailCacheMax) {
      _trackDetailCache.remove(_trackDetailCache.keys.first);
    }
  }

  /// The item's full metadata, null when the server no longer has it. `getLyrics` and `getItem` ask for it together
  /// when a track becomes current: the client sends one request for both.
  Future<PlexMetadata?> _itemMetadata(String itemId) async {
    final metadata = await _client.library.item(ratingKey: itemId);
    if (metadata != null) {
      _cacheEntity(itemId, PlexMapper.fromMetadata(metadata));
    }
    return metadata;
  }

  @override
  String get name => 'Plex';

  @override
  bool get isAuthenticated => _client.token != null;

  // ─── Authentication ───────────────────────────────────────────────────────

  @override
  Future<void> connect({
    required String name,
    required String url,
    required String username,
    required String password,
  }) async {
    // Authenticate against plex.tv via the library's legacy username/password
    // flow. Returns a PlexUser with .authToken populated.
    final user = await _client.account.signInWithPassword(
      username: username,
      password: password,
    );
    _root.setToken(user.authToken);
    _root.connect(url);
    // plex.tv answered, not the server: ask it whether it is there and takes
    // this account.
    await _root.library.sections();
  }

  @override
  Future<void> logout() async {
    _musicSectionId = null;
    _machineIdentifier = null;
    _sectionTrackTotal = null;
    _genreMemo = null;
    _sonicUnavailable = false;
    _randomSeeds.clear();
    _trackDetailCache.clear();
    transcodes.clear();
    _root.setToken(null);
  }

  // ─── Live updates ─────────────────────────────────────────────────────────

  /// The notification WebSocket, as [LibraryChange]s of the music section
  /// in use ([libraryChangeOf]).
  @override
  Stream<LibraryChange> libraryChanges() {
    String? section;
    return openedLibrary(
      () async {
        section = await _getMusicSectionId();
        await _addresses?.inUse();
        return _root.notifications.connectWebSocket();
      },
      (notification) {
        final changes = [
          for (final event in notification.events)
            ?libraryChangeOf(event, section: section),
        ];
        changes.forEach(_forget);
        return changes;
      },
    );
  }

  /// Drops the cached tracks [change] names, so the read it leads to asks
  /// the server.
  void _forget(LibraryChange change) =>
      _trackDetailCache.removeWhere((id, _) => change.names(id));

  /// What [event] changed in [section]'s library, or null when nothing
  /// the app shows:
  /// - an item **ready** after processing (an edit, a refresh, new
  ///   artwork, a track analysed): it, its parent and root are read again
  ///   — not the lists, which a scan or an analysis would otherwise
  ///   reload once a second; a scan ending does that;
  /// - an item **deleted**: gone, and the lists with it;
  /// - a **library scan ended** on the section: the lists;
  /// - a play **stopped**: the item's play state (play counts, recently
  ///   played).
  ///
  /// Another section's events are ignored.
  @visibleForTesting
  static LibraryChange? libraryChangeOf(PlexEvent event, {String? section}) {
    bool elsewhere(String? id) =>
        id != null && section != null && id != section;
    switch (event) {
      case PlexLibraryItemEvent(:final sectionId) when elsewhere(sectionId):
        return null;
      case PlexLibraryItemEvent(isDeleted: true, :final itemId):
        return LibraryChange(removed: {itemId}, listsChanged: true);
      case PlexLibraryItemEvent(
        isReady: true,
        :final itemId,
        :final parentItemId,
        :final rootItemId,
      ):
        return LibraryChange(updated: {itemId, ?parentItemId, ?rootItemId});
      case PlexActivityEvent(
            isLibraryScan: true,
            isEnded: true,
            :final librarySectionId,
          )
          when !elsewhere(librarySectionId):
        return const LibraryChange(listsChanged: true);
      case PlexPlaySessionEvent(state: PlexPlayState.stopped, :final ratingKey)
          when ratingKey.isNotEmpty:
        return LibraryChange(userData: {ratingKey});
      default:
        return null;
    }
  }

  // ─── Library helpers ──────────────────────────────────────────────────────

  /// Returns the ratingKey of the first music library section found.
  Future<String?> _getMusicSectionId() async {
    if (_musicSectionId != null) return _musicSectionId;
    final sections = await _client.library.sections();
    // One was chosen meanwhile.
    if (_musicSectionId != null) return _musicSectionId;
    for (final s in sections) {
      if (s.type == PlexLibraryType.music) {
        _musicSectionId = s.id;
        return _musicSectionId;
      }
    }
    return null;
  }

  @override
  Future<List<MusicLibrary>> fetchLibraries() async {
    if (_client.baseUrl == null) return const [];
    final sections = await _client.library.sections();
    return sections
        .map((s) {
          // Map dart_plex's cross-backend type onto the app's enum.
          final mappedType = switch (s.type) {
            PlexLibraryType.music => MusicLibraryType.music,
            PlexLibraryType.movie => MusicLibraryType.movies,
            PlexLibraryType.show => MusicLibraryType.tvShows,
            PlexLibraryType.photo => MusicLibraryType.photos,
            PlexLibraryType.unknown => MusicLibraryType.other,
          };
          return MusicLibrary(
            id: s.id,
            name: s.title.isNotEmpty ? s.title : 'Library',
            type: mappedType,
          );
        })
        .where((l) => l.id.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<List<MediaEntity>> albumsIn(String libraryId, {int limit = 50}) async {
    final page = await _client.library.allByType(
      sectionId: libraryId,
      type: PlexMetadataType.album,
      size: limit,
      sort: _plexSort(SortField.playCount, true, list: 'albumsIn|$libraryId'),
    );
    return page.items.map(PlexMapper.fromMetadata).toList(growable: false);
  }

  @override
  void setLibraryId(String? libraryId) {
    // Override auto-detection by pre-seeding the cached section ID.
    // A null value clears the cache so the next read does the fallback
    // "first music library" scan.
    _musicSectionId = libraryId;
    // The genre-widening yardstick is a count of *this* section's tracks;
    // kept across a switch, it would measure the new section against the
    // old one's size.
    _sectionTrackTotal = null;
    _genreMemo = null;
    _sonicUnavailable = false;
  }

  /// The server's unique machineIdentifier (needed for playlist URIs).
  ///
  /// Throws when it cannot be read: every caller is a playlist write, and
  /// a write that silently did nothing is worse than one that failed.
  Future<String> _getMachineIdentifier() async {
    final cached = _machineIdentifier;
    if (cached != null) return cached;
    final id = await _client.server.identity();
    final machineId = id.machineIdentifier;
    if (machineId.isEmpty) {
      throw StateError('Plex did not report a machineIdentifier');
    }
    return _machineIdentifier = machineId;
  }

  /// One seed per shuffled list (see [RandomSeeds]).
  final RandomSeeds _randomSeeds = RandomSeeds();

  /// The `sort` parameter for [sortBy]. [list] names the list for a random
  /// order's seed, kept while it is paged from [startIndex] 0.
  PlexSort _plexSort(
    SortField? sortBy,
    bool descending, {
    required String list,
    int startIndex = 0,
  }) {
    if (sortBy == SortField.random) {
      return PlexSort('random:${_randomSeeds.seedFor(list, startIndex)}');
    }
    final field = switch (sortBy) {
      SortField.name || SortField.random || null => PlexSort.titleSort,
      SortField.year => PlexSort.year,
      SortField.dateAdded => PlexSort.addedAt,
      SortField.lastPlayed => PlexSort.lastViewedAt,
      SortField.playCount => PlexSort.viewCount,
    };
    return descending ? field.desc : field.asc;
  }

  // ─── Section queries ──────────────────────────────────────────────────────

  /// One page of the music section, as entities.
  ///
  /// `searchTerm` becomes a title condition rather than its own argument —
  /// see [_PlexFilters.forSearch].
  Future<List<MediaEntity>> _getItems({
    required PlexMetadataType type,
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    List<PlexFilter> filters = const [],
  }) async {
    final sectionId = await _getMusicSectionId();
    if (sectionId == null) return const [];

    final page = await _client.library.allByType(
      sectionId: sectionId,
      type: type,
      start: startIndex,
      size: limit,
      sort: _plexSort(
        sortBy,
        descending,
        list: '${type.name}|$sectionId|$searchTerm|${filters.join('&')}',
        startIndex: startIndex,
      ),
      filters: [...filters, ..._PlexFilters.forSearch(searchTerm)],
    );
    return page.items.map(PlexMapper.fromMetadata).toList(growable: false);
  }

  Future<int> _getCount({required PlexMetadataType type}) async {
    final sectionId = await _getMusicSectionId();
    if (sectionId == null) return 0;
    return _client.library.countByType(sectionId: sectionId, type: type);
  }

  /// [read], or `[]` when Plex answers 404 — the item asked about is gone,
  /// which is a confirmed "nothing", not a failure (see [MusicService]).
  static Future<List<T>> _emptyIfMissing<T>(
    Future<List<T>> Function() read,
  ) async {
    try {
      return await read();
    } on PlexException catch (e) {
      if (e.type == PlexErrorType.notFound) return const [];
      rethrow;
    }
  }

  // ─── Library Counts ───────────────────────────────────────────────────────

  /// Three counts at once (`countByType`: no rows in any of them).
  @override
  Future<LibraryCounts> getCounts() async {
    final (albums, artists, songs) = await (
      getAlbumsCount(),
      getArtistsCount(),
      getSongsCount(),
    ).wait;
    return LibraryCounts(albums: albums, artists: artists, songs: songs);
  }

  @override
  Future<int> getAlbumsCount() => _getCount(type: PlexMetadataType.album);

  @override
  Future<int> getArtistsCount() => _getCount(type: PlexMetadataType.artist);

  @override
  Future<int> getSongsCount() => _getCount(type: PlexMetadataType.track);

  @override
  Future<int> getPlaylistsCount() =>
      _client.playlists.count(type: PlexMediaType.audio);

  @override
  Future<int> getGenresCount() async => (await _genreDirectory()).length;

  // ─── Library Fetching ─────────────────────────────────────────────────────

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) => _getItems(
    type: PlexMetadataType.album,
    startIndex: startIndex,
    limit: limit,
    searchTerm: searchTerm,
    sortBy: sortBy,
    descending: descending,
    filters: _PlexFilters.forList(isFavorite: isFavorite, played: played),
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
  }) async {
    final artists = await _getItems(
      type: PlexMetadataType.artist,
      startIndex: startIndex,
      limit: limit,
      searchTerm: searchTerm,
      sortBy: sortBy,
      descending: descending,
      filters: _PlexFilters.forList(isFavorite: isFavorite, played: played),
    );

    if (!enrich) return artists;

    // Plex leaves the album count out of the artist listing: one request
    // for each, with no rows.
    final countFutures = artists.map((artist) async {
      try {
        return artist.copyWith(
          childCount: await _client.library.countChildren(ratingKey: artist.id),
        );
      } catch (_) {
        // The count decorates an artist already in hand.
        return artist;
      }
    });
    return Future.wait(countFutures);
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
  }) => _getItems(
    type: PlexMetadataType.track,
    startIndex: startIndex,
    limit: limit,
    searchTerm: searchTerm,
    sortBy: sortBy,
    descending: descending,
    filters: _PlexFilters.forList(isFavorite: isFavorite, played: played),
  );

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) async {
    final sort = _plexSort(
      sortBy,
      descending,
      list: 'playlists|$searchTerm|$favoritesOnly',
      startIndex: startIndex,
    );
    final text = searchTerm?.trim() ?? '';
    final split = text.contains(',');
    // Asked for with the whole list alone: any other goes by what is known.
    final smart = startIndex == 0 && text.isEmpty && !favoritesOnly
        ? _smartPlaylists(again: true)
        : _smart;
    final page = await _client.playlists.list(
      type: PlexMediaType.audio,
      start: split ? 0 : startIndex,
      size: split ? _splitSearchRows : limit,
      sort: sort,
      filters: [
        if (favoritesOnly) _PlexFilters.favorite(),
        ..._PlexFilters.forSearch(split ? _longestPart(text) : text),
      ],
    );
    final ruled = await smart ?? const <String>{};
    var playlists = page
        .map(PlexMapper.fromMetadata)
        .map((p) => ruled.contains(p.id) ? p.copyWith(smart: true) : p);
    if (split) {
      final needle = text.toLowerCase();
      playlists = playlists
          .where((p) => p.name.toLowerCase().contains(needle))
          .skip(startIndex)
          .take(limit);
    }
    return Future.wait(playlists.map(_enrichPlaylistComposite));
  }

  Future<Set<String>>? _smart;

  static const _mostSmart = 1000;

  /// The ids of the smart playlists, which no item says of itself: the list
  /// is asked for them alone. Read once, and [again] with the playlists.
  Future<Set<String>> _smartPlaylists({bool again = false}) {
    final known = _smart;
    if (known != null && !again) return known;
    final read = RequestScope.detached(_readSmart);
    _smart = read;
    return read;
  }

  /// Best effort: a playlist not known as smart is only one the server
  /// refuses to change.
  Future<Set<String>> _readSmart() async {
    try {
      Future<Set<String>> read(bool smart) async => {
        for (final p in await _client.playlists.list(
          type: PlexMediaType.audio,
          smart: smart,
          size: _mostSmart,
        ))
          p.ratingKey,
      };
      final smart = await read(true);
      if (smart.isEmpty) return smart;
      // A server that does not know the filter answers with every playlist,
      // whichever kind is asked for.
      return smart.difference(await read(false));
    } catch (e, s) {
      _smart = null;
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'plex',
        key: 'plex-smart-playlists',
      );
      return const {};
    }
  }

  /// Rows read for a search with a comma in it. Plex reads the comma as "or"
  /// and has no escape for it, so the server is asked for the longest part
  /// and the whole text is matched here, on every row at once: a page cut
  /// first and filtered after would look like the last one.
  static const _splitSearchRows = 1000;

  static String _longestPart(String text) => text
      .split(',')
      .map((part) => part.trim())
      .reduce((a, b) => b.length > a.length ? b : a);

  static const _compositeScanRows = 50;

  Future<MediaEntity> _enrichPlaylistComposite(MediaEntity playlist) async {
    try {
      // One page, not the playlist: the whole item list of a long playlist
      // is hundreds of KB, fetched and decoded for four covers — measured
      // at ~130–150 ms of UI-thread stall when the Library opened. Fifty
      // rows is what the Jellyfin backend reads for the same purpose.
      final tracks = await _client.playlists.items(
        playlistId: playlist.id,
        start: 0,
        size: _compositeScanRows,
      );
      if (tracks.isEmpty) return playlist;

      // Walk tracks and collect up to 4 distinct album IDs so playlists whose
      // first tracks share an album still produce a varied composite.
      // CompositeArtworkBlender pads with repetition when fewer than 4
      // distinct albums are available. Source bytes are resolved per-id by
      // `artworkPathProvider` so they share the unified cache with the
      // regular album-tile rendering — no double fetch.
      final seenAlbums = <String>{};
      final ids = <String>[];
      for (final track in tracks) {
        final entity = PlexMapper.fromMetadata(track);
        if (entity.imageTag == null) continue;
        final albumKey = entity.albumId ?? entity.id;
        if (!seenAlbums.add(albumKey)) continue;
        ids.add(albumKey);
        if (ids.length == 4) break;
      }
      if (ids.isEmpty) return playlist;

      final compositeTag = CompositeTagCodec.build(playlist.id, ids);
      return playlist.copyWith(
        imageTag: compositeTag,
        imageTags: {'Primary': compositeTag},
      );
    } catch (_) {
      return playlist;
    }
  }

  // ─── Genres ───────────────────────────────────────────────────────────────

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) async {
    var tags = await _genreDirectory();

    if (searchTerm != null && searchTerm.isNotEmpty) {
      final needle = searchTerm.toLowerCase();
      tags = tags
          .where((t) => t.title.toLowerCase().contains(needle))
          .toList(growable: false);
    }

    // `/library/sections/{id}/genre` has no pagination, so we slice.
    final from = startIndex.clamp(0, tags.length);
    final to = (startIndex + limit).clamp(from, tags.length);
    tags = tags.sublist(from, to);

    if (!enrich) return tags.map(PlexMapper.fromTag).toList(growable: false);
    return Future.wait(tags.map(_enrichGenre));
  }

  /// How long [_genreDirectory] keeps an answer.
  static const genreDirectoryTtl = Duration(seconds: 60);

  /// Overridable for tests: the clock [genreDirectoryTtl] is measured on.
  @visibleForTesting
  DateTime Function() now = DateTime.now;

  ({String section, DateTime at, Future<List<PlexTag>> tags})? _genreMemo;

  /// The music section's genre directory, de-duplicated — kept for
  /// [genreDirectoryTtl] per section, and shared by concurrent callers.
  ///
  /// `/genre` has no paging, so without this every page of the genre list,
  /// and the count beside it, would download the whole directory again.
  /// Cleared by [setLibraryId] and [logout]; a failed request is not kept.
  ///
  /// Tags carrying no id are dropped. `dart_plex` reports `id == null`
  /// when it could not resolve a filterable id from the row, and a
  /// query with no genre value comes back as the entire unfiltered
  /// section — which would render as "this genre contains everything"
  /// rather than as the failure it is.
  Future<List<PlexTag>> _genreDirectory() async {
    final sectionId = await _getMusicSectionId();
    if (sectionId == null) return const [];
    final memo = _genreMemo;
    final at = now();
    if (memo != null &&
        memo.section == sectionId &&
        at.difference(memo.at) < genreDirectoryTtl) {
      return memo.tags;
    }
    // Shared by every caller for a minute: one leaving must not cancel it.
    final tags = RequestScope.detached(() => _fetchGenreDirectory(sectionId));
    _genreMemo = (section: sectionId, at: at, tags: tags);
    tags.ignore();
    unawaited(
      tags.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_genreMemo?.tags, tags)) _genreMemo = null;
        },
      ),
    );
    return tags;
  }

  Future<List<PlexTag>> _fetchGenreDirectory(String sectionId) async {
    final tags = await _client.library.genres(
      sectionId: sectionId,
      type: PlexMetadataType.album,
    );
    final seen = <int>{};
    return tags
        .where((t) => t.id != null && seen.add(t.id!))
        .toList(growable: false);
  }

  /// Maps a genre tag to an entity, filling in the album count and the
  /// 4-quadrant cover — neither of which Plex includes in the genre
  /// directory response — from a single small filtered album page.
  Future<MediaEntity> _enrichGenre(PlexTag tag) async {
    final genre = PlexMapper.fromTag(tag);
    final sectionId = await _getMusicSectionId();
    if (sectionId == null) return genre;
    try {
      // `PlexFilter.of` reads both the field name and the id off the tag,
      // so neither is spelled by hand here.
      final page = await _client.library.allByType(
        sectionId: sectionId,
        type: PlexMetadataType.album,
        size: 4,
        filters: [PlexFilter.of(tag)],
      );
      final counted = genre.copyWith(childCount: page.totalSize);

      final ids = page.items
          .map(PlexMapper.fromMetadata)
          .where((a) => a.imageTag != null)
          .map((a) => a.id)
          .take(4)
          .toList(growable: false);
      if (ids.isEmpty) return counted;

      final compositeTag = CompositeTagCodec.build(genre.id, ids);
      return counted.copyWith(
        imageTag: compositeTag,
        imageTags: {'Primary': compositeTag},
      );
    } catch (_) {
      return genre;
    }
  }

  // ─── Item Details ─────────────────────────────────────────────────────────

  @override
  Future<TrackDetails> fetchTrackDetails(String trackId) async {
    final track = await getItem(trackId);
    if (track == null) return const TrackDetails();

    String? releaseDate = track.releaseDate;
    String? genre = track.genres.isNotEmpty ? track.genres.first : null;

    if ((releaseDate == null || genre == null) && track.albumId != null) {
      // Enrichment: the track's own details are already in hand, and an
      // album that cannot be read only leaves these two rows empty.
      MediaEntity? album;
      try {
        album = await getItem(track.albumId!);
      } catch (_) {
        album = null;
      }
      releaseDate ??= album?.releaseDate;
      genre ??= album?.genres.isNotEmpty == true ? album!.genres.first : null;
    }

    return TrackDetails(
      container: track.container,
      codec: track.codec,
      bitrate: track.bitRate,
      sampleRate: track.sampleRate,
      bitDepth: track.bitDepth,
      channels: track.channels,
      fileSize: track.size,
      artist: track.artistNames.isNotEmpty
          ? track.artistNames.join(', ')
          : track.artist,
      albumArtist: track.artist,
      album: track.album,
      genre: genre,
      year: track.productionYear,
      releaseDate: releaseDate,
      trackNumber: track.indexNumber,
      discNumber: track.parentIndexNumber,
    );
  }

  @override
  Future<MediaEntity?> getItem(String itemId) async {
    if (_trackDetailCache.containsKey(itemId)) {
      return _trackDetailCache[itemId];
    }
    final metadata = await _itemMetadata(itemId);
    if (metadata == null) return null;
    var entity = PlexMapper.fromMetadata(metadata);
    if (entity.type == MediaItemType.playlist) {
      final smart = _smartPlaylists();
      entity = await _enrichPlaylistComposite(entity);
      if ((await smart).contains(entity.id)) {
        entity = entity.copyWith(smart: true);
      }
    }
    _cacheEntity(itemId, entity);
    return entity;
  }

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) =>
      _emptyIfMissing(() async {
        final children = await _client.library.children(ratingKey: albumId);
        return children
            .map(PlexMapper.fromMetadata)
            .where((e) => e.type == MediaItemType.song)
            .toList(growable: false);
      });

  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) => _emptyIfMissing(() async {
    final children = await _client.library.children(
      ratingKey: artistId,
      start: startIndex,
      size: limit,
      sort: _plexSort(
        sortBy ?? SortField.year,
        descending,
        list: 'artistAlbums|$artistId',
        startIndex: startIndex,
      ),
    );
    return children
        .map(PlexMapper.fromMetadata)
        .where((e) => e.type == MediaItemType.album)
        .toList(growable: false);
  });

  @override
  Future<List<MediaEntity>> getArtistTracks(String artistId) =>
      _emptyIfMissing(() async {
        final leaves = await _client.library.allLeaves(ratingKey: artistId);
        return leaves.map(PlexMapper.fromMetadata).toList(growable: false);
      });

  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) {
    final filter = _PlexFilters.genre(genreId);
    // An id that isn't a Plex tag id can only produce a query that comes
    // back as the whole section. Empty is the honest answer.
    if (filter == null) return Future.value(const []);
    return _getItems(
      type: PlexMetadataType.album,
      startIndex: startIndex,
      limit: limit,
      sortBy: sortBy,
      descending: descending,
      filters: [filter],
    );
  }

  /// Section-wide track total, cached for the session.
  ///
  /// Only used as the yardstick in [getGenreTracks] — see there for why a
  /// genre query has to be measured against the unfiltered size.
  int? _sectionTrackTotal;

  Future<int?> _cachedSectionTrackTotal() async {
    if (_sectionTrackTotal != null) return _sectionTrackTotal;
    try {
      final total = await _getCount(type: PlexMetadataType.track);
      if (total > 0) _sectionTrackTotal = total;
      return _sectionTrackTotal;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<MediaEntity>> getGenreTracks(
    String genreId, {
    int startIndex = 0,
    int limit = 100,
    SortField? sortBy,
    bool descending = false,
  }) async {
    final filter = _PlexFilters.genre(genreId);
    if (filter == null) return const [];

    final sectionId = await _getMusicSectionId();
    if (sectionId == null) return const [];

    // Plex's filter vocabulary is per-section, and a field the server does
    // not recognise for a given type is **ignored**, not rejected — the
    // response comes back as the unfiltered section, and here it would
    // render as a genre card containing the user's entire library.
    //
    // Rather than assume `genre` narrows a track-type query (which varies
    // with server version and how the section was scanned), the result is
    // measured: if the container reports the same total as the unfiltered
    // section, the filter did nothing and the answer is discarded.
    try {
      final page = await _client.library.allByType(
        sectionId: sectionId,
        type: PlexMetadataType.track,
        start: startIndex,
        size: limit,
        sort: _plexSort(
          sortBy,
          descending,
          list: 'genreTracks|$genreId',
          startIndex: startIndex,
        ),
        filters: [filter],
      );

      final sectionTotal = await _cachedSectionTrackTotal();
      final widened = sectionTotal != null && page.totalSize >= sectionTotal;
      if (!widened && page.items.isNotEmpty) {
        return page.items.map(PlexMapper.fromMetadata).toList(growable: false);
      }
    } catch (e) {
      // Only a server refusing the filter is what the album walk is for. Any
      // other failure is said: an empty answer would be the end of the list.
      if (e is! PlexException || !_refusesFilter(e)) rethrow;
    }

    // The walk answers one page and cannot continue from an index: past the
    // first it would repeat the same tracks.
    if (startIndex > 0) return const [];
    return _genreTracksViaAlbums(genreId, limit: limit);
  }

  static bool _refusesFilter(PlexException e) =>
      e.statusCode == 400 || e.statusCode == 404;

  /// Fallback for [getGenreTracks]: genre → albums → tracks.
  ///
  /// Bounded on purpose: walking *every* album of a genre on a well-stocked
  /// library means dozens of requests to fill one card. Twelve albums at a
  /// concurrency of four is enough material for a thirty-track mix.
  Future<List<MediaEntity>> _genreTracksViaAlbums(
    String genreId, {
    required int limit,
  }) async {
    const albumBudget = 12;
    const concurrency = 4;

    final albums = await getGenreAlbums(genreId, limit: albumBudget);
    if (albums.isEmpty) return const [];

    final tracks = <MediaEntity>[];
    for (var i = 0; i < albums.length; i += concurrency) {
      final batch = albums.skip(i).take(concurrency);
      final results = await Future.wait(
        batch.map((album) => getAlbumTracks(album.id)),
      );
      for (final result in results) {
        tracks.addAll(result);
      }
      if (tracks.length >= limit) break;
    }
    return tracks.take(limit).toList(growable: false);
  }

  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) =>
      _emptyIfMissing(() async {
        final items = await _client.playlists.items(playlistId: playlistId);
        return items.map(PlexMapper.fromMetadata).toList(growable: false);
      });

  // ─── Playlist Mutations ───────────────────────────────────────────────────

  @override
  Future<MediaEntity> createPlaylist(
    String name, {
    List<String>? itemIds,
  }) async {
    // Plex requires the machineIdentifier to build the playlist URI.
    final machineId = await _getMachineIdentifier();
    final ids = itemIds ?? const <String>[];
    final playlist = await _client.playlists.create(
      title: name,
      type: PlexMediaType.audio,
      machineIdentifier: machineId,
      itemRatingKeys: ids.take(playlistGroup).toList(),
    );
    final made = PlexMapper.fromMetadata(playlist);
    if (ids.length > playlistGroup) {
      try {
        await addToPlaylist(made.id, ids.sublist(playlistGroup));
      } catch (_) {
        // One that holds a part is not the one asked for: whoever asks again
        // would find two.
        try {
          await deletePlaylist(made.id);
        } catch (e, s) {
          ErrorReporter.report(
            e,
            s,
            source: 'server',
            context: 'create playlist',
          );
        }
        rethrow;
      }
    }
    return made;
  }

  @override
  Future<void> addToPlaylist(String playlistId, List<String> itemIds) async {
    if (itemIds.isEmpty) return;
    final machineId = await _getMachineIdentifier();
    await sendInGroups(
      itemIds,
      (group) => _client.playlists.addItems(
        playlistId: playlistId,
        machineIdentifier: machineId,
        itemRatingKeys: group,
      ),
    );
  }

  /// Plex's DELETE names an entry (`playlistItemID`), never the track.
  /// Entries listed by [getPlaylistTracks] carry it; an entity without one
  /// is resolved here — every entry of that track. A failure throws: the
  /// caller rolls its optimistic removal back.
  @override
  Future<void> removeFromPlaylist(
    String playlistId,
    List<MediaEntity> entries,
  ) async {
    if (entries.isEmpty) return;
    final entryIds = [for (final e in entries) ?e.playlistItemId];
    final byTrack = {
      for (final e in entries)
        if (e.playlistItemId == null) e.id,
    };
    if (byTrack.isNotEmpty) {
      final tracks = await _client.playlists.items(playlistId: playlistId);
      for (final track in tracks) {
        if (!byTrack.contains(track.ratingKey)) continue;
        final entryId = track.playlistItemId;
        if (entryId != null) entryIds.add(entryId);
      }
    }
    for (final entryId in entryIds) {
      await _client.playlists.removeItem(
        playlistId: playlistId,
        playlistItemId: entryId,
      );
    }
  }

  /// Similar artists the fallback walks, one `allLeaves` each.
  static const _radioFallbackArtists = 4;

  /// Overridable for tests: the order of the fallback's pools.
  @visibleForTesting
  Random Function() radioRandom = Random.new;

  /// Set when the section's `/nearest` answered 403 — the server (or the
  /// account) cannot use sonic analysis, typically no Plex Pass. Later
  /// radios go straight to the fallback instead of asking again. Cleared
  /// by [setLibraryId] and [logout].
  bool _sonicUnavailable = false;

  /// A radio around [seed], in three steps, every one bounded:
  ///
  /// 1. **Seed tracks.** A song is its own seed. An album, an artist, a
  ///    playlist or a genre costs one request for its tracks, of which up
  ///    to three are kept ([RadioMix.representatives]: most played, else
  ///    spread over the list; a genre asks for its 50 most played).
  /// 2. **Sonic neighbours.** `/library/metadata/{track}/nearest` for each
  ///    seed, at once — Plex's sonic analysis, which a server has only with
  ///    Plex Pass and the analysis switched on. An album seed excludes its
  ///    own album (`excludeParentID`). The answers are interleaved.
  /// 3. **Fallback, when sonic gave nothing** (the server never analysed
  ///    the library, or refuses the endpoint with a 400/403/404 — a 403
  ///    is remembered for the section and `/nearest` is not asked again
  ///    this session): the seed's
  ///    artist plus up to four artists Plex lists as similar
  ///    (`/library/metadata/{artist}/similar`, from the metadata agent, no
  ///    analysis needed), each one `allLeaves` — a path-scoped request
  ///    that cannot widen to the section — shuffled and interleaved; a
  ///    genre seed adds its own most-played tracks. So without sonic
  ///    analysis this is an *artist-neighbourhood* mix, not a sonic one.
  ///
  /// At most 1 + 3 requests with sonic analysis, 1 + 3 + 1 + 5 without.
  /// The seed song and, for an album, its album are never in the answer.
  @override
  Future<List<MediaEntity>> getRadio(MediaEntity seed, {int limit = 50}) async {
    final List<MediaEntity> pool;
    switch (seed.type) {
      case MediaItemType.song:
        pool = [seed];
      case MediaItemType.album:
        pool = await getAlbumTracks(seed.id);
      case MediaItemType.artist:
        pool = await getArtistTracks(seed.id);
      case MediaItemType.playlist:
        pool = await getPlaylistTracks(seed.id);
      case MediaItemType.genre:
        pool = await getGenreTracks(
          seed.id,
          limit: 50,
          sortBy: SortField.playCount,
          descending: true,
        );
      default:
        return const [];
    }
    final seeds = RadioMix.representatives(pool);
    if (seeds.isEmpty) return const [];

    final excludeIds = {
      if (seed.type == MediaItemType.song) seed.id,
      for (final s in seeds) s.id,
    };
    final excludeAlbums = {
      if (seed.type == MediaItemType.album) seed.id,
      if (seed.type == MediaItemType.song && seed.albumId != null)
        seed.albumId!,
    };
    final excludeParent = seed.type == MediaItemType.album
        ? int.tryParse(seed.id)
        : null;

    final perSeed = (limit / seeds.length).ceil() + 10;
    final sonic = _sonicUnavailable
        ? const <List<MediaEntity>>[]
        : await Future.wait([
            for (final s in seeds) _nearest(s.id, perSeed, excludeParent),
          ]);
    final fromSonic = RadioMix.interleave(
      sonic,
      limit: limit,
      excludeIds: excludeIds,
      excludeAlbumIds: excludeAlbums,
    );
    if (fromSonic.isNotEmpty) return fromSonic;

    // ── Fallback: the artist's neighbourhood ──
    final artistId = seed.type == MediaItemType.artist
        ? seed.id
        : seeds.map((s) => s.artistId).nonNulls.firstOrNull;
    final random = radioRandom();
    final sources = <List<MediaEntity>>[];
    if (artistId != null) {
      final similar = await _similarArtists(artistId);
      final artists = [
        artistId,
        ...similar.where((id) => id != artistId),
      ].take(_radioFallbackArtists + 1).toList();
      final tracks = await Future.wait(artists.map(getArtistTracks));
      for (final t in tracks) {
        sources.add(RadioMix.shuffled(t, random));
      }
    }
    if (seed.type == MediaItemType.genre) {
      sources.add(RadioMix.shuffled(pool, random));
    }
    return RadioMix.interleave(
      sources,
      limit: limit,
      excludeIds: excludeIds,
      excludeAlbumIds: excludeAlbums,
    );
  }

  /// Sonic neighbours of a track, or `[]` when the server has none to
  /// give — a 400/404 (no sonic analysis) is "nothing", a dead server
  /// throws. A 403 is Plex refusing sonic analysis to this server or
  /// account (no Plex Pass): "nothing" too, and remembered for the section
  /// ([_sonicUnavailable]). A 401 stays an auth failure.
  Future<List<MediaEntity>> _nearest(
    String trackId,
    int limit,
    int? excludeParent,
  ) async {
    try {
      final items = await _client.library.nearestToTrack(
        ratingKey: trackId,
        limit: limit,
        excludeParentRatingKey: excludeParent?.toString(),
      );
      return items.map(PlexMapper.fromMetadata).toList(growable: false);
    } on PlexException catch (e) {
      if (e.type == PlexErrorType.notFound ||
          e.type == PlexErrorType.badRequest) {
        return const [];
      }
      if (e.statusCode == 403) {
        _sonicUnavailable = true;
        return const [];
      }
      rethrow;
    }
  }

  /// Ids of the artists Plex lists as similar to [artistId] (metadata
  /// agent), or `[]` when it lists none or does not know the artist.
  Future<List<String>> _similarArtists(String artistId) async {
    try {
      final items = await _client.library.similar(
        ratingKey: artistId,
        count: _radioFallbackArtists,
      );
      return [
        for (final m in items)
          if (m.type == PlexMetadataType.artist) m.ratingKey,
      ];
    } on PlexException catch (e) {
      if (e.type == PlexErrorType.notFound ||
          e.type == PlexErrorType.badRequest) {
        return const [];
      }
      rethrow;
    }
  }

  /// Plex moves an entry *after* another entry (none = to the top), both
  /// named by `playlistItemID`. With [entry] and [after] as listed by
  /// [getPlaylistTracks] that is one request; only an entity without its
  /// entry id costs a read of the playlist first.
  @override
  Future<void> movePlaylistItem(
    String playlistId,
    MediaEntity entry,
    int newIndex, {
    MediaEntity? after,
  }) async {
    var entryId = entry.playlistItemId;
    var afterId = newIndex <= 0 ? null : after?.playlistItemId;
    if (entryId == null || (newIndex > 0 && afterId == null)) {
      final entries = await _client.playlists.items(playlistId: playlistId);
      String? idOf(PlexMetadata m) => m.playlistItemId;
      final known = entryId;
      final from = entries.indexWhere(
        (t) => known != null ? idOf(t) == known : t.ratingKey == entry.id,
      );
      if (from < 0) return;
      entryId = idOf(entries[from]);
      if (entryId == null) return;
      final rest = [...entries]..removeAt(from);
      final target = newIndex.clamp(0, rest.length);
      afterId = target == 0 ? null : idOf(rest[target - 1]);
    }
    await _client.playlists.moveItem(
      playlistId: playlistId,
      playlistItemId: entryId,
      afterPlaylistItemId: afterId,
    );
  }

  @override
  Future<void> deletePlaylist(String playlistId) =>
      _client.playlists.delete(playlistId: playlistId);

  @override
  Future<void> renamePlaylist(String playlistId, String newName) =>
      _client.playlists.rename(playlistId: playlistId, title: newName);

  // ─── Search ───────────────────────────────────────────────────────────────

  @override
  Future<SearchResults> search(String query) async {
    final sectionId = await _getMusicSectionId();
    final hubs = await _client.search.hubs(query: query, sectionId: sectionId);
    var results = SearchResults.empty;
    for (final hub in hubs) {
      final entities = hub.items
          .map(PlexMapper.fromMetadata)
          .toList(growable: false);
      results = switch (hub.type) {
        'artist' => results.copyWith(artists: entities),
        'album' => results.copyWith(albums: entities),
        'track' => results.copyWith(songs: entities),
        'playlist' => results.copyWith(playlists: entities),
        _ => results,
      };
    }
    return results;
  }

  // ─── Actions ──────────────────────────────────────────────────────────────

  @override
  Future<void> toggleFavorite(String itemId, bool isFavorite) =>
      _client.playback.setFavorite(ratingKey: itemId, isFavorite: isFavorite);

  @override
  Future<Uint8List?> fetchLargeArtwork(String itemId, {String? version}) =>
      _cover(itemId, version, largeArtworkSize);

  @override
  Future<Uint8List?> fetchArtworkBytes(
    String itemId, {
    String? albumId,
    String? version,
  }) async {
    final own = await _cover(itemId, version, artworkCacheSize);
    if (own != null) return own;

    // Fallback to album cover when the item itself produced nothing —
    // covers the common case of an audio track with no per-track artwork
    // but a populated album thumb.
    //
    // Recursive call: routed through the same method (NOT through
    // `getOrFetch`) because we're inside the artwork pipeline already
    // and re-entering it would deadlock on the inflight slot. We
    // accept that the album bytes are fetched on every track that
    // lacks per-track art (instead of being deduplicated per album)
    // — Plex returns the same transcoded JPEG fast enough that the
    // duplication is invisible. If profiling proves otherwise, hoist
    // this fallback up to the caller so it can pre-resolve the album
    // ArtworkRef once per album group.
    if (albumId != null && albumId != itemId) {
      return fetchArtworkBytes(albumId);
    }
    return null;
  }

  /// [itemId]'s own cover, fitted in [size]; null when it has none.
  Future<Uint8List?> _cover(String itemId, String? version, int size) async {
    if (_client.baseUrl == null) return null;
    // Hit `/library/metadata/<id>/thumb` directly. Only a 404 or a 410 says
    // "no artwork" (`null`, memoised in the negative cache). Anything else, a
    // refused sign-in and "too many requests" included, raises
    // `ArtworkTransientException`: it says nothing of the cover, and a retry
    // on a later render can succeed.
    final token = _client.token ?? '';
    // The versioned path (`/library/metadata/<id>/thumb/<ts>`, what the
    // mapper keeps as `artworkVersion`) when we have it for this very item:
    // the timestamp changes when the cover does, so the transcoder's own
    // cache never answers with the old picture. Anything else — no version,
    // or a version naming another item — asks for the unversioned path,
    // which Plex resolves to the current thumb.
    final thumbPath =
        plexVersionedThumbPath(itemId, version) ??
        '/library/metadata/$itemId/thumb';
    final encodedThumb = Uri.encodeComponent(thumbPath);
    final url =
        '${_client.baseUrl}/photo/:/transcode?url=$encodedThumb'
        '&X-Plex-Token=$token&minSize=1&upscale=0'
        '&width=$size&height=$size';

    Uint8List? primaryBytes;
    try {
      final response = await _client.requestBytes(url);
      final data = response.data;
      if (data != null && data.isNotEmpty) {
        primaryBytes = Uint8List.fromList(data);
      }
    } on PlexException catch (e) {
      final status = e.statusCode ?? 0;
      // Not there: the album fallback below tries, and if both fail
      // ArtworkCacheService memoises the null.
      if (!saysNoArtwork(status)) {
        throw ArtworkTransientException(
          'Plex thumb fetch failed for $itemId (status=$status)',
          e,
        );
      }
    }

    return primaryBytes;
  }

  @override
  Future<String> getStreamUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
    String? playSessionId,
    String? streamKey,
  }) async {
    if (_client.baseUrl == null || _client.token == null || itemId.isEmpty) {
      return '';
    }

    try {
      // The Part key is all the URL needs. Entities from any list response
      // carry it; only one without it (persisted by an older version)
      // costs a per-track lookup.
      var partKey = streamKey;
      if (partKey == null) {
        final metadata = await _itemMetadata(itemId);
        final media = metadata == null || metadata.media.isEmpty
            ? null
            : metadata.media.first;
        partKey = media?.parts.isNotEmpty == true
            ? media!.parts.first.key
            : null;
      }
      if (partKey == null) return '';

      if (maxStreamingBitrate != null && maxStreamingBitrate > 0) {
        // Plex's "one-client-one-session" rule means a new start.mpd
        // on the SAME X-Plex-Session-Identifier will terminate any
        // previous transcode session for that identifier. During
        // gapless prefetch that kills the still-playing track —
        // segment fetches then 404 and seek-back fails. The
        // transcode manager handles giving each track a distinct
        // session identifier; callers just hand off bitrate + codec.
        return transcodes.register(
          itemId: itemId,
          partKey: partKey,
          bitrateKbps: maxStreamingBitrate ~/ 1000,
          codec: audioCodec ?? 'aac',
          playSessionId: playSessionId,
        );
      }

      return _client.streaming
          .directFileUrl(partKey: partKey, download: false)
          .$1;
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'plex',
        key: 'stream-url',
        context: 'stream URL for $itemId',
      );
      return '';
    }
  }

  @override
  Future<(String, String)> getDownloadUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
  }) async {
    if (_client.baseUrl == null || _client.token == null || itemId.isEmpty) {
      return ('', '');
    }

    try {
      final metadata = await _itemMetadata(itemId);
      if (metadata == null) return ('', '');
      final media = metadata.media.isNotEmpty ? metadata.media.first : null;
      final part = media?.parts.isNotEmpty == true ? media!.parts.first : null;
      final partKey = part?.key;
      if (partKey == null) return ('', '');

      final (directUrl, ext) = _client.streaming.directFileUrl(
        partKey: partKey,
      );
      final directExt = ext.toLowerCase();

      // No transcoding needed — return the original file URL.
      if (maxStreamingBitrate == null || maxStreamingBitrate <= 0) {
        return (directUrl, directExt);
      }

      // Transcoded download: Plex ignores audioCodec / maxAudioBitrate
      // on the direct part URL — we must go through the transcoding
      // pipeline. The session manager builds the URL and falls back
      // to the direct copy on decision refusal.
      return await transcodes.buildDownloadUrl(
        itemId: itemId,
        bitrateKbps: maxStreamingBitrate ~/ 1000,
        codec: audioCodec ?? 'aac',
        directFallbackUrl: directUrl,
        directFallbackExt: directExt,
      );
    } catch (e, s) {
      // Out of reach, or not now: the download waits, it does not fail.
      if (isNetworkFailure(e) || isServerError(e)) rethrow;
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'plex',
        key: 'download-url',
        context: 'download URL for $itemId',
      );
      return ('', '');
    }
  }

  @override
  Future<String?> getLyrics(String itemId) async {
    try {
      // Fetch full track metadata to find the LRC lyrics stream (streamType: 4).
      // Plex stores lyrics as external .lrc files indexed as streams, not at
      // the /lyrics endpoint — that endpoint returns 404 for local LRC files.
      final metadata = await _itemMetadata(itemId);
      if (metadata == null) return null;
      final part =
          metadata.media.isNotEmpty && metadata.media.first.parts.isNotEmpty
          ? metadata.media.first.parts.first
          : null;
      final lyricsStream = part?.streams.where((s) => s.isLyrics).firstOrNull;
      final streamKey = lyricsStream?.key;
      if (streamKey == null) return null;

      final lyrics = await _client.streaming.lyrics(streamKey: streamKey);
      if (lyrics == null) return null;
      final trimmed = lyrics.text.trim();
      return trimmed.isEmpty ? null : trimmed;
    } catch (e, s) {
      // A server that did not answer is not "no lyrics": rethrown, the player marks
      // the track `detailsFailed` and asks again.
      if (isNetworkFailure(e) || isServerError(e) || isRequestCancelled(e)) {
        rethrow;
      }
      ErrorReporter.report(e, s, source: 'plex-lyrics');
      return null;
    }
  }

  // ─── Playback Reporting ───────────────────────────────────────────────────

  /// The items a start was sent for in this session, with the duration
  /// that went with it. A stop is sent only for one of these (Plex can
  /// answer 400 to any other), and a later report without a duration
  /// reuses it.
  final Map<String, int> _timelineDurations = {};

  /// Sends one `/:/timeline` report, or nothing when the duration is
  /// unknown (≤ 0) — Plex is not told about a track it cannot place. The
  /// time is clamped into [0, duration]: mpv's last position can run past
  /// the duration the server listed. A failure is reported once per
  /// [key] with the parameters sent (never the token), so the next real
  /// rejection says what was rejected.
  Future<bool> _timeline({
    required String itemId,
    required PlexPlayState state,
    required Duration position,
    required Duration? duration,
    required String key,
    required String context,
    bool continuing = false,
  }) async {
    final given = duration?.inMilliseconds ?? 0;
    final durationMs = given > 0 ? given : (_timelineDurations[itemId] ?? 0);
    if (durationMs <= 0) return false;
    final timeMs = position.inMilliseconds.clamp(0, durationMs);
    try {
      await _client.playback.timeline(
        ratingKey: itemId,
        playState: state,
        timeMs: timeMs,
        durationMs: durationMs,
        continuing: continuing,
      );
      return true;
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'plex',
        key: key,
        context:
            '$context (ratingKey=$itemId state=${state.wire} time=$timeMs '
            'duration=$durationMs continuing=${continuing ? 1 : 0})',
      );
      return false;
    }
  }

  final PlayReports _reports = PlayReports();

  @override
  Future<bool> heardOf(String itemId) => _reports.heardOf(itemId);

  @override
  Future<MediaEntity?> itemNow(String itemId) async {
    final now = await _itemMetadata(itemId);
    return now == null ? null : PlexMapper.fromMetadata(now);
  }

  @override
  bool get datesLatePlays => false;

  @override
  Future<void> countPlay(String itemId, DateTime startedAt) =>
      _client.playback.scrobble(ratingKey: itemId);

  @override
  Future<void> reportPlaybackStart(
    String itemId, {
    String? playSessionId,
    Duration? duration,
  }) async {
    if (!_client.isAuthenticated) return;
    final ms = duration?.inMilliseconds ?? 0;
    if (ms <= 0) return;
    _timelineDurations[itemId] = ms;
    // Bounded: a long session plays thousands of tracks.
    while (_timelineDurations.length > 64) {
      _timelineDurations.remove(_timelineDurations.keys.first);
    }
    // No `playQueueItemID`: this app plays no Plex play queue, so there is
    // no such item to name. The duration is the track's: with 0 Plex shows
    // no progress.
    await _reports.begin(
      itemId,
      _timeline(
        itemId: itemId,
        state: PlexPlayState.playing,
        position: Duration.zero,
        duration: duration,
        key: 'timeline-start',
        context: 'reporting playback start',
      ),
    );
  }

  @override
  Future<void> reportPlaybackProgress(
    String itemId, {
    required Duration position,
    required bool isPaused,
    required int volume,
    String? playSessionId,
    Duration? duration,
  }) async {
    if (!_client.isAuthenticated) return;
    if (!_timelineDurations.containsKey(itemId)) return;
    await _timeline(
      itemId: itemId,
      state: isPaused ? PlexPlayState.paused : PlexPlayState.playing,
      position: position,
      duration: duration,
      key: 'timeline-progress',
      context: 'reporting playback progress',
    );
  }

  @override
  Future<void> reportPlaybackStopped(
    String itemId, {
    required Duration position,
    String? playSessionId,
    Duration? duration,
  }) async {
    if (!_client.isAuthenticated) return;
    // A stop for an item this session never started (a server switch, a
    // start skipped for want of a duration) is not sent.
    // Forgotten before the wait: a repeated track starts again meanwhile.
    final known = _timelineDurations.remove(itemId);
    if (known == null) return;
    // The track-transition report Plex's own web client sends:
    //   state=stopped + continuing=1
    //
    // Plex reaps a transcode session when the same client identifier
    // reports state=playing with a *different* ratingKey. A bare
    // state=stopped would also trigger reap logic, but `continuing=1`
    // tells Plex the client is about to start a new track in the same
    // flow — Plex does NOT reap the old session on this message. The
    // next state=playing (for the new ratingKey) is what actually
    // triggers the reap, at which point we're already on the new track.
    //
    // Without continuing=1 the session would be reaped immediately,
    // before mpv has drained its prefetch buffer of the old track —
    // and any seek-back on the old track would 404.
    await _reports.add(
      itemId,
      _timeline(
        itemId: itemId,
        state: PlexPlayState.stopped,
        position: position,
        duration: duration ?? Duration(milliseconds: known),
        key: 'timeline-stop',
        context: 'reporting playback stop',
        continuing: true,
      ),
    );
  }
}

/// [version] as a thumb path for [itemId] —
/// `/library/metadata/<itemId>/thumb/<ts>` — or null when it is not one (no
/// version, another item's thumb, a composite or a `/playlists/…` path).
@visibleForTesting
String? plexVersionedThumbPath(String itemId, String? version) {
  if (version == null) return null;
  final prefix = '/library/metadata/$itemId/thumb/';
  if (!version.startsWith(prefix)) return null;
  final ts = version.substring(prefix.length);
  if (ts.isEmpty || ts.contains('/') || ts.contains('?')) return null;
  return version;
}
