import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/domain/m3u.dart';
import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/composite_tag_codec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/track_details.dart';
import 'package:flumael/infrastructure/servers/shared/database/id_groups.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/db_radio.dart';
import 'package:flumael/infrastructure/servers/shared/db_sorts.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/folder_images.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_options.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/metadata_extractor.dart';
import 'package:flumael/infrastructure/servers/shared/play_counter.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// Escape character for every LIKE pattern built from user input.
const _likeEscape = r'\';

/// `%term%`, with `%`, `_` and the escape character in [term] escaped, so
/// what the user typed matches literally: a search for "100%" or "a_b" must
/// not match "100 anything" and "aXb". Use with `escapeChar: _likeEscape`
/// (or `ESCAPE '\'` in raw SQL).
String likeContains(String term) => '%${escapeLike(term)}%';

/// [likeContains] for a column of [nameKey]s.
String keyContains(String term) => likeContains(nameKey(term));

/// [term] with the LIKE wildcards escaped (see [likeContains]).
String escapeLike(String term) => term
    .replaceAll(_likeEscape, '$_likeEscape$_likeEscape')
    .replaceAll('%', '$_likeEscape%')
    .replaceAll('_', '${_likeEscape}_');

/// Abstract base for music services backed by a local Drift database.
///
/// Provides all shared DB query logic (songs, albums, artists, genres,
/// favorites, playlists, search, playback reporting, artwork) plus
/// entity mappers and favorites helpers. The orders are in [DbSorts], the
/// radio in [DbRadio], the play counts in [PlayCounter].
///
/// Subclasses only override the I/O layer: stream URLs, metadata extraction,
/// artwork extraction, indexing, and identity.
abstract class DbMusicService
    implements MusicService, IndexedLibrary, LetteredLibrary, TrackPaths {
  @protected
  final LocalMusicDatabase db;
  @protected
  final String serverId;
  @protected
  final LocalIndexingNotifier indexingNotifier;
  @protected
  IndexingOptions indexingOptions;

  IndexingService? _indexingService;

  late final DbSorts _sorts = DbSorts(db, serverId);
  late final PlayCounter _playCounter = PlayCounter(db, serverId);

  DbMusicService({
    required this.db,
    required this.serverId,
    required this.indexingNotifier,
    this.indexingOptions = const IndexingOptions(),
  });

  // ── Library picker support ────────────────────────────────────────────
  //
  // DB-backed sources (local folder, samba share) have exactly one
  // logical "library" — the indexed folder tree. There's nothing for
  // the user to pick, so we return an empty list and ignore any
  // incoming library id. The login/edit UI checks `isNotEmpty` before
  // showing the picker, so no dialog is opened for these types.

  @override
  Future<List<MusicLibrary>> fetchLibraries() async => const [];

  static const _trackSorts = {
    SortField.name,
    SortField.year,
    SortField.dateAdded,
    SortField.playCount,
    SortField.lastPlayed,
    SortField.random,
  };

  /// What an indexed library can do. Every order of albums and artists
  /// that needs plays is an aggregate over their tracks' play counts (the
  /// only place a play is recorded here); artists have no year and no date
  /// of their own, playlists no play state.
  static const indexedCapabilities = ServiceCapabilities(
    playlistReorder: true,
    radio: true,
    indexed: true,
    sorts: _allSorts,
  );

  /// The same, where the files are on this device already.
  static const deviceCapabilities = ServiceCapabilities(
    playlistReorder: true,
    radio: true,
    indexed: true,
    downloads: false,
    sorts: _allSorts,
  );

  static const _allSorts = {
    SortScope.albums: _trackSorts,
    SortScope.artists: {
      SortField.name,
      SortField.playCount,
      SortField.lastPlayed,
      SortField.random,
    },
    SortScope.songs: _trackSorts,
    SortScope.playlists: {
      SortField.name,
      SortField.dateAdded,
      SortField.random,
    },
    SortScope.artistAlbums: _trackSorts,
    SortScope.genreAlbums: _trackSorts,
    SortScope.genreTracks: _trackSorts,
  };

  @override
  ServiceCapabilities get capabilities => indexedCapabilities;

  @override
  void setLibraryId(String? libraryId) {}

  // ═══════════════════════════════════════════════════════════════════════════
  // Abstract — subclasses must provide
  // ═══════════════════════════════════════════════════════════════════════════

  /// Extract metadata from the audio file backing [track].
  /// Local reads from disk; Samba reads over SMB.
  @protected
  Future<AudioMetadata> extractMetadata(LocalTrack track);

  /// The cover in the audio file backing [track], or null when it has none.
  @protected
  Future<Uint8List?> readEmbeddedArtwork(LocalTrack track);

  /// The image at [path], in a folder of the library; null when it cannot be
  /// read. Both throw an `ArtworkTransientException` when it is only for now.
  @protected
  Future<Uint8List?> readImage(String path);

  /// The cover of [track]: the front cover in its folder and the one in the
  /// file, in the order the library's options say, and last any other image of
  /// the folder.
  @visibleForTesting
  Future<Uint8List?> extractArtworkBytes(LocalTrack track) async {
    final path = track.folderImagePath;
    if (path == null) return readEmbeddedArtwork(track);
    if (indexingOptions.preferFolderImages && FolderImages.isFront(path)) {
      return await _image(path) ?? await readEmbeddedArtwork(track);
    }
    return await readEmbeddedArtwork(track) ?? await _image(path);
  }

  Future<Uint8List?> _image(String path) async {
    final bytes = await readImage(path);
    return bytes == null || bytes.isEmpty ? null : bytes;
  }

  /// Whether the next walk is the first to see the whole library.
  @protected
  bool get firstTime => !indexingNotifier.everIndexed(serverId);

  /// Create the concrete indexing service for this backend.
  @protected
  IndexingService createIndexingService();

  // ═══════════════════════════════════════════════════════════════════════════
  // Indexing
  // ═══════════════════════════════════════════════════════════════════════════

  @override
  void updateIndexingOptions(IndexingOptions options) =>
      indexingOptions = options;

  /// The run in progress, and whether it is one nobody asked for.
  Future<void>? _run;
  bool _quietRun = false;
  bool _retired = false;

  @override
  Future<void> startIndexing({
    bool force = false,
    bool override = false,
  }) async {
    if (_retired) return;
    final indexed = await _isIndexed();
    if (!force && indexed) return;
    if (_run case final run?) {
      if (!_quietRun) return run;
      // Asked for now: from the start, where it can be seen.
      _stopRun();
      await run;
      if (_run case final other?) return other;
    }
    if (_retired) return;
    indexingNotifier.startIndexing(serverId, first: !indexed);
    await _index(override: override);
  }

  @override
  Future<void> lookForChanges() async {
    if (_run case final run?) return run;
    if (_retired) return;
    await _index(quiet: true);
  }

  Future<void> _index({bool override = false, bool quiet = false}) {
    // A new one each time: what a walk found is of that walk.
    final service = _indexingService = createIndexingService();
    _quietRun = quiet;
    return _run = indexingNotifier
        .inTurn(serverId, () async {
          // Stopped while it waited for the one before it.
          if (!identical(_indexingService, service)) return;
          await service.startIndexing(
            force: true,
            override: override,
            quiet: quiet,
          );
        })
        .whenComplete(() => _run = null);
  }

  void _stopRun() {
    _indexingService?.cancel();
    _indexingService = null;
  }

  Future<bool> _isIndexed() async =>
      await (db.select(db.localTracks)
            ..where((t) => t.serverId.equals(serverId))
            ..limit(1))
          .getSingleOrNull() !=
      null;

  @protected
  void onIndexingProgress({
    required int scanned,
    required int total,
    String? currentFile,
  }) => indexingNotifier.updateProgress(
    scanned: scanned,
    total: total,
    currentFile: currentFile,
  );

  /// A quiet run has something to read: from here it is seen.
  @protected
  void onIndexingFound() => indexingNotifier.startIndexing(serverId);

  @protected
  void onIndexingDone(IndexingOutcome outcome) =>
      indexingNotifier.finishIndexing(serverId, outcome);

  @override
  void cancelIndexing() {
    _stopRun();
    indexingNotifier.cancelIndexing();
  }

  @override
  bool retire() {
    _retired = true;
    if (_run == null) return false;
    cancelIndexing();
    return true;
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Entity mappers
  // ═══════════════════════════════════════════════════════════════════════════

  @protected
  MediaEntity trackToEntity(
    LocalTrack t, {
    required bool isFavorite,
    List<String> genres = const [],
  }) {
    return MediaEntity(
      id: t.id,
      name: t.title,
      type: MediaItemType.song,
      artist: t.artistName,
      album: t.albumName,
      albumId: t.albumId,
      artistId: t.artistId,
      indexNumber: t.trackNumber,
      parentIndexNumber: t.discNumber,
      productionYear: t.year,
      releaseDate: t.releaseDate,
      composer: t.composer,
      genres: genres,
      durationTicks: t.durationMs != null ? t.durationMs! * 10000 : null,
      isFavorite: isFavorite,
      size: t.fileSize,
      codec: t.codec,
      container: t.container,
      sampleRate: t.sampleRate,
      bitDepth: t.bitDepth,
      channels: t.channels,
      bitRate: t.bitrate,
      playCount: t.playCount,
      lastPlayedAt: t.lastPlayedAt,
    );
  }

  @protected
  MediaEntity albumToEntity(
    LocalAlbum a, {
    required bool isFavorite,
    List<String> genres = const [],
    String? releaseDate,
  }) {
    return MediaEntity(
      id: a.id,
      name: a.name,
      type: MediaItemType.album,
      artist: a.artistName,
      artistId: a.artistId,
      productionYear: a.year,
      releaseDate: releaseDate,
      isFavorite: isFavorite,
      childCount: a.trackCount,
      genres: genres,
    );
  }

  /// Fetches genre names for an album, from its tracks to their genres.
  /// Every table of the join is scoped to [serverId] (composite PKs).
  Future<List<String>> _albumGenres(String albumId) async {
    // CROSS JOIN fixes the order: the album's few tracks, then their links.
    final rows = await db
        .customSelect(
          'SELECT DISTINCT g.name FROM local_tracks t '
          'CROSS JOIN local_track_genres tg '
          'ON tg.track_id = t.id AND tg.server_id = t.server_id '
          'CROSS JOIN local_genres g '
          'ON g.id = tg.genre_id AND g.server_id = tg.server_id '
          'WHERE t.server_id = ? AND t.album_id = ? '
          'ORDER BY g.name',
          variables: [
            Variable.withString(serverId),
            Variable.withString(albumId),
          ],
          readsFrom: {db.localTracks, db.localTrackGenres, db.localGenres},
        )
        .get();
    return [for (final row in rows) row.read<String>('name')];
  }

  @protected
  MediaEntity artistToEntity(LocalArtist a, {required bool isFavorite}) {
    return MediaEntity(
      id: a.id,
      name: a.name,
      type: MediaItemType.artist,
      isFavorite: isFavorite,
      childCount: a.albumCount,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Query helpers
  // ═══════════════════════════════════════════════════════════════════════════

  @protected
  Future<int> countTable<T extends Table>(TableInfo<T, dynamic> table) async {
    final expr = countAll();
    final q = db.selectOnly(table)
      ..addColumns([expr])
      ..where((table as dynamic).serverId.equals(serverId) as Expression<bool>);
    final row = await q.getSingle();
    return row.read(expr) ?? 0;
  }

  /// Where [itemId]'s file is: a path on disk (local folders) or on the
  /// share (SMB). A listening room serves the file from it.
  Future<String> trackFilePath(String itemId) async =>
      (await getTrackOrThrow(itemId)).filePath;

  @override
  Future<OriginalTrackFile> originalFile(String itemId);

  /// Fetch the track row or throw if not found. Always scoped to
  /// [serverId] — the composite PK `{id, serverId}` lets two servers share
  /// an id, so an `id`-only query may return the wrong server's row.
  @protected
  Future<LocalTrack> getTrackOrThrow(String itemId) async {
    final track = await findTrack(itemId);
    if (track == null) throw TrackGone(itemId);
    return track;
  }

  /// This server's row for [itemId], or null when it has none.
  @protected
  Future<LocalTrack?> findTrack(String itemId) =>
      (db.select(db.localTracks)
            ..where((t) => t.id.equals(itemId) & t.serverId.equals(serverId)))
          .getSingleOrNull();

  @protected
  Future<LocalTrack?> findTrackFor(String itemId) async {
    final track = await findTrack(itemId);
    if (track != null) return track;

    final albumTrack =
        await (db.select(db.localTracks)
              ..where(
                (t) => t.albumId.equals(itemId) & t.serverId.equals(serverId),
              )
              ..limit(1))
            .getSingleOrNull();
    if (albumTrack != null) return albumTrack;

    final artistTrack =
        await (db.select(db.localTracks)
              ..where(
                (t) => t.artistId.equals(itemId) & t.serverId.equals(serverId),
              )
              // One with an image of the artist, where there is any.
              ..orderBy([(t) => OrderingTerm.desc(t.artistFolderImagePath)])
              ..limit(1))
            .getSingleOrNull();
    return artistTrack;
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Favorites helpers
  // ═══════════════════════════════════════════════════════════════════════════

  @protected
  Future<bool> isFavorite(String itemId) async {
    final row =
        await (db.select(db.localFavorites)..where(
              (f) => f.itemId.equals(itemId) & f.serverId.equals(serverId),
            ))
            .getSingleOrNull();
    return row != null;
  }

  @protected
  Future<Set<String>> favoritesSetForIds(List<String> ids) async {
    final f = db.localFavorites;
    return {
      for (final some in idGroups(ids))
        for (final row
            in await (db.select(f)..where(
                  (f) => f.serverId.equals(serverId) & f.itemId.isIn(some),
                ))
                .get())
          row.itemId,
    };
  }

  /// Genre names for a batch of tracks, keyed by track id.
  ///
  /// One indexed query for the whole page rather than one per track —
  /// the same batching shape as [favoritesSetForIds], and for the same
  /// reason: a track listing is a hot path and N+1 here would show up
  /// immediately on a 50k-item library.
  @protected
  Future<Map<String, List<String>>> genresForTrackIds(List<String> ids) async {
    final out = <String, List<String>>{};
    for (final some in idGroups(ids)) {
      await _addGenres(out, some);
    }
    return out;
  }

  /// How [path], a file of this library, is written in a playlist's file.
  @protected
  String exportedPath(String path) => path;

  @override
  Future<Map<String, String>> pathsOf(Iterable<String> trackIds) async {
    final t = db.localTracks;
    return {
      for (final ids in idGroups(trackIds))
        for (final row
            in await (db.selectOnly(t)
                  ..addColumns([t.id, t.filePath])
                  ..where(t.serverId.equals(serverId) & t.id.isIn(ids)))
                .get())
          row.read(t.id)!: exportedPath(row.read(t.filePath)!),
    };
  }

  @override
  Future<List<MediaEntity>> filedNow(List<MediaEntity> tracks) async {
    final t = db.localTracks;
    final now = {
      for (final ids in idGroups(tracks.map((e) => e.id)))
        for (final row
            in await (db.selectOnly(t)
                  ..addColumns([t.id, t.artistId, t.albumId])
                  ..where(t.serverId.equals(serverId) & t.id.isIn(ids)))
                .get())
          row.read(t.id)!: (row.read(t.artistId), row.read(t.albumId)),
    };
    return [
      for (final e in tracks)
        switch (now[e.id]) {
          (final artist?, final album?)
              when artist != e.artistId || album != e.albumId =>
            e.copyWith(artistId: artist, albumId: album),
          _ => e,
        },
    ];
  }

  Future<void> _addGenres(
    Map<String, List<String>> out,
    List<String> ids,
  ) async {
    final query =
        db.selectOnly(db.localTrackGenres).join([
            innerJoin(
              db.localGenres,
              db.localGenres.id.equalsExp(db.localTrackGenres.genreId) &
                  db.localGenres.serverId.equalsExp(
                    db.localTrackGenres.serverId,
                  ),
            ),
          ])
          ..where(
            db.localTrackGenres.serverId.equals(serverId) &
                db.localTrackGenres.trackId.isIn(ids),
          )
          ..addColumns([db.localTrackGenres.trackId, db.localGenres.name])
          ..orderBy([OrderingTerm(expression: db.localTrackGenres.genreId)]);

    for (final row in await query.get()) {
      final trackId = row.read(db.localTrackGenres.trackId);
      final name = row.read(db.localGenres.name);
      if (trackId == null || name == null || name.isEmpty) continue;
      (out[trackId] ??= <String>[]).add(name);
    }
  }

  @protected
  Future<List<MediaEntity>> withFavoritesForTracks(
    List<LocalTrack> rows,
  ) async {
    if (rows.isEmpty) return [];
    final ids = rows.map((t) => t.id).toList();
    // Genres travel with the track because the listening log denormalises
    // them at play time — without this, genre affinity (and therefore the
    // per-genre mixes) would be dead on the SMB and Local backends while
    // working fine on Plex/Jellyfin.
    final (favIds, genresById) = await (
      favoritesSetForIds(ids),
      genresForTrackIds(ids),
    ).wait;
    return rows
        .map(
          (t) => trackToEntity(
            t,
            isFavorite: favIds.contains(t.id),
            genres: genresById[t.id] ?? const [],
          ),
        )
        .toList();
  }

  @protected
  Future<List<MediaEntity>> withFavoritesForAlbums(
    List<LocalAlbum> rows,
  ) async {
    if (rows.isEmpty) return [];
    final ids = rows.map((a) => a.id).toList();
    final favIds = await favoritesSetForIds(ids);
    return rows
        .map((a) => albumToEntity(a, isFavorite: favIds.contains(a.id)))
        .toList();
  }

  @protected
  Future<String> resolveItemType(String itemId) async {
    final track = await findTrack(itemId);
    if (track != null) return 'song';

    final album =
        await (db.select(db.localAlbums)
              ..where((a) => a.id.equals(itemId) & a.serverId.equals(serverId)))
            .getSingleOrNull();
    if (album != null) return 'album';

    final artist =
        await (db.select(db.localArtists)
              ..where((a) => a.id.equals(itemId) & a.serverId.equals(serverId)))
            .getSingleOrNull();
    if (artist != null) return 'artist';

    return 'song';
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Counts
  // ═══════════════════════════════════════════════════════════════════════════

  /// The three counts in one query.
  @override
  Future<LibraryCounts> getCounts() async {
    final row = await db
        .customSelect(
          'SELECT '
          '(SELECT COUNT(*) FROM local_albums WHERE server_id = ?1) AS albums, '
          '(SELECT COUNT(*) FROM local_artists WHERE server_id = ?1) AS artists, '
          '(SELECT COUNT(*) FROM local_tracks WHERE server_id = ?1) AS songs',
          variables: [Variable.withString(serverId)],
          readsFrom: {db.localAlbums, db.localArtists, db.localTracks},
        )
        .getSingle();
    return LibraryCounts(
      albums: row.read<int>('albums'),
      artists: row.read<int>('artists'),
      songs: row.read<int>('songs'),
    );
  }

  @override
  Future<int> getSongsCount() => countTable(db.localTracks);

  @override
  Future<int> getAlbumsCount() => countTable(db.localAlbums);

  @override
  Future<int> getArtistsCount() => countTable(db.localArtists);

  @override
  Future<int> getGenresCount() => countTable(db.localGenres);

  @override
  Future<int> getPlaylistsCount() => countTable(db.localPlaylists);

  // ═══════════════════════════════════════════════════════════════════════════
  // Songs
  // ═══════════════════════════════════════════════════════════════════════════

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
    final query = db.select(db.localTracks).join([
      if (isFavorite)
        innerJoin(
          db.localFavorites,
          db.localFavorites.itemId.equalsExp(db.localTracks.id) &
              db.localFavorites.serverId.equals(serverId) &
              db.localFavorites.itemType.equals('song'),
        )
      else
        leftOuterJoin(
          db.localFavorites,
          db.localFavorites.itemId.equalsExp(db.localTracks.id) &
              db.localFavorites.serverId.equals(serverId),
        ),
    ]);

    query.where(db.localTracks.serverId.equals(serverId));

    switch (played) {
      case PlayedFilter.any:
        break;
      case PlayedFilter.played:
        query.where(db.localTracks.playCount.isBiggerThanValue(0));
      case PlayedFilter.unplayed:
        query.where(
          db.localTracks.playCount.equals(0) |
              db.localTracks.playCount.isNull(),
        );
    }

    if (searchTerm != null && searchTerm.isNotEmpty) {
      final term = keyContains(searchTerm);
      query.where(
        db.localTracks.titleKey.like(term, escapeChar: _likeEscape) |
            db.localTracks.namesKey.like(term, escapeChar: _likeEscape),
      );
    }

    query.orderBy([
      _sorts.tracks(
        sortBy,
        descending,
        list: DbSorts.listKey('songs', [searchTerm, isFavorite, played]),
        startIndex: startIndex,
      ),
    ]);
    query.limit(limit, offset: startIndex);

    final rows = await query.get();
    final tracks = rows.map((r) => r.readTable(db.localTracks)).toList();
    final genresById = await genresForTrackIds(
      tracks.map((t) => t.id).toList(),
    );
    return [
      for (var i = 0; i < rows.length; i++)
        trackToEntity(
          tracks[i],
          isFavorite: rows[i].readTableOrNull(db.localFavorites) != null,
          genres: genresById[tracks[i].id] ?? const [],
        ),
    ];
  }

  @override
  Future<List<LetterRun>> songLetters() async {
    // In the list's own order, where names with the same first character
    // stand together.
    final rows = await db
        .customSelect(
          'SELECT SUBSTR(title_key, 1, 1) AS first, COUNT(*) AS n '
          'FROM local_tracks WHERE server_id = ?1 '
          'GROUP BY SUBSTR(title_key, 1, 1) '
          'ORDER BY SUBSTR(title_key, 1, 1)',
          variables: [Variable.withString(serverId)],
          readsFrom: {db.localTracks},
        )
        .get();
    return letterRuns([
      for (final row in rows) (row.read<String>('first'), row.read<int>('n')),
    ]);
  }

  /// "Played" for an album or an artist: any of its tracks on this server
  /// has a play count.
  Expression<bool>? _playedWhere(
    PlayedFilter played,
    GeneratedColumn<String> trackOwner,
    Expression<String> ownerId,
  ) {
    if (played == PlayedFilter.any) return null;
    // The `+` keeps SQLite on the owner's tracks: with the index on the play
    // count it would walk every played track for each owner.
    const playCount = CustomExpression<int>('+local_tracks.play_count');
    final anyPlayed = existsQuery(
      db.selectOnly(db.localTracks)
        ..addColumns([db.localTracks.id])
        ..where(
          trackOwner.equalsExp(ownerId) &
              db.localTracks.serverId.equals(serverId) &
              playCount.isBiggerThanValue(0),
        ),
    );
    return played == PlayedFilter.played ? anyPlayed : anyPlayed.not();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Albums
  // ═══════════════════════════════════════════════════════════════════════════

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
    final query = db.select(db.localAlbums).join([
      if (isFavorite)
        innerJoin(
          db.localFavorites,
          db.localFavorites.itemId.equalsExp(db.localAlbums.id) &
              db.localFavorites.serverId.equals(serverId) &
              db.localFavorites.itemType.equals('album'),
        )
      else
        leftOuterJoin(
          db.localFavorites,
          db.localFavorites.itemId.equalsExp(db.localAlbums.id) &
              db.localFavorites.serverId.equals(serverId),
        ),
    ]);

    query.where(db.localAlbums.serverId.equals(serverId));
    final playedWhere = _playedWhere(
      played,
      db.localTracks.albumId,
      db.localAlbums.id,
    );
    if (playedWhere != null) query.where(playedWhere);

    if (searchTerm != null && searchTerm.isNotEmpty) {
      query.where(
        db.localAlbums.nameKey.like(
          keyContains(searchTerm),
          escapeChar: _likeEscape,
        ),
      );
    }

    query.orderBy([
      _sorts.albums(
        sortBy,
        descending,
        list: DbSorts.listKey('albums', [searchTerm, isFavorite, played]),
        startIndex: startIndex,
      ),
    ]);
    query.limit(limit, offset: startIndex);

    final rows = await query.get();
    return rows.map((row) {
      final a = row.readTable(db.localAlbums);
      final fav = row.readTableOrNull(db.localFavorites);
      return albumToEntity(a, isFavorite: fav != null);
    }).toList();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Artists
  // ═══════════════════════════════════════════════════════════════════════════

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
    final query = db.select(db.localArtists).join([
      if (isFavorite)
        innerJoin(
          db.localFavorites,
          db.localFavorites.itemId.equalsExp(db.localArtists.id) &
              db.localFavorites.serverId.equals(serverId) &
              db.localFavorites.itemType.equals('artist'),
        )
      else
        leftOuterJoin(
          db.localFavorites,
          db.localFavorites.itemId.equalsExp(db.localArtists.id) &
              db.localFavorites.serverId.equals(serverId),
        ),
    ]);

    query.where(db.localArtists.serverId.equals(serverId));
    final playedWhere = _playedWhere(
      played,
      db.localTracks.artistId,
      db.localArtists.id,
    );
    if (playedWhere != null) query.where(playedWhere);

    if (searchTerm != null && searchTerm.isNotEmpty) {
      query.where(
        db.localArtists.nameKey.like(
          keyContains(searchTerm),
          escapeChar: _likeEscape,
        ),
      );
    }

    query.orderBy([
      _sorts.artists(
        sortBy,
        descending,
        list: DbSorts.listKey('artists', [searchTerm, isFavorite, played]),
        startIndex: startIndex,
      ),
    ]);
    query.limit(limit, offset: startIndex);

    final rows = await query.get();
    return rows.map((row) {
      final a = row.readTable(db.localArtists);
      final fav = row.readTableOrNull(db.localFavorites);
      return artistToEntity(a, isFavorite: fav != null);
    }).toList();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Genres
  // ═══════════════════════════════════════════════════════════════════════════

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) async {
    final hasSearch = searchTerm != null && searchTerm.isNotEmpty;
    final searchClause = hasSearch ? r"AND name_key LIKE ?4 ESCAPE '\'" : '';
    // The page is cut first, so that only its genres are counted and given
    // covers. CROSS JOIN keeps SQLite on the genre's own links: from the
    // tracks it would walk the whole library for each genre.
    const albumsOfGenre = '''
      FROM local_track_genres tg
      CROSS JOIN local_tracks t ON t.id = tg.track_id
           AND t.server_id = tg.server_id
      WHERE tg.server_id = g.server_id AND tg.genre_id = g.id
           AND t.album_id IS NOT NULL
    ''';
    final rows = await db
        .customSelect(
          '''
      SELECT g.id, g.name,
             (SELECT COUNT(DISTINCT t.album_id) $albumsOfGenre) AS album_count,
             (SELECT GROUP_CONCAT(album_id) FROM
               (SELECT DISTINCT t.album_id $albumsOfGenre LIMIT 4)
             ) AS album_ids
      FROM (
        SELECT g.id, g.name, g.name_key, g.server_id FROM local_genres g
        WHERE g.server_id = ?1 $searchClause
          AND EXISTS (SELECT 1 $albumsOfGenre)
        ORDER BY g.name_key, g.id
        LIMIT ?2 OFFSET ?3
      ) g
      ORDER BY g.name_key, g.id
      ''',
          variables: [
            Variable.withString(serverId),
            Variable.withInt(limit),
            Variable.withInt(startIndex),
            if (hasSearch) Variable.withString(keyContains(searchTerm)),
          ],
        )
        .get();

    return rows.map((row) {
      final genreId = row.read<String>('id');
      final name = row.read<String>('name');
      final albumCount = row.read<int>('album_count');
      final albumIdsCsv = row.readNullable<String>('album_ids');

      final compositeTag = _compositeTag(genreId, albumIdsCsv);

      return MediaEntity(
        id: genreId,
        name: name,
        type: MediaItemType.genre,
        childCount: albumCount,
        imageTag: compositeTag,
        imageTags: compositeTag != null ? {'Primary': compositeTag} : const {},
      );
    }).toList();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Playlists
  // ═══════════════════════════════════════════════════════════════════════════

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) async {
    // Local playlists carry no favourite flag, so none is a favourite.
    if (favoritesOnly) return const [];
    final hasSearch = searchTerm != null && searchTerm.isNotEmpty;
    final searchClause = hasSearch ? r"AND p.name_key LIKE ? ESCAPE '\'" : '';
    final order = _sorts.playlists(
      sortBy,
      descending,
      list: DbSorts.listKey('playlists', [searchTerm]),
      startIndex: startIndex,
    );
    final rows = await db
        .customSelect(
          '''
      SELECT p.id, p.name,
             COUNT(t.id) AS track_count,
             GROUP_CONCAT(DISTINCT t.album_id) AS album_ids
      FROM local_playlists p
      LEFT JOIN local_playlist_tracks pt ON pt.playlist_id = p.id
           AND pt.server_id = ?
      LEFT JOIN local_tracks t ON t.id = pt.track_id
           AND t.server_id = ?
      WHERE p.server_id = ? $searchClause
      GROUP BY p.id, p.name
      ORDER BY $order
      LIMIT ? OFFSET ?
      ''',
          variables: [
            // Positional: three `server_id` predicates in the SQL above,
            // the two joins and the WHERE. Every table
            // in the join has to be scoped — the composite PK is
            // `{id, serverId}` precisely because two servers can mint the
            // same track id, so an unscoped join can pull another
            // server's rows into this one's playlist.
            Variable.withString(serverId),
            Variable.withString(serverId),
            Variable.withString(serverId),
            if (hasSearch) Variable.withString(keyContains(searchTerm)),
            Variable.withInt(limit),
            Variable.withInt(startIndex),
          ],
        )
        .get();

    return rows.map((row) {
      final id = row.read<String>('id');
      final name = row.read<String>('name');
      final trackCount = row.read<int>('track_count');
      final albumIdsCsv = row.readNullable<String>('album_ids');

      final compositeTag = _compositeTag(id, albumIdsCsv);

      return MediaEntity(
        id: id,
        name: name,
        type: MediaItemType.playlist,
        childCount: trackCount,
        smart: M3u.isFile(id),
        imageTag: compositeTag,
        imageTags: compositeTag != null ? {'Primary': compositeTag} : const {},
      );
    }).toList();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Favorites
  // ═══════════════════════════════════════════════════════════════════════════

  @override
  Future<void> toggleFavorite(String itemId, bool isFav) async {
    if (isFav) {
      final type = await resolveItemType(itemId);
      await db
          .into(db.localFavorites)
          .insertOnConflictUpdate(
            LocalFavoritesCompanion.insert(
              itemId: itemId,
              serverId: serverId,
              itemType: type,
            ),
          );
    } else {
      await (db.delete(db.localFavorites)..where(
            (f) => f.itemId.equals(itemId) & f.serverId.equals(serverId),
          ))
          .go();
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Detail queries
  // ═══════════════════════════════════════════════════════════════════════════

  @override
  Future<MediaEntity?> getItem(String itemId) async {
    final track = await findTrack(itemId);
    if (track != null) {
      return trackToEntity(
        track,
        isFavorite: await isFavorite(itemId),
        genres: (await genresForTrackIds([itemId]))[itemId] ?? const [],
      );
    }

    final album =
        await (db.select(db.localAlbums)
              ..where((a) => a.id.equals(itemId) & a.serverId.equals(serverId)))
            .getSingleOrNull();
    if (album != null) {
      final genres = await _albumGenres(itemId);
      // Get releaseDate from the first track of this album.
      final firstTrack =
          await (db.select(db.localTracks)
                ..where(
                  (t) => t.albumId.equals(itemId) & t.serverId.equals(serverId),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.trackNumber)])
                ..limit(1))
              .getSingleOrNull();
      return albumToEntity(
        album,
        isFavorite: await isFavorite(itemId),
        genres: genres,
        releaseDate: firstTrack?.releaseDate,
      );
    }

    final artist =
        await (db.select(db.localArtists)
              ..where((a) => a.id.equals(itemId) & a.serverId.equals(serverId)))
            .getSingleOrNull();
    if (artist != null) {
      return artistToEntity(artist, isFavorite: await isFavorite(itemId));
    }

    final playlist =
        await (db.select(db.localPlaylists)
              ..where((p) => p.id.equals(itemId) & p.serverId.equals(serverId)))
            .getSingleOrNull();
    if (playlist != null) {
      final rows = await db
          .customSelect(
            '''
        SELECT COUNT(t.id) AS track_count,
               GROUP_CONCAT(DISTINCT t.album_id) AS album_ids
        FROM local_playlist_tracks pt
        LEFT JOIN local_tracks t ON t.id = pt.track_id
             AND t.server_id = pt.server_id
        WHERE pt.playlist_id = ? AND pt.server_id = ?
        ''',
            variables: [
              Variable.withString(itemId),
              Variable.withString(serverId),
            ],
          )
          .getSingleOrNull();

      final trackCount = rows?.read<int>('track_count') ?? 0;
      final albumIdsCsv = rows?.readNullable<String>('album_ids');

      final compositeTag = _compositeTag(itemId, albumIdsCsv);

      return MediaEntity(
        id: playlist.id,
        name: playlist.name,
        type: MediaItemType.playlist,
        childCount: trackCount,
        smart: M3u.isFile(playlist.id),
        imageTag: compositeTag,
        imageTags: compositeTag != null ? {'Primary': compositeTag} : const {},
      );
    }

    return null;
  }

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async {
    final rows =
        await (db.select(db.localTracks)
              ..where(
                (t) => t.serverId.equals(serverId) & t.albumId.equals(albumId),
              )
              ..orderBy([
                (t) => OrderingTerm(expression: t.discNumber),
                (t) => OrderingTerm(expression: t.trackNumber),
              ]))
            .get();
    return withFavoritesForTracks(rows);
  }

  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async {
    final query = db.select(db.localAlbums)
      ..where((a) => a.serverId.equals(serverId) & a.artistId.equals(artistId))
      ..orderBy([
        (_) => _sorts.albums(
          sortBy ?? SortField.year,
          descending,
          list: 'artistAlbums|$artistId',
          startIndex: startIndex,
        ),
      ])
      ..limit(limit, offset: startIndex);

    final rows = await query.get();
    return withFavoritesForAlbums(rows);
  }

  /// By title, for a list that one artist's tracks already narrow. The `+`
  /// has SQLite sort those few, where the title index would walk the server.
  static final _titleOfFew = OrderingTerm(
    expression: const CustomExpression<String>('+local_tracks.title_key'),
  );

  @override
  Future<List<MediaEntity>> getArtistTracks(String artistId) async {
    final rows =
        await (db.select(db.localTracks)
              ..where(
                (t) =>
                    t.serverId.equals(serverId) & t.artistId.equals(artistId),
              )
              ..orderBy([(_) => _titleOfFew]))
            .get();
    return withFavoritesForTracks(rows);
  }

  @override
  Future<List<MediaEntity>> getGenreTracks(
    String genreId, {
    int startIndex = 0,
    int limit = 100,
    SortField? sortBy,
    bool descending = false,
  }) async {
    // Straight join through the tag table — the local backends have the
    // relation the remote ones have to be asked for. Both halves of the
    // join filter on `serverId`: two servers can mint the same id.
    final query =
        db.select(db.localTracks).join([
            innerJoin(
              db.localTrackGenres,
              db.localTrackGenres.trackId.equalsExp(db.localTracks.id) &
                  db.localTrackGenres.serverId.equalsExp(
                    db.localTracks.serverId,
                  ),
            ),
          ])
          ..where(
            db.localTracks.serverId.equals(serverId) &
                db.localTrackGenres.genreId.equals(genreId),
          )
          ..orderBy([
            _sorts.tracks(
              sortBy,
              descending,
              list: 'genreTracks|$genreId',
              startIndex: startIndex,
            ),
          ])
          ..limit(limit, offset: startIndex);

    final rows = await query.get();
    return withFavoritesForTracks(
      rows.map((row) => row.readTable(db.localTracks)).toList(),
    );
  }

  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async {
    // One query: the albums of the genre's tracks, sorted and paged in SQL.
    final albumIds =
        db.selectOnly(db.localTrackGenres).join([
            innerJoin(
              db.localTracks,
              db.localTracks.id.equalsExp(db.localTrackGenres.trackId) &
                  db.localTracks.serverId.equalsExp(
                    db.localTrackGenres.serverId,
                  ),
              useColumns: false,
            ),
          ])
          ..addColumns([db.localTracks.albumId])
          ..where(
            db.localTrackGenres.serverId.equals(serverId) &
                db.localTrackGenres.genreId.equals(genreId) &
                db.localTracks.albumId.isNotNull(),
          );

    final albums =
        await (db.select(db.localAlbums)
              ..where(
                (a) => a.serverId.equals(serverId) & a.id.isInQuery(albumIds),
              )
              ..orderBy([
                (_) => _sorts.albums(
                  sortBy,
                  descending,
                  list: 'genreAlbums|$genreId',
                  startIndex: startIndex,
                ),
              ])
              ..limit(limit, offset: startIndex))
            .get();

    return withFavoritesForAlbums(albums);
  }

  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) async {
    final rows =
        await (db.select(db.localPlaylistTracks).join([
                innerJoin(
                  db.localTracks,
                  db.localTracks.id.equalsExp(db.localPlaylistTracks.trackId) &
                      db.localTracks.serverId.equalsExp(
                        db.localPlaylistTracks.serverId,
                      ),
                ),
              ])
              ..where(
                db.localPlaylistTracks.playlistId.equals(playlistId) &
                    db.localPlaylistTracks.serverId.equals(serverId),
              )
              ..orderBy([
                OrderingTerm(expression: db.localPlaylistTracks.position),
              ]))
            .get();

    final playlistTracks = rows
        .map((row) => row.readTable(db.localTracks))
        .toList();
    final playlistGenres = await genresForTrackIds(
      playlistTracks.map((t) => t.id).toList(),
    );
    return [
      for (final t in playlistTracks)
        trackToEntity(
          t,
          isFavorite: false,
          genres: playlistGenres[t.id] ?? const [],
        ),
    ];
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Playlist mutations
  // ═══════════════════════════════════════════════════════════════════════════

  @override
  Future<MediaEntity> createPlaylist(
    String name, {
    List<String>? itemIds,
  }) async {
    final id = _uuid.v4();
    await db
        .into(db.localPlaylists)
        .insert(
          LocalPlaylistsCompanion.insert(
            id: id,
            serverId: serverId,
            name: name,
            nameKey: Value(nameKey(name)),
          ),
        );

    if (itemIds != null && itemIds.isNotEmpty) {
      await addToPlaylist(id, itemIds);
    }

    return MediaEntity(id: id, name: name, type: MediaItemType.playlist);
  }

  /// A song that is there already stays where it is.
  @override
  Future<void> addToPlaylist(String playlistId, List<String> itemIds) async {
    final maxPos = db.localPlaylistTracks.position.max();
    final row =
        await (db.selectOnly(db.localPlaylistTracks)
              ..addColumns([maxPos])
              ..where(
                db.localPlaylistTracks.playlistId.equals(playlistId) &
                    db.localPlaylistTracks.serverId.equals(serverId),
              ))
            .getSingle();
    final last = row.read(maxPos);
    var nextPos = last == null ? 0 : last + 1;

    // One batch, one transaction — not one per row.
    await db.batch((batch) {
      batch.insertAll(db.localPlaylistTracks, [
        for (final trackId in itemIds)
          LocalPlaylistTracksCompanion.insert(
            playlistId: playlistId,
            trackId: trackId,
            serverId: serverId,
            position: Value(nextPos++),
          ),
      ], mode: InsertMode.insertOrIgnore);
    });
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Radio
  // ═══════════════════════════════════════════════════════════════════════════

  /// The draw that orders a radio's candidates. A test passes a seeded one;
  /// in the app every radio started is a new draw.
  @visibleForTesting
  Random Function() radioRandom = Random.new;

  late final DbRadio _radio = DbRadio(
    db: db,
    serverId: serverId,
    albumTracks: getAlbumTracks,
    artistTracks: getArtistTracks,
    playlistTracks: getPlaylistTracks,
    toEntities: withFavoritesForTracks,
    random: () => radioRandom(),
  );

  /// A radio with no server to ask: a local mix (see [DbRadio.build]).
  @override
  Future<List<MediaEntity>> getRadio(MediaEntity seed, {int limit = 50}) =>
      _radio.build(seed, limit: limit);

  @override
  Future<void> movePlaylistItem(
    String playlistId,
    MediaEntity entry,
    int newIndex, {
    MediaEntity? after,
  }) => db.transaction(() async {
    final t = db.localPlaylistTracks;
    final rows =
        await (db.select(t)
              ..where(
                (pt) =>
                    pt.playlistId.equals(playlistId) &
                    pt.serverId.equals(serverId),
              )
              ..orderBy([(pt) => OrderingTerm.asc(pt.position)]))
            .get();
    final order = [for (final row in rows) row.trackId];
    if (!order.remove(entry.id)) throw TrackGone(entry.id);
    // Songs that are gone keep their place, and are not counted in [newIndex].
    final shown = [
      for (final track in await getPlaylistTracks(playlistId))
        if (track.id != entry.id) track.id,
    ];
    final over = newIndex <= 0 || shown.isEmpty
        ? null
        : shown[min(newIndex, shown.length) - 1];
    order.insert(over == null ? 0 : order.indexOf(over) + 1, entry.id);
    final before = {for (final row in rows) row.trackId: row.position};
    await db.batch((b) {
      for (final (i, id) in order.indexed) {
        if (before[id] == i) continue;
        b.update(
          t,
          LocalPlaylistTracksCompanion(position: Value(i)),
          where: (pt) =>
              pt.playlistId.equals(playlistId) &
              pt.serverId.equals(serverId) &
              pt.trackId.equals(id),
        );
      }
    });
  });

  /// An indexed playlist holds a track at most once — its key is
  /// (playlist, track, server) — so the entry *is* the track: no
  /// [MediaEntity.playlistItemId] here, removal by track id.
  @override
  Future<void> removeFromPlaylist(
    String playlistId,
    List<MediaEntity> entries,
  ) async {
    if (entries.isEmpty) return;
    await db.transaction(() async {
      for (final ids in idGroups(entries.map((e) => e.id))) {
        await (db.delete(db.localPlaylistTracks)..where(
              (pt) =>
                  pt.playlistId.equals(playlistId) &
                  pt.serverId.equals(serverId) &
                  pt.trackId.isIn(ids),
            ))
            .go();
      }
    });
  }

  @override
  Future<void> deletePlaylist(String playlistId) async {
    // One transaction: a failure between the two must not leave the entries
    // of a playlist that does not exist, or a playlist with none.
    await db.transaction(() async {
      await (db.delete(db.localPlaylistTracks)..where(
            (pt) =>
                pt.playlistId.equals(playlistId) & pt.serverId.equals(serverId),
          ))
          .go();
      await (db.delete(db.localPlaylists)..where(
            (p) => p.id.equals(playlistId) & p.serverId.equals(serverId),
          ))
          .go();
    });
  }

  @override
  Future<void> renamePlaylist(String playlistId, String newName) async {
    await (db.update(db.localPlaylists)
          ..where((p) => p.id.equals(playlistId) & p.serverId.equals(serverId)))
        .write(
          LocalPlaylistsCompanion(
            name: Value(newName),
            nameKey: Value(nameKey(newName)),
          ),
        );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Search
  // ═══════════════════════════════════════════════════════════════════════════

  /// How many results [search] returns per kind unless told otherwise — the
  /// Jellyfin backend's figure, and about what the search page shows.
  static const searchLimitPerKind = 10;

  /// Songs, albums, artists and playlists matching [query], at most [limit]
  /// of each, best first: an exact match, then names starting with it, then
  /// the rest by name. Ranked and cut in SQL: one letter on a 50k library
  /// matches tens of thousands of rows.
  @override
  Future<SearchResults> search(
    String query, {
    int limit = searchLimitPerKind,
  }) async {
    final key = nameKey(query);
    final contains = likeContains(key);
    final startsWith = '${escapeLike(key)}%';

    // 0 exact, 1 starts with, 2 contains anywhere.
    String rank(String column) =>
        'CASE WHEN $column = ? THEN 0 '
        "WHEN $column LIKE ? ESCAPE '\\' THEN 1 ELSE 2 END";
    List<Variable> rankArgs() => [
      Variable.withString(key),
      Variable.withString(startsWith),
    ];

    Future<List<T>> rows<T>(
      TableInfo<Table, T> table,
      String sql,
      List<Variable> args,
    ) async {
      final result = await db
          .customSelect(sql, variables: args, readsFrom: {table})
          .get();
      return [for (final r in result) await table.map(r.data)];
    }

    final (tracks, albums, artists, playlists) = await (
      rows(
        db.localTracks,
        'SELECT * FROM local_tracks WHERE server_id = ? AND '
        "(title_key LIKE ? ESCAPE '\\' OR names_key LIKE ? ESCAPE '\\') "
        'ORDER BY ${rank('title_key')}, title_key LIMIT ?',
        [
          Variable.withString(serverId),
          Variable.withString(contains),
          Variable.withString(contains),
          ...rankArgs(),
          Variable.withInt(limit),
        ],
      ),
      // Albums: name matches first, then artist-name-only matches. Without
      // the split, searching "Play" would rank every album of an artist
      // called "Playground" with the actual album "Play".
      rows(
        db.localAlbums,
        'SELECT * FROM local_albums WHERE server_id = ? AND '
        "(name_key LIKE ? ESCAPE '\\' OR artist_key LIKE ? ESCAPE '\\') "
        "ORDER BY (name_key LIKE ? ESCAPE '\\') DESC, ${rank('name_key')}, "
        'name_key LIMIT ?',
        [
          Variable.withString(serverId),
          Variable.withString(contains),
          Variable.withString(contains),
          Variable.withString(contains),
          ...rankArgs(),
          Variable.withInt(limit),
        ],
      ),
      rows(
        db.localArtists,
        'SELECT * FROM local_artists WHERE server_id = ? '
        "AND name_key LIKE ? ESCAPE '\\' "
        'ORDER BY ${rank('name_key')}, name_key LIMIT ?',
        [
          Variable.withString(serverId),
          Variable.withString(contains),
          ...rankArgs(),
          Variable.withInt(limit),
        ],
      ),
      // The search page has a section for playlists too.
      getPlaylists(searchTerm: query, limit: limit),
    ).wait;

    return SearchResults(
      songs: [for (final t in tracks) trackToEntity(t, isFavorite: false)],
      albums: [for (final a in albums) albumToEntity(a, isFavorite: false)],
      artists: [for (final a in artists) artistToEntity(a, isFavorite: false)],
      playlists: playlists,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Artwork
  // ═══════════════════════════════════════════════════════════════════════════

  /// SMB / Local extract embedded artwork from binary tags or read
  /// folder cover images verbatim — bytes can be raw multi-MB PNG or
  /// any-resolution JPEG. Always require client-side resize + JPEG
  /// re-encode to keep the cache disk usage bounded.
  @override
  Future<Uint8List?> fetchArtworkBytes(
    String itemId, {
    String? albumId,
    String? version,
  }) async {
    // The albumId hint is intentionally unused here. `findTrackFor` already
    // resolves itemId → track → album → artist, so it surfaces a sibling
    // track of the album when itemId is the album row, and the resulting
    // track shares the same `folderImagePath` as every other track of the
    // same album. Trying albumId again would just re-walk the same index
    // and produce the same bytes. The hint is still useful for Plex /
    // Jellyfin where track and album live behind distinct endpoints.
    final track = await findTrackFor(itemId);
    if (track == null) return null;
    final artist = track.artistFolderImagePath;
    if (artist != null && track.id != itemId && track.artistId == itemId) {
      if (await _image(artist) case final bytes?) return bytes;
    }
    return extractArtworkBytes(track);
  }

  /// The composite cover of [ownerId], a blend of up to four of the albums
  /// in [albumIdsCsv]; null when there is none. The composite resolver
  /// (`artworkPathProvider` via `CompositeArtworkRef`) fetches each source
  /// through the unified pipeline.
  static String? _compositeTag(String ownerId, String? albumIdsCsv) {
    if (albumIdsCsv == null) return null;
    final sources = albumIdsCsv.split(',').toSet().take(4).toList();
    return CompositeTagCodec.build(ownerId, sources);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Track details (template method — subclasses provide extractMetadata)
  // ═══════════════════════════════════════════════════════════════════════════

  /// What the index knows of [trackId] — a read, nothing more. What a walk
  /// could not read of a file is filled in by [enrichTrack], which the player
  /// runs when a track starts.
  @override
  Future<TrackDetails> fetchTrackDetails(String trackId) async {
    final track = await findTrack(trackId);
    if (track == null) return const TrackDetails();

    final genreRow = await db
        .customSelect(
          'SELECT g.name FROM local_genres g '
          'JOIN local_track_genres tg ON tg.genre_id = g.id '
          'AND tg.server_id = g.server_id '
          'WHERE tg.track_id = ? AND tg.server_id = ? LIMIT 1',
          variables: [
            Variable.withString(trackId),
            Variable.withString(serverId),
          ],
        )
        .getSingleOrNull();

    final t = track;
    return TrackDetails(
      container: t.container,
      codec: t.codec,
      bitrate: t.bitrate,
      sampleRate: t.sampleRate,
      bitDepth: t.bitDepth,
      channels: t.channels,
      fileSize: t.fileSize,
      artist: t.artistName,
      albumArtist: t.artistName,
      album: t.albumName,
      genre: genreRow?.read<String>('name'),
      year: t.year,
      releaseDate: t.releaseDate,
      composer: t.composer,
      trackNumber: t.trackNumber,
      discNumber: t.discNumber,
    );
  }

  /// Reads the technical details of [trackId] from its file when the index
  /// lacks them (no sample rate or duration yet). Its names are the next
  /// walk's, which has what depends on them follow.
  /// A file that cannot be read is reported and leaves the row as it was.
  @override
  Future<void> enrichTrack(String trackId) async {
    final track = await findTrack(trackId);
    if (track == null) return;
    if (track.sampleRate != null && track.durationMs != null) return;
    try {
      final meta = await extractMetadata(track);

      await (db.update(db.localTracks)
            ..where((t) => t.id.equals(trackId) & t.serverId.equals(serverId)))
          .write(
            LocalTracksCompanion(
              durationMs: Value(meta.durationMs ?? track.durationMs),
              sampleRate: Value(meta.sampleRate ?? track.sampleRate),
              bitDepth: Value(meta.bitDepth ?? track.bitDepth),
              channels: Value(meta.channels ?? track.channels),
              bitrate: Value(meta.bitrate ?? track.bitrate),
            ),
          );
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'library',
        context: 'reading tags of $trackId',
      );
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Playback reporting
  // ═══════════════════════════════════════════════════════════════════════════

  @override
  Future<void> reportPlaybackStart(
    String itemId, {
    String? playSessionId,
    Duration? duration,
  }) => _playCounter.started(itemId);

  @override
  Future<void> reportPlaybackProgress(
    String itemId, {
    required Duration position,
    required bool isPaused,
    required int volume,
    String? playSessionId,
    Duration? duration,
  }) async => _playCounter.progress(itemId, isPaused: isPaused);

  @override
  Future<void> reportPlaybackStopped(
    String itemId, {
    required Duration position,
    String? playSessionId,
    Duration? duration,
  }) => _playCounter.stopped(itemId);
}
