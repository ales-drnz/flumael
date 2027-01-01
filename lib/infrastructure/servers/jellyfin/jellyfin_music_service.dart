// ignore_for_file: use_null_aware_elements
import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:flumael/infrastructure/domain/library_changes.dart';
import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/playlist_groups.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/composite_tag_codec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/track_details.dart';
import 'package:flumael/infrastructure/servers/jellyfin/jellyfin_mapper.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/connection/server_addresses.dart';
import 'package:flumael/infrastructure/servers/shared/connection/server_transport.dart';
import 'package:flumael/infrastructure/servers/shared/library_change_feed.dart';
import 'package:flumael/infrastructure/servers/shared/play_reports.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

class JellyfinMusicService
    implements
        MusicService,
        LiveLibrary,
        StreamingServer,
        LatePlays,
        LargeCovers,
        SeveralLibraries {
  final JellyfinClient _root;

  /// One view of [_root] per [RequestScope], cancelled with the scope.
  final Expando<JellyfinClient> _scopedClients = Expando();

  /// The client a request goes through: [_root], or inside a
  /// [RequestScope] a view of it whose requests the scope cancels (a page
  /// left, a filter changed, a newer search). Playback, the queue build
  /// and the artwork pipeline run outside any scope and are never
  /// cancelled.
  JellyfinClient get _client {
    final scope = RequestScope.current;
    if (scope == null) return _root;
    return _scopedClients[scope] ??= () {
      final token = JellyfinCancelToken();
      scope.onCancel(token.cancel);
      return _root.withCancelToken(token);
    }();
  }

  // Cached after first fetch — reset on logout
  String? _musicLibraryId;

  JellyfinMusicService(JellyfinClient client, {ServerAddresses? addresses})
    : _root = client,
      _addresses = addresses;

  /// Where the server is, when it has several addresses.
  final ServerAddresses? _addresses;

  @override
  Future<String> openable(String url, {bool again = false}) async {
    if (again) {
      try {
        await _root.library.userViews();
      } catch (_) {
        // The stream says by itself what is wrong.
      }
    }
    return openableStream(url, addresses: _addresses, token: () => _root.token);
  }

  @override
  String get name => 'Jellyfin';

  @override
  bool get isAuthenticated => _client.token != null;

  /// Albums, artists and playlists carry no play state of their own here:
  /// Jellyfin records a play on the track (`UserData` of an `Audio`), so an
  /// album's `PlayCount` / `DatePlayed` are nearly always empty and those
  /// orders would be noise. Tracks have them all.
  static const _collectionSorts = {
    SortField.name,
    SortField.year,
    SortField.dateAdded,
    SortField.random,
  };
  static const _trackSorts = {
    SortField.name,
    SortField.year,
    SortField.dateAdded,
    SortField.playCount,
    SortField.lastPlayed,
    SortField.random,
  };

  static const jellyfinCapabilities = ServiceCapabilities(
    playlistReorder: true,
    radio: true,
    serverTranscode: true,
    preScaledArtwork: true,
    sorts: {
      SortScope.albums: _collectionSorts,
      SortScope.artists: {
        SortField.name,
        SortField.dateAdded,
        SortField.random,
      },
      SortScope.songs: _trackSorts,
      SortScope.playlists: {
        SortField.name,
        SortField.dateAdded,
        SortField.random,
      },
      SortScope.artistAlbums: _collectionSorts,
      SortScope.genreAlbums: _collectionSorts,
      SortScope.genreTracks: _trackSorts,
    },
  );

  @override
  ServiceCapabilities get capabilities => jellyfinCapabilities;

  @override
  Future<void> connect({
    required String name,
    required String url,
    required String username,
    required String password,
  }) async {
    // Set the base URL up-front so the AuthenticateByName call goes to
    // the right host.
    _root.connect(url);
    final auth = await _client.user.authenticateByName(
      username: username,
      password: password,
    );
    _root.setSession(token: auth.accessToken, userId: auth.user.id);
  }

  @override
  Future<void> logout() async {
    _musicLibraryId = null;
    _randomOrders.clear();
    _transcodedSessions.clear();
    _root.clearSession();
  }

  /// Albums, artists and songs of the music library in use, three counts
  /// at once — as Plex counts its section. `/Items/Counts` (one request)
  /// counts every library on the server, so it answers only for a server
  /// with no music view.
  @override
  Future<LibraryCounts> getCounts() async {
    final music = await _getMusicLibraryId();
    if (music == null) {
      final counts = await _client.library.counts();
      return LibraryCounts(
        albums: counts.albumCount,
        artists: counts.artistCount,
        songs: counts.songCount,
      );
    }
    final (albums, artists, songs) = await (
      getAlbumsCount(),
      getArtistsCount(),
      getSongsCount(),
    ).wait;
    return LibraryCounts(albums: albums, artists: artists, songs: songs);
  }

  @override
  Future<int> getAlbumsCount() async => _client.items.count(
    parentId: await _getMusicLibraryId(),
    includeItemTypes: const [JellyfinItemKind.musicAlbum],
  );

  /// `/Artists` under the music library (`artists.musicArtists`): `/Items`
  /// ignores `parentId` for `MusicArtist` (dart_jellyfin, verified on 12.0
  /// and 12.4), and would count every library's artists.
  @override
  Future<int> getArtistsCount() async {
    final page = await _client.artists.musicArtists(
      parentId: await _getMusicLibraryId(),
      limit: 0,
      enableUserData: false,
    );
    return page.totalRecordCount;
  }

  @override
  Future<int> getSongsCount() async => _client.items.count(
    parentId: await _getMusicLibraryId(),
    includeItemTypes: const [JellyfinItemKind.audio],
  );

  @override
  Future<int> getPlaylistsCount() =>
      _client.items.count(includeItemTypes: const [JellyfinItemKind.playlist]);

  @override
  Future<int> getGenresCount() async {
    // `limit: 0` asks for the total without the rows.
    final page = await _genreIndex(limit: 0);
    return page.totalRecordCount > 0
        ? page.totalRecordCount
        : page.items.length;
  }

  /// The music library the genre queries are scoped to, or null when the
  /// server has none.
  ///
  /// A failure to list the views throws. A null answer would be an
  /// *unscoped* query (`parentId` absent), and the genre pages would quietly
  /// count and cover every music library on the server.
  Future<String?> _getMusicLibraryId() async {
    if (_musicLibraryId != null) return _musicLibraryId;
    final views = await _client.library.userViews();
    // One was chosen meanwhile.
    if (_musicLibraryId != null) return _musicLibraryId;
    for (final v in views) {
      final t = v.collectionType?.toLowerCase() ?? '';
      if (t.contains('music') || t.contains('audio')) {
        _musicLibraryId = v.id;
        return _musicLibraryId;
      }
    }
    return null;
  }

  /// The `/socket` WebSocket, as [LibraryChange]s for this user
  /// ([libraryChangeOf]).
  @override
  Stream<LibraryChange> libraryChanges() => openedLibrary(
    () async {
      await _addresses?.inUse();
      return _root.notifications.connect();
    },
    (notification) => [
      ?libraryChangeOf(notification.event, userId: _root.userId),
    ],
  );

  /// What [event] changed, or null when nothing the app shows:
  /// - **user data** of this user (another user's are ignored): those
  ///   items' play state, and their favourite flag as the server now has
  ///   it;
  /// - **library changed**: updated items are read again; added or
  ///   removed items (or folders gaining or losing children) put the lists
  ///   out of date. Jellyfin batches a scan's changes itself.
  @visibleForTesting
  static LibraryChange? libraryChangeOf(JellyfinEvent event, {String? userId}) {
    switch (event) {
      case JellyfinUserDataChangedEvent(:final changes)
          when userId == null || event.userId == userId:
        if (changes.isEmpty) return null;
        return LibraryChange(
          userData: {for (final c in changes) c.itemId},
          favourites: {for (final c in changes) c.itemId: c.isFavorite},
        );
      case JellyfinLibraryChangedEvent(isEmpty: false):
        return LibraryChange(
          updated: event.itemsUpdated.toSet(),
          removed: event.itemsRemoved.toSet(),
          listsChanged:
              event.itemsAdded.isNotEmpty ||
              event.itemsRemoved.isNotEmpty ||
              event.foldersAddedTo.isNotEmpty ||
              event.foldersRemovedFrom.isNotEmpty,
        );
      default:
        return null;
    }
  }

  @override
  Future<List<MusicLibrary>> fetchLibraries() async {
    if (_client.userId == null) return const [];
    final views = await _client.library.userViews();
    return views
        .map((v) {
          // Jellyfin `CollectionType`: music | movies | tvshows | books |
          // musicvideos | photos | homevideos | mixed | (null/empty = mixed).
          final rawType = v.collectionType?.toLowerCase() ?? '';
          final mappedType =
              rawType.contains('music') || rawType.contains('audio')
              ? MusicLibraryType.music
              : rawType.contains('movie')
              ? MusicLibraryType.movies
              : rawType.contains('tv')
              ? MusicLibraryType.tvShows
              : rawType.contains('photo') || rawType.contains('home')
              ? MusicLibraryType.photos
              : rawType.contains('book')
              ? MusicLibraryType.books
              : MusicLibraryType.other;
          return MusicLibrary(
            id: v.id,
            name: v.name.isNotEmpty ? v.name : 'Library',
            type: mappedType,
          );
        })
        .where((l) => l.id.isNotEmpty)
        .toList(growable: false);
  }

  @override
  void setLibraryId(String? libraryId) {
    // Override auto-detection by pre-seeding the cached library ID.
    // A null value clears the cache so the next read does the fallback
    // "first music library" scan.
    _musicLibraryId = libraryId;
  }

  /// Translates the contract's play-state narrowing onto `/Items`'
  /// tri-state `isPlayed` parameter: null is "don't narrow".
  static bool? _isPlayed(PlayedFilter played) => switch (played) {
    PlayedFilter.any => null,
    PlayedFilter.played => true,
    PlayedFilter.unplayed => false,
  };

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async => _getItems(
    itemTypes: const [JellyfinItemKind.musicAlbum],
    parentId: await _getMusicLibraryId(),
    startIndex: startIndex,
    limit: limit,
    searchTerm: searchTerm,
    sortBy: sortBy ?? SortField.name,
    descending: descending,
    isFavorite: isFavorite ? true : null,
    isPlayed: _isPlayed(played),
    fields: JellyfinItemsApi.browseFields,
  );

  @override
  Future<List<MediaEntity>> albumsIn(String libraryId, {int limit = 50}) =>
      _getItems(
        itemTypes: const [JellyfinItemKind.musicAlbum],
        parentId: libraryId,
        limit: limit,
        sortBy: SortField.playCount,
        descending: true,
        fields: JellyfinItemsApi.browseFields,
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
  }) async => _getItems(
    itemTypes: const [JellyfinItemKind.musicArtist],
    parentId: await _getMusicLibraryId(),
    startIndex: startIndex,
    limit: limit,
    searchTerm: searchTerm,
    sortBy: sortBy ?? SortField.name,
    descending: descending,
    isFavorite: isFavorite ? true : null,
    isPlayed: _isPlayed(played),
    fields: JellyfinItemsApi.browseFields,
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
  }) async => _getItems(
    itemTypes: const [JellyfinItemKind.audio],
    parentId: await _getMusicLibraryId(),
    startIndex: startIndex,
    limit: limit,
    searchTerm: searchTerm,
    sortBy: sortBy ?? SortField.name,
    descending: descending,
    isFavorite: isFavorite ? true : null,
    isPlayed: _isPlayed(played),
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
    // Both narrowings travel to the server. Applied here, to one page, the
    // favourite one would make a page of 50 with three favourites 3 rows, and
    // the pager takes "fewer than 50" for the end of the list.
    final playlists = await _getItems(
      itemTypes: const [JellyfinItemKind.playlist],
      startIndex: startIndex,
      limit: limit,
      searchTerm: searchTerm,
      sortBy: sortBy ?? SortField.name,
      descending: descending,
      isFavorite: favoritesOnly ? true : null,
      fields: JellyfinItemsApi.browseFields,
    );
    return Future.wait(playlists.map(_enrichPlaylistComposite));
  }

  Future<MediaEntity> _enrichPlaylistComposite(MediaEntity playlist) async {
    try {
      final page = await _client.items.list(
        parentId: playlist.id,
        includeItemTypes: const [JellyfinItemKind.audio],
        limit: 50,
        enableUserData: false,
        enableTotalRecordCount: false,
      );
      if (page.items.isEmpty) return playlist;

      // Walk tracks and collect up to 4 distinct album IDs so a playlist
      // whose first tracks share an album still shows a varied composite.
      // CompositeArtworkBlender pads with repetition when fewer than 4
      // distinct albums are available. Source bytes are resolved per-id
      // by `artworkPathProvider` so they share the unified cache with
      // the regular album-tile rendering — no double fetch.
      //
      // Prefer the album as the quadrant source. Jellyfin audio items
      // rarely carry their own `ImageTags.Primary` — the cover lives on
      // the album and is advertised on the track as
      // `AlbumPrimaryImageTag` — so keying on the track's own tag would
      // leave most playlists with no composite at all. Falling back to the
      // track id covers the single-file-with-embedded-art case.
      final seenAlbums = <String>{};
      final ids = <String>[];
      for (final track in page.items) {
        final albumId = track.albumId;
        final source = (albumId != null && track.albumPrimaryImageTag != null)
            ? albumId
            : (track.imageTags['Primary'] != null ? track.id : null);
        if (source == null) continue;
        if (!seenAlbums.add(source)) continue;
        ids.add(source);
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
    final page = await _genreIndex(
      startIndex: startIndex,
      limit: limit,
      searchTerm: searchTerm,
    );

    // De-duplicate by id (defensive — some servers emit the same genre
    // twice) before enriching, so a duplicate doesn't cost a second
    // round-trip.
    final seen = <String>{};
    final genres = page.items
        .map(JellyfinMapper.fromItem)
        .where((g) => g.id.isNotEmpty && seen.add(g.id))
        .toList(growable: false);

    if (!enrich) return genres;
    return Future.wait(genres.map(_enrichGenre));
  }

  /// One page of the music library's genre index.
  ///
  /// Both `getGenres` and `getGenresCount` go through here so the tile
  /// count and the list can't come from differently-scoped queries.
  ///
  /// The music library's genres: `/Genres` with the music library as
  /// `parentId`, which answers the `MusicGenre` items, whose ids
  /// `items.list(genreIds:)` filters by and `/Items/{id}/InstantMix` mixes
  /// from. `/MusicGenres` answers the same ids, but is deprecated and hidden
  /// by Jellyfin 12.
  ///
  /// Without a music library (a server whose music sits in a mixed
  /// library: no view says `music`) the list is the whole server's,
  /// narrowed to genres of tracks: `/Genres` with no `parentId` answers the
  /// `Genre` items — other ids, which filter `genreIds` just as well, but
  /// whose instant mix is empty (a genre radio there plays nothing).
  Future<JellyfinQueryResult<JellyfinItem>> _genreIndex({
    int startIndex = 0,
    int? limit,
    String? searchTerm,
  }) async {
    final music = await _getMusicLibraryId();
    return _client.genres.list(
      parentId: music,
      includeItemTypes: [if (music == null) JellyfinItemKind.audio],
      startIndex: startIndex,
      limit: limit,
      searchTerm: searchTerm,
      fields: const [JellyfinItemField.itemCounts],
    );
  }

  /// Fills in the album count and the 4-quadrant cover from a single
  /// small album page per genre. The genre list reports item counts that
  /// mix albums, artists and tracks, so the album count is worth the
  /// extra call.
  Future<MediaEntity> _enrichGenre(MediaEntity genre) async {
    try {
      final page = await _albumsInGenre(genre.id, limit: 4);
      final counted = genre.copyWith(childCount: page.totalRecordCount);
      if (counted.imageTag != null) return counted;

      final ids = page.items
          .map(JellyfinMapper.fromItem)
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

  /// A page of albums carrying [genreId], scoped to the selected music
  /// library, *with its total* — the genre tile's album count.
  ///
  /// The scoping matters: `getGenres` lists genres under `parentId`, so
  /// an unscoped album query would count (and cover) albums from music
  /// libraries the user didn't pick — the genre tile would then claim
  /// more albums than its detail page shows.
  Future<JellyfinQueryResult<JellyfinItem>> _albumsInGenre(
    String genreId, {
    int? limit,
  }) async => _client.items.list(
    parentId: await _getMusicLibraryId(),
    includeItemTypes: const [JellyfinItemKind.musicAlbum],
    genreIds: [genreId],
    limit: limit,
    fields: JellyfinItemsApi.browseFields,
  );

  /// Tracks carrying [genreId] — one request.
  ///
  /// Scoped to the selected music library for the same reason
  /// [_albumsInGenre] is: `getGenres` lists genres under `parentId`, so an
  /// unscoped query would pull tracks from music libraries the user didn't
  /// pick.
  ///
  /// `fields` is passed explicitly (dart_jellyfin has no default for it) —
  /// without it `Genres` comes back empty, and the recommendation engine
  /// scores genre affinity off exactly that field.
  @override
  Future<List<MediaEntity>> getGenreTracks(
    String genreId, {
    int startIndex = 0,
    int limit = 100,
    SortField? sortBy,
    bool descending = false,
  }) async => _getItems(
    parentId: await _getMusicLibraryId(),
    itemTypes: const [JellyfinItemKind.audio],
    genreIds: [genreId],
    startIndex: startIndex,
    limit: limit,
    sortBy: sortBy,
    descending: descending,
  );

  /// Jellyfin's spelling of [field], with the name as the tie-break.
  static List<JellyfinSortField> _sortNames(SortField field) => switch (field) {
    SortField.name => const [JellyfinSortField.sortName],
    SortField.year => const [
      JellyfinSortField.productionYear,
      JellyfinSortField.sortName,
    ],
    SortField.dateAdded => const [
      JellyfinSortField.dateCreated,
      JellyfinSortField.sortName,
    ],
    SortField.playCount => const [
      JellyfinSortField.playCount,
      JellyfinSortField.sortName,
    ],
    SortField.lastPlayed => const [
      JellyfinSortField.datePlayed,
      JellyfinSortField.sortName,
    ],
    SortField.random => const [JellyfinSortField.random],
  };

  /// Ids in one request, at most: they go in the address, and a server
  /// refuses one longer than some eight thousand characters.
  static const idsPerRequest = 100;

  /// Ids a shuffled list is read from, at most.
  static const randomOrderCap = 1000;

  /// The order of each shuffled list being paged, by [_getItems]' key.
  final Map<String, List<String>> _randomOrders = {};

  /// Workhorse: typed `/Items` query that drives every list endpoint.
  ///
  /// [fields] is passed explicitly on every call. dart_jellyfin has no
  /// default for it — `/Items` also serves video and photo libraries, where
  /// the music fields are cost without benefit — and without them
  /// `MediaSources`, `Genres`, `ChildCount` and `AlbumPrimaryImageTag` are
  /// silently missing, and with them the info sheet, artist album counts
  /// and playlist covers. Collection lists pass the library's light set,
  /// [JellyfinItemsApi.browseFields] — genres and the child count, which a
  /// grid draws, plus date added, sort name and the cover's aspect ratio.
  /// **Tracks keep [JellyfinItemsApi.musicFields]**: a track list builds
  /// the queue, and `PlayableTrackFactory` decides direct play or
  /// transcode from the bitrate in `MediaSources`.
  ///
  /// [limit] null is no limit: the whole set. That is what an album's, a
  /// playlist's or an artist's tracks need: a default here would cut the
  /// long ones on the detail page, on Play, in a download and in a room.
  ///
  /// No total is asked for (`enableTotalRecordCount=false`): nothing reads
  /// it from a list, and the server counts the whole match set for it.
  ///
  /// [SortField.random] is not the server's `Random` per page — a fresh
  /// draw each time, so the pages of one list would repeat items and skip
  /// others. The first page fetches the shuffled ids once (no fields, no
  /// images, at most [randomOrderCap]); every page, the first included, is
  /// then a slice of them, fetched by id.
  Future<List<MediaEntity>> _getItems({
    required List<JellyfinItemKind> itemTypes,
    int startIndex = 0,
    int? limit,
    String? searchTerm,
    SortField? sortBy,
    List<JellyfinSortField> rawSort = const [],
    bool descending = false,
    bool? isFavorite,
    bool? isPlayed,
    String? parentId,
    List<String> artistIds = const [],
    List<String> genreIds = const [],
    List<JellyfinItemField> fields = JellyfinItemsApi.musicFields,
  }) async {
    Future<JellyfinQueryResult<JellyfinItem>> query({
      required List<JellyfinSortField> sort,
      required int start,
      required int? size,
      List<String> ids = const [],
      List<JellyfinItemField> fields = const [],
      bool light = false,
    }) {
      // Artists: `/Items` ignores `parentId` for `MusicArtist`, `/Artists`
      // honours it (`artists.musicArtists`, verified on 12.0 and 12.4).
      // Its ids are the `MusicArtist` items', so favourites, plays and the
      // instant mix stay the artist's — not the `Person` ids
      // `artists.list` answers. Asked by id, they come
      // from `/Items` all the same.
      if (itemTypes.contains(JellyfinItemKind.musicArtist) && ids.isEmpty) {
        return _client.artists.musicArtists(
          parentId: parentId,
          searchTerm: searchTerm,
          startIndex: start,
          limit: size,
          sortBy: sort,
          descending: descending,
          fields: fields,
          isFavorite: isFavorite,
          filters: [
            if (isPlayed == true) JellyfinItemFilter.isPlayed,
            if (isPlayed == false) JellyfinItemFilter.isUnplayed,
          ],
          genreIds: genreIds,
          enableUserData: !light,
        );
      }
      return _client.items.list(
        parentId: parentId,
        includeItemTypes: itemTypes,
        sortBy: sort,
        descending: descending,
        startIndex: start,
        limit: size,
        searchTerm: searchTerm,
        isFavorite: isFavorite,
        isPlayed: isPlayed,
        artistIds: artistIds,
        genreIds: genreIds,
        ids: ids,
        fields: fields,
        enableImages: !light,
        enableUserData: !light,
        enableTotalRecordCount: false,
      );
    }

    if (sortBy != SortField.random) {
      final page = await query(
        sort: sortBy != null ? _sortNames(sortBy) : rawSort,
        start: startIndex,
        size: limit,
        fields: fields,
      );
      return page.items.map(JellyfinMapper.fromItem).toList(growable: false);
    }

    final key = [
      itemTypes.join(','),
      parentId,
      searchTerm,
      isFavorite,
      isPlayed,
      artistIds.join(','),
      genreIds.join(','),
    ].join('|');
    var order = startIndex == 0 ? null : _randomOrders.remove(key);
    if (order == null) {
      final ids = await query(
        sort: const [JellyfinSortField.random],
        start: 0,
        size: randomOrderCap,
        light: true,
      );
      order = [for (final item in ids.items) item.id];
    }
    _randomOrders[key] = order;
    while (_randomOrders.length > 16) {
      _randomOrders.remove(_randomOrders.keys.first);
    }

    final from = startIndex.clamp(0, order.length);
    final to = limit == null
        ? order.length
        : (from + limit).clamp(from, order.length);
    final slice = order.sublist(from, to);
    if (slice.isEmpty) return const [];
    final pages = await Future.wait([
      for (var i = 0; i < slice.length; i += idsPerRequest)
        query(
          sort: const [],
          start: 0,
          size: idsPerRequest,
          ids: slice.skip(i).take(idsPerRequest).toList(),
          fields: fields,
        ),
    ]);
    final byId = {
      for (final page in pages)
        for (final item in page.items) item.id: JellyfinMapper.fromItem(item),
    };
    return [for (final id in slice) ?byId[id]];
  }

  @override
  Future<TrackDetails> fetchTrackDetails(String trackId) async {
    // `byId` takes no field selector — go through the list
    // endpoint filtered to this single id so we can still request the
    // MediaSources / People / Genres fields TrackDetails depends on.
    final page = await _client.items.list(
      ids: [trackId],
      fields: const [
        JellyfinItemField.mediaSources,
        JellyfinItemField.people,
        JellyfinItemField.genres,
      ],
      limit: 1,
    );
    if (page.items.isEmpty) return const TrackDetails();
    final entity = JellyfinMapper.fromItem(page.items.first);

    String? releaseDate = entity.releaseDate;
    String? genre = entity.genres.isNotEmpty ? entity.genres.first : null;

    if ((releaseDate == null || genre == null) && entity.albumId != null) {
      // Enrichment: the track's own details are already in hand, and an
      // album that cannot be read only leaves these two rows empty.
      MediaEntity? album;
      try {
        album = await getItem(entity.albumId!);
      } catch (_) {
        album = null;
      }
      releaseDate ??= album?.releaseDate;
      genre ??= album?.genres.isNotEmpty == true ? album!.genres.first : null;
    }

    return TrackDetails(
      container: entity.container,
      codec: entity.codec,
      bitrate: entity.bitRate,
      sampleRate: entity.sampleRate,
      bitDepth: entity.bitDepth,
      channels: entity.channels,
      fileSize: entity.size,
      artist: entity.artistNames.isNotEmpty
          ? entity.artistNames.join(', ')
          : entity.artist,
      albumArtist: entity.artist,
      album: entity.album,
      genre: genre,
      year: entity.productionYear,
      releaseDate: releaseDate,
      composer: entity.composer,
      trackNumber: entity.indexNumber,
      discNumber: entity.parentIndexNumber,
    );
  }

  @override
  Future<MediaEntity?> getItem(String itemId) async {
    // `byId` answers null for a 404 and throws for everything else.
    final item = await _client.items.byId(itemId: itemId);
    if (item == null) return null;
    final entity = JellyfinMapper.fromItem(item);
    if (entity.type == MediaItemType.playlist) {
      return _enrichPlaylistComposite(entity);
    }
    return entity;
  }

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) => _getItems(
    itemTypes: const [JellyfinItemKind.audio],
    parentId: albumId,
    rawSort: const [
      JellyfinSortField.parentIndexNumber,
      JellyfinSortField.indexNumber,
      JellyfinSortField.sortName,
    ],
  );

  /// Scoped to the music library in use, like every list: an artist id
  /// is the same in every library, and `/Items` with `parentId` (recursive)
  /// narrows albums and tracks to one (dart_jellyfin's `items.list`).
  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async => _getItems(
    parentId: await _getMusicLibraryId(),
    itemTypes: const [JellyfinItemKind.musicAlbum],
    artistIds: [artistId],
    startIndex: startIndex,
    limit: limit,
    sortBy: sortBy ?? SortField.year,
    descending: descending,
    fields: JellyfinItemsApi.browseFields,
  );

  /// Scoped to the music library in use, as [getArtistAlbums].
  @override
  Future<List<MediaEntity>> getArtistTracks(String artistId) async => _getItems(
    parentId: await _getMusicLibraryId(),
    itemTypes: const [JellyfinItemKind.audio],
    artistIds: [artistId],
    sortBy: SortField.name,
  );

  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async => _getItems(
    parentId: await _getMusicLibraryId(),
    itemTypes: const [JellyfinItemKind.musicAlbum],
    genreIds: [genreId],
    startIndex: startIndex,
    limit: limit,
    sortBy: sortBy ?? SortField.year,
    descending: descending,
    fields: JellyfinItemsApi.browseFields,
  );

  /// `/Playlists/{id}/Items`: the playlist's order, and each entry's own
  /// `PlaylistItemId` — what a removal or a move names, so neither has to
  /// read the playlist again. `/Items?parentId=` carries no entry ids.
  /// Every entry (no limit), with the music fields the queue reads; a
  /// playlist that is gone (404) has none.
  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) async {
    final JellyfinQueryResult<JellyfinItem> page;
    try {
      page = await _client.playlists.items(
        playlistId: playlistId,
        fields: JellyfinItemsApi.musicFields,
      );
    } on JellyfinException catch (e) {
      if (e.type == JellyfinErrorType.notFound) return const [];
      rethrow;
    }
    return page.items
        .map(JellyfinMapper.fromItem)
        .where((e) => e.type == MediaItemType.song)
        .toList(growable: false);
  }

  @override
  Future<MediaEntity> createPlaylist(
    String name, {
    List<String>? itemIds,
  }) async {
    final playlist = await _client.playlists.create(
      name: name,
      itemIds: itemIds ?? const [],
    );
    // The sub-API returns a minimal JellyfinItem with `id` populated.
    return MediaEntity(
      id: playlist.id,
      name: name,
      type: MediaItemType.playlist,
    );
  }

  @override
  Future<void> addToPlaylist(String playlistId, List<String> itemIds) =>
      sendInGroups(
        itemIds,
        (group) =>
            _client.playlists.addItems(playlistId: playlistId, itemIds: group),
      );

  /// Jellyfin's DELETE names entries (`PlaylistItemId`), never the item.
  /// Entries listed by [getPlaylistTracks] carry it; an entity without one
  /// is resolved here — every entry of that item. A failure throws: the
  /// caller rolls its optimistic removal back.
  @override
  Future<void> removeFromPlaylist(
    String playlistId,
    List<MediaEntity> entries,
  ) async {
    if (entries.isEmpty) return;
    // MediaEntity keeps the entry id as a plain string; this is where it
    // goes back to being one.
    final entryIds = <JellyfinPlaylistEntryId>[
      for (final e in entries)
        if (e.playlistItemId case final id?) JellyfinPlaylistEntryId(id),
    ];
    final byItem = {
      for (final e in entries)
        if (e.playlistItemId == null) e.id,
    };
    if (byItem.isNotEmpty) {
      final listed = await _client.playlists.items(playlistId: playlistId);
      for (final e in listed.items) {
        if (!byItem.contains(e.id)) continue;
        final entryId = e.playlistItemId;
        if (entryId != null) entryIds.add(entryId);
      }
    }
    await sendInGroups(
      entryIds,
      (group) => _client.playlists.removeItems(
        playlistId: playlistId,
        entryIds: group,
      ),
    );
  }

  /// The server's own instant mix, one request: `/Songs|Albums|Artists|
  /// Playlists/{id}/InstantMix`, and `/Items/{genreId}/InstantMix` for a
  /// genre (dart_jellyfin marks the `/MusicGenres` variants obsolete in
  /// Jellyfin 12 and points at `fromItem`). `fields` is passed: without it
  /// the mix comes back without `MediaSources` / `Genres`, like every list.
  @override
  Future<List<MediaEntity>> getRadio(MediaEntity seed, {int limit = 50}) async {
    const fields = JellyfinItemsApi.musicFields;
    final mix = _client.instantMix;
    final page = await switch (seed.type) {
      MediaItemType.song => mix.fromSong(
        songId: seed.id,
        limit: limit,
        fields: fields,
      ),
      MediaItemType.album => mix.fromAlbum(
        albumId: seed.id,
        limit: limit,
        fields: fields,
      ),
      MediaItemType.artist => mix.fromArtist(
        artistId: seed.id,
        limit: limit,
        fields: fields,
      ),
      MediaItemType.playlist => mix.fromPlaylist(
        playlistId: seed.id,
        limit: limit,
        fields: fields,
      ),
      MediaItemType.genre => mix.fromItem(
        itemId: seed.id,
        limit: limit,
        fields: fields,
      ),
      _ => null,
    };
    if (page == null) return const [];
    return page.items
        .map(JellyfinMapper.fromItem)
        .where((e) => e.type == MediaItemType.song)
        .toList(growable: false);
  }

  /// Jellyfin moves an entry to an index. With [entry] as listed by
  /// [getPlaylistTracks] (it carries its `PlaylistItemId`) that is one
  /// request; an entity without one costs a read of the playlist first.
  @override
  Future<void> movePlaylistItem(
    String playlistId,
    MediaEntity entry,
    int newIndex, {
    MediaEntity? after,
  }) async {
    var entryId = switch (entry.playlistItemId) {
      final String id => JellyfinPlaylistEntryId(id),
      null => null,
    };
    if (entryId == null) {
      final listed = await _client.playlists.items(playlistId: playlistId);
      final found = listed.items.where((e) => e.id == entry.id).firstOrNull;
      entryId = found?.playlistItemId;
      if (entryId == null) return;
    }
    await _client.playlists.moveItem(
      playlistId: playlistId,
      playlistItemId: entryId,
      newIndex: newIndex,
    );
  }

  @override
  Future<void> deletePlaylist(String playlistId) =>
      _client.playlists.delete(playlistId: playlistId);

  @override
  Future<void> renamePlaylist(String playlistId, String newName) =>
      _client.playlists.rename(playlistId: playlistId, name: newName);

  /// Artists, albums and songs of the music library in use; playlists
  /// live outside any library.
  @override
  Future<SearchResults> search(String query) async {
    final music = await _getMusicLibraryId();
    Future<List<MediaEntity>> kind(
      JellyfinItemKind type,
      List<JellyfinItemField> fields,
    ) => _getItems(
      itemTypes: [type],
      parentId: type == JellyfinItemKind.playlist ? null : music,
      searchTerm: query,
      limit: 10,
      fields: fields,
    );
    final (artists, albums, playlists, songs) = await (
      kind(JellyfinItemKind.musicArtist, JellyfinItemsApi.browseFields),
      kind(JellyfinItemKind.musicAlbum, JellyfinItemsApi.browseFields),
      kind(JellyfinItemKind.playlist, JellyfinItemsApi.browseFields),
      kind(JellyfinItemKind.audio, JellyfinItemsApi.musicFields),
    ).wait;
    return SearchResults(
      songs: songs,
      albums: albums,
      artists: artists,
      playlists: playlists,
    );
  }

  @override
  Future<void> toggleFavorite(String itemId, bool isFavorite) =>
      _client.userData.setFavorite(itemId: itemId, isFavorite: isFavorite);

  @override
  Future<Uint8List?> fetchLargeArtwork(String itemId, {String? version}) =>
      _cover(itemId, version, largeArtworkSize, largeArtworkQuality);

  @override
  Future<Uint8List?> fetchArtworkBytes(
    String itemId, {
    String? albumId,
    String? version,
  }) async {
    final own = await _cover(
      itemId,
      version,
      artworkCacheSize,
      artworkJpegQuality,
    );
    if (own != null) return own;

    // Fallback to album cover when the item itself produced nothing —
    // covers the common case of an audio track with no per-track artwork
    // but a populated album Primary image. See the matching comment in
    // PlexMusicService.fetchArtworkBytes for why the recursion stays
    // inside this method instead of routing through `getOrFetch`.
    if (albumId != null && albumId != itemId) {
      return fetchArtworkBytes(albumId);
    }
    return null;
  }

  /// [itemId]'s own cover, fitted in [size]; null when it has none.
  Future<Uint8List?> _cover(
    String itemId,
    String? version,
    int size,
    int quality,
  ) async {
    if (_client.baseUrl == null) return null;
    // `images.fetch` reads `/Items/<id>/Images/Primary` fitted into the
    // cache's box. Only a 404 or a 410 says "no artwork" (`null`, memoised
    // in the negative cache). Anything else, a refused sign-in included,
    // raises `ArtworkTransientException`: it says nothing of the cover, and a
    // retry on a later render can succeed.
    //
    // `quality` and `format` make the server send what the cache stores (a
    // JPEG). Without them Jellyfin answers in the source's own
    // format at its default quality (PNGs with alpha among them), several
    // times as large, and `preScaledArtwork` stores what comes. The image tag
    // (`SingleArtworkRef.version`) makes the URL change when the picture
    // does, so no cache between us and the server can answer the old one.
    Uint8List? primaryBytes;
    try {
      final data = await _client.images.fetch(
        itemId: itemId,
        tag: version,
        maxWidth: size,
        maxHeight: size,
        quality: quality,
        format: JellyfinImagesApi.formatJpg,
      );
      if (data != null && data.isNotEmpty) primaryBytes = data;
    } on JellyfinException catch (e) {
      final status = e.statusCode ?? 0;
      // Not there: the album fallback below tries.
      if (!saysNoArtwork(status)) {
        throw ArtworkTransientException(
          'Jellyfin Primary fetch failed for $itemId (status=$status)',
          e,
        );
      }
    }

    return primaryBytes;
  }

  /// The play sessions whose stream URL asked for a transcode, for the
  /// reports to say so. They outlive a stop: the queue can go back to one.
  final Set<String> _transcodedSessions = {};

  /// A session is made for every track of a queue, so the bound is well past
  /// the length of one.
  static const _transcodedSessionsMax = 10000;

  void _rememberTranscode(String session) {
    _transcodedSessions.add(session);
    if (_transcodedSessions.length > _transcodedSessionsMax) {
      _transcodedSessions.remove(_transcodedSessions.first);
    }
  }

  JellyfinPlayMethod _playMethod(String? session) =>
      _transcodedSessions.contains(session)
      ? JellyfinPlayMethod.transcode
      : JellyfinPlayMethod.directPlay;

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

    final timestamp =
        playSessionId ?? DateTime.now().millisecondsSinceEpoch.toString();

    if (maxStreamingBitrate != null && maxStreamingBitrate > 0) {
      final codec = audioCodec ?? 'aac';
      _rememberTranscode(timestamp);

      // HLS transcoding: supports random-access seeking across the entire
      // track via segmented delivery, unlike the progressive /stream
      // endpoint. dart_jellyfin names the parameters the route reads (it
      // has no `container`: the segments' is `segmentContainer`) and signs
      // with the auth header's device id, which the session is filed under.
      return _client.hls.audioVariantUrl(
        itemId: itemId,
        maxStreamingBitrate: maxStreamingBitrate,
        audioBitRate: maxStreamingBitrate,
        audioCodec: codec,
        playSessionId: timestamp,
        segmentContainer: 'ts',
        segmentLength: 6,
        minSegments: 1,
        enableAutoStreamCopy: false,
        breakOnNonKeyFrames: true,
        context: 'Audio',
      );
    } else {
      // Original quality: the file as it is.
      _transcodedSessions.remove(timestamp);
      return _client.audio
          .directStreamUrl(itemId: itemId, playSessionId: timestamp)
          .$1;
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

    // Whoever downloads opens it by itself.
    await _addresses?.inUse();
    final timestamp = DateTime.now().millisecondsSinceEpoch.toString();

    if (maxStreamingBitrate != null && maxStreamingBitrate > 0) {
      final codec = audioCodec ?? 'aac';
      // AAC goes in an M4A container: a seekable file with a known
      // extension, which raw ADTS is not. A progressive transcode reads
      // `audioBitRate`, not `maxStreamingBitrate` (verified on 12.2).
      final container = codec.toLowerCase() == 'aac' ? 'm4a' : codec;
      return _client.audio.transcodedStreamUrl(
        itemId: itemId,
        audioCodec: codec,
        container: container,
        audioBitRate: maxStreamingBitrate,
        playSessionId: timestamp,
      );
    } else {
      // Direct original quality — extension unknown here, caller uses
      // track metadata.
      final (url, _) = _client.audio.directStreamUrl(
        itemId: itemId,
        playSessionId: timestamp,
      );
      return (url, '');
    }
  }

  @override
  Future<String?> getLyrics(String itemId) async {
    try {
      // dart_jellyfin writes the LRC itself — word-level ELRC cues
      // included, each slice running to the next cue so the spaces between
      // words survive (see `JellyfinLyricLine.toLrcLine`).
      final lyrics = await _client.audio.lyrics(itemId: itemId);
      if (lyrics == null || lyrics.lines.isEmpty) return null;
      final lrc = lyrics.toLrc(enhanced: true).trim();
      return lrc.isEmpty ? null : lrc;
    } catch (e, s) {
      // A server that did not answer is not "no lyrics": rethrown, the player marks
      // the track `detailsFailed` and asks again (a 404 stays null).
      if (isNetworkFailure(e) || isServerError(e) || isRequestCancelled(e)) {
        rethrow;
      }
      ErrorReporter.report(e, s, source: 'jellyfin-lyrics');
      return null;
    }
  }

  @override
  Future<void> reportPlaybackStart(
    String itemId, {
    String? playSessionId,
    Duration? duration,
  }) async {
    if (!_client.isAuthenticated) return;
    // The start is what Jellyfin counts for a song.
    await _reports.begin(itemId, _reportStart(itemId, playSessionId));
  }

  final PlayReports _reports = PlayReports();

  @override
  Future<bool> heardOf(String itemId) => _reports.heardOf(itemId);

  @override
  Future<MediaEntity?> itemNow(String itemId) => getItem(itemId);

  @override
  bool get datesLatePlays => true;

  @override
  Future<void> countPlay(String itemId, DateTime startedAt) =>
      _client.userData.markPlayed(itemId: itemId, datePlayed: startedAt);

  Future<bool> _reportStart(String itemId, String? playSessionId) async {
    try {
      await _client.playback.start(
        itemId: itemId,
        playSessionId: playSessionId,
        method: _playMethod(playSessionId),
      );
      return true;
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'jellyfin',
        key: 'playback-start',
        context: 'reporting playback start',
      );
      return false;
    }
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
    try {
      await _client.playback.progress(
        itemId: itemId,
        position: position,
        isPaused: isPaused,
        volumeLevel: volume,
        playSessionId: playSessionId,
        method: _playMethod(playSessionId),
      );
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'jellyfin',
        key: 'playback-progress',
        context: 'reporting playback progress',
      );
    }
  }

  @override
  Future<void> reportPlaybackStopped(
    String itemId, {
    required Duration position,
    String? playSessionId,
    Duration? duration,
  }) async {
    if (!_client.isAuthenticated) return;
    try {
      await _client.playback.stopped(
        itemId: itemId,
        position: position,
        playSessionId: playSessionId,
      );
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'jellyfin',
        key: 'playback-stop',
        context: 'reporting playback stop',
      );
    }
  }
}
