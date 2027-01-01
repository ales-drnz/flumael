import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/servers/shared/database/database_location.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/artist_resolver.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'local_music_database.g.dart';

// ─── Tables ───────────────────────────────────────────────────────────────────

// Every per-server table has a COMPOSITE primary key `{id, serverId}` (or
// join-table equivalents) instead of just `{id}`: two servers that happen to
// mint the same id would otherwise silently overwrite each other on
// `INSERT OR REPLACE`. The (server, item) tuple is the actual identity,
// matching how every other layer of the app namespaces (file paths,
// ArtworkRef, artwork cache, etc).

class LocalTracks extends Table {
  TextColumn get id => text()();
  TextColumn get serverId => text()();
  TextColumn get filePath => text()();
  TextColumn get title => text()();
  TextColumn get albumId => text().nullable()();
  TextColumn get artistId => text().nullable()();
  TextColumn get artistName => text().nullable()();
  TextColumn get albumName => text().nullable()();
  IntColumn get trackNumber => integer().nullable()();
  IntColumn get discNumber => integer().nullable()();
  IntColumn get year => integer().nullable()();
  TextColumn get releaseDate => text().nullable()();
  TextColumn get composer => text().nullable()();
  IntColumn get durationMs => integer().nullable()();
  IntColumn get bitrate => integer().nullable()();
  IntColumn get sampleRate => integer().nullable()();
  IntColumn get bitDepth => integer().nullable()();
  IntColumn get channels => integer().nullable()();
  TextColumn get codec => text().nullable()();
  TextColumn get container => text().nullable()();
  IntColumn get fileSize => integer().nullable()();
  IntColumn get playCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get lastPlayedAt => dateTime().nullable()();
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get fileModifiedAt => dateTime().nullable()();
  TextColumn get folderImagePath => text().nullable()();
  TextColumn get artistFolderImagePath => text().nullable()();

  /// The `nameKey` of [title]: what lists are ordered by and searched in.
  TextColumn get titleKey => text().withDefault(const Constant(''))();

  /// The keys of [artistName] and [albumName], a line each, for the search.
  TextColumn get namesKey => text().withDefault(const Constant(''))();

  /// The next run reads the file, whether it changed or not.
  BoolColumn get readAgain => boolean().withDefault(const Constant(false))();

  /// The artist this track is filed under as its file writes it: the artist's
  /// row has the spelling most of its tracks have.
  TextColumn get ownerName => text().nullable()();

  /// The file's size and a hash of its first bytes: the same file is known by
  /// it in another place.
  TextColumn get fingerprint => text().nullable()();

  @override
  Set<Column> get primaryKey => {id, serverId};
}

class LocalAlbums extends Table {
  TextColumn get id => text()();
  TextColumn get serverId => text()();
  TextColumn get name => text()();
  TextColumn get artistId => text().nullable()();
  TextColumn get artistName => text().nullable()();
  IntColumn get year => integer().nullable()();
  IntColumn get trackCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get dateCreated => dateTime().nullable()();

  /// The `nameKey` of [name]: what lists are ordered by and searched in.
  TextColumn get nameKey => text().withDefault(const Constant(''))();

  /// The same of [artistName], for the search.
  TextColumn get artistKey => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id, serverId};
}

class LocalArtists extends Table {
  TextColumn get id => text()();
  TextColumn get serverId => text()();
  TextColumn get name => text()();
  IntColumn get albumCount => integer().withDefault(const Constant(0))();

  /// The `nameKey` of [name]: what lists are ordered by and searched in.
  TextColumn get nameKey => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id, serverId};
}

class LocalGenres extends Table {
  TextColumn get id => text()();
  TextColumn get serverId => text()();
  TextColumn get name => text()();

  /// The `nameKey` of [name]: what lists are ordered by and searched in.
  TextColumn get nameKey => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id, serverId};
}

class LocalTrackGenres extends Table {
  TextColumn get trackId => text()();
  TextColumn get genreId => text()();
  TextColumn get serverId => text()();

  @override
  Set<Column> get primaryKey => {trackId, genreId, serverId};
}

class LocalFavorites extends Table {
  TextColumn get itemId => text()();
  TextColumn get serverId => text()();
  TextColumn get itemType => text()(); // 'song', 'album', 'artist', 'playlist'
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// The item itself, of a server whose favourites stay on this device
  /// (`FavouritesStore`); null for an indexed library's, which are in its own
  /// tables.
  TextColumn get itemJson => text().nullable()();

  @override
  Set<Column> get primaryKey => {itemId, serverId};
}

class LocalPlaylists extends Table {
  TextColumn get id => text()();
  TextColumn get serverId => text()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// The `nameKey` of [name]: what lists are ordered by and searched in.
  TextColumn get nameKey => text().withDefault(const Constant(''))();

  /// The file of the library it is read from; null for the user's own.
  TextColumn get sourcePath => text().nullable()();
  DateTimeColumn get sourceModifiedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id, serverId};
}

class LocalPlaylistTracks extends Table {
  TextColumn get playlistId => text()();
  TextColumn get trackId => text()();
  TextColumn get serverId => text()();
  IntColumn get position => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {playlistId, trackId, serverId};
}

/// Device-local listening log — one row per meaningful play, for **every**
/// backend (Plex, Jellyfin, SMB, Local).
///
/// This is the foundation the For You feed is built on.
///
/// Two properties make this table work where a server-side history can't:
///
/// 1. **Fully denormalised.** No join to [LocalTracks] — that table only has
///    rows for the SMB/Local indexers. A Plex or Jellyfin play has nothing to
///    join against, so everything the profile needs (artist, album, genres,
///    year) is copied onto the event itself, straight out of the track the
///    player holds, identically for all four backends.
/// 2. **Engagement, not just counts.** `playedMs` vs `durationMs` gives
///    completion ratio, and `skipped` records the negative signal a server's
///    play count throws away entirely.
///
/// **Deliberate deviation from the composite-PK rule.** Every other per-server
/// table uses `{id, serverId}` because ids are minted by the *server* and two
/// servers can collide. Here the id is minted locally by SQLite's
/// autoIncrement, so the collision this rule prevents cannot occur and a
/// composite PK would buy nothing. The other half of the rule still stands
/// without exception: **every query on this table filters on `serverId`.**
///
/// The row class is named `PlayEventRow` rather than Drift's default
/// `PlayEvent`, which would collide with the pure-Dart domain model of the
/// same name in `infrastructure/models/play_event.dart` — the boundary type
/// the recommendation engine actually consumes.
@DataClassName('PlayEventRow')
class PlayEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text()();
  TextColumn get trackId => text()();

  /// The track's name; null for what the listener is not to be shown again: a
  /// private session's, a room's, and what was heard before it was kept.
  TextColumn get title => text().nullable()();
  TextColumn get albumId => text().nullable()();
  TextColumn get artistId => text().nullable()();
  TextColumn get artistName => text().nullable()();

  /// Pipe-joined genre names, denormalised off the track at play time.
  /// Pipe rather than comma because genre names legitimately contain
  /// commas ("Rock, Pop" is one tag on some taggers).
  TextColumn get genres => text().withDefault(const Constant(''))();
  IntColumn get productionYear => integer().nullable()();
  DateTimeColumn get startedAt => dateTime()();

  /// Milliseconds actually heard. Not the track length — see [durationMs].
  IntColumn get playedMs => integer().withDefault(const Constant(0))();
  IntColumn get durationMs => integer().nullable()();

  /// Heard through to (near) the end — the strongest positive signal.
  BoolColumn get completed => boolean().withDefault(const Constant(false))();

  /// Abandoned early. Weighted **negatively** by the taste profile: a track
  /// you keep skipping is information, and it's the signal server-side play
  /// counts discard.
  BoolColumn get skipped => boolean().withDefault(const Constant(false))();
}

/// The offline index: one row per downloaded track of a server.
///
/// A row is one upsert, whatever the size of the index. It is also the only
/// thing that makes a downloaded file addressable — the audio is named by
/// item id.
///
/// [qualityLabel] is `AudioQuality.label`, in English whatever the app's
/// language: the offline format badge compares it with `==`.
@DataClassName('DownloadRow')
class Downloads extends Table {
  TextColumn get serverId => text()();
  TextColumn get itemId => text()();

  /// The track's `MediaEntity` JSON, as it was saved after the download
  /// (codec, container, bitrate and size of the file on disk).
  TextColumn get trackJson => text()();

  /// Copied out of [trackJson]: the offline cover is kept per album, and
  /// "does any download still use this cover" is a query on it.
  TextColumn get albumId => text().nullable()();
  TextColumn get format => text()();
  TextColumn get ext => text()();
  IntColumn get bitrate => integer().nullable()();
  TextColumn get qualityLabel => text().nullable()();
  TextColumn get codec => text().nullable()();

  /// Bytes of the file on disk when it was saved.
  IntColumn get size => integer().nullable()();
  DateTimeColumn get downloadedAt => dateTime()();

  /// Saved by "Auto download" while it played, not asked for: the only kind
  /// the storage limit deletes.
  BoolColumn get automatic => boolean().withDefault(const Constant(false))();

  /// Here because playlists hold it, and for nothing else: what a playlist
  /// kept up to date may let go. False for what was here before this was known.
  BoolColumn get forPlaylist => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {serverId, itemId};
}

/// What was asked for and is not here yet, so that a download goes on after
/// the app was closed or the server left. A row goes when its track lands, is
/// given up, or is stopped by the user.
@DataClassName('QueuedDownloadRow')
class QueuedDownloads extends Table {
  TextColumn get serverId => text()();

  /// The collection's id, or `DownloadQueueStore.looseBatch` for songs asked
  /// for one by one.
  TextColumn get batchId => text()();
  TextColumn get trackId => text()();
  IntColumn get position => integer()();
  TextColumn get trackJson => text()();
  TextColumn get batchName => text().nullable()();

  /// The collection's own JSON, on its first row alone.
  TextColumn get collectionJson => text().nullable()();

  /// Asked for on mobile data, so it may go on there.
  BoolColumn get onMobile => boolean().withDefault(const Constant(false))();
  DateTimeColumn get queuedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {serverId, batchId, trackId};
}

/// Songs heard by half at least that their server was not told of. The id is local,
/// as in [PlayEvents]; every query still filters on the server.
@DataClassName('UnsentPlayRow')
class UnsentPlays extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text()();
  TextColumn get trackId => text()();
  DateTimeColumn get startedAt => dateTime()();
  IntColumn get playedMs => integer()();
  IntColumn get durationMs => integer().nullable()();
}

/// Favourites changed while their server did not answer: the last word on each
/// item, with the item, so that it is shown among them meanwhile.
@DataClassName('UnsentHeartRow')
class UnsentHearts extends Table {
  TextColumn get serverId => text()();
  TextColumn get itemId => text()();
  BoolColumn get favourite => boolean()();
  TextColumn get itemJson => text()();
  DateTimeColumn get changedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {serverId, itemId};
}

/// A downloaded collection — album, playlist or mix — frozen at download
/// time, so the Downloads page lists its tracks with no server. The tracks
/// are rows of [AlbumSnapshotTracks].
@DataClassName('AlbumSnapshotRow')
class AlbumSnapshots extends Table {
  TextColumn get serverId => text()();
  TextColumn get albumId => text()();

  /// `MediaItemType.name` of the snapshot entity: `album` or `playlist`.
  TextColumn get kind => text()();
  TextColumn get entityJson => text()();
  DateTimeColumn get savedAt => dateTime()();

  /// A playlist whose download follows it as it changes on the server.
  BoolColumn get follows => boolean().withDefault(const Constant(false))();

  /// How many songs of such a playlist had no room on this device.
  IntColumn get leftOut => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {serverId, albumId};
}

/// The tracks of an [AlbumSnapshots] row, in order.
///
/// Rows rather than a JSON list column: a single track downloaded from an
/// album (or a playlist of hundreds) is appended to its snapshot, and with a
/// list column every append would rewrite the whole list.
@DataClassName('AlbumSnapshotTrackRow')
class AlbumSnapshotTracks extends Table {
  TextColumn get serverId => text()();
  TextColumn get albumId => text()();
  IntColumn get position => integer()();
  TextColumn get trackId => text()();
  TextColumn get trackJson => text()();

  @override
  Set<Column> get primaryKey => {serverId, albumId, position};
}

/// What the user chose for their Library, out of all a server has: the only
/// copy there is. What follows from it is in [CollectionItems].
@DataClassName('CollectionPieceRow')
class CollectionPieces extends Table {
  TextColumn get serverId => text()();
  TextColumn get itemId => text()();

  /// `MediaItemType.name`.
  TextColumn get kind => text()();

  /// `CollectionMark.name`: added, taken out of an artist or an album that is
  /// in, or not to be suggested again.
  TextColumn get mark => text()();
  TextColumn get itemJson => text()();
  DateTimeColumn get addedAt => dateTime()();

  /// When what comes with it (an artist's albums, an album's songs) was last
  /// read whole; null until it was.
  DateTimeColumn get filledAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {serverId, itemId};
}

/// The Library's albums, artists and songs that follow from
/// [CollectionPieces]: it can all be read again from the server.
@DataClassName('CollectionItemRow')
class CollectionItems extends Table {
  TextColumn get serverId => text()();
  TextColumn get itemId => text()();
  TextColumn get kind => text()();
  TextColumn get name => text()();
  TextColumn get artistId => text().nullable()();
  TextColumn get artistName => text().nullable()();
  TextColumn get albumId => text().nullable()();
  IntColumn get year => integer().nullable()();
  IntColumn get playCount => integer().nullable()();
  DateTimeColumn get lastPlayedAt => dateTime().nullable()();
  DateTimeColumn get addedAt => dateTime()();

  /// The genres' names as a JSON list; empty for none.
  TextColumn get genres => text().withDefault(const Constant(''))();
  TextColumn get itemJson => text()();

  /// The `nameKey` of [name]: what lists are ordered by and searched in.
  TextColumn get nameKey => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {serverId, itemId};
}

/// Artists and albums of an indexed library whose id changed, because the way
/// of reading an artist's name did: written with the tracks that moved, and
/// gone once everything that names the old id was turned to the new one
/// (`MovedItemsFollower`).
@DataClassName('MovedItemRow')
class MovedItems extends Table {
  TextColumn get serverId => text()();
  TextColumn get oldId => text()();
  TextColumn get newId => text()();

  /// 'artist' or 'album', as in [LocalFavorites].
  TextColumn get kind => text()();

  /// How many tracks went that way.
  IntColumn get tracks => integer()();

  @override
  Set<Column> get primaryKey => {serverId, oldId, newId};
}

/// Songs of an indexed library whose file is gone, with what only their row
/// knew: a disk that was away brings them back (`IndexingRun`).
@DataClassName('RemovedTrackRow')
class RemovedTracks extends Table {
  TextColumn get serverId => text()();
  TextColumn get id => text()();
  TextColumn get filePath => text()();
  TextColumn get title => text()();
  IntColumn get durationMs => integer().nullable()();
  TextColumn get fingerprint => text().nullable()();
  IntColumn get playCount => integer()();
  DateTimeColumn get lastPlayedAt => dateTime().nullable()();
  DateTimeColumn get addedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {serverId, id};
}

/// The albums and playlists the user pinned: a server's, in their own order.
@DataClassName('PinRow')
class Pins extends Table {
  TextColumn get serverId => text()();
  TextColumn get itemId => text()();

  /// `MediaItemType.name`.
  TextColumn get kind => text()();

  /// Below zero: let go. Only the favourite songs have such a row, since they
  /// are pinned until the user says otherwise.
  IntColumn get position => integer()();
  TextColumn get itemJson => text()();

  @override
  Set<Column> get primaryKey => {serverId, itemId};
}

/// What the user opened or played from a search: a server's, whole items.
@DataClassName('RecentFoundRow')
class RecentFound extends Table {
  TextColumn get serverId => text()();
  TextColumn get itemId => text()();

  /// `MediaItemType.name`.
  TextColumn get kind => text()();

  /// Microseconds, which are also their order: two of the same second differ.
  IntColumn get foundAt => integer()();
  TextColumn get itemJson => text()();

  @override
  Set<Column> get primaryKey => {serverId, itemId};
}

/// How much later than its file says a song's text is shown.
@DataClassName('LyricShiftRow')
class LyricShifts extends Table {
  TextColumn get serverId => text()();
  TextColumn get trackId => text()();
  IntColumn get shiftMs => integer()();

  @override
  Set<Column> get primaryKey => {serverId, trackId};
}

// ─── Database ─────────────────────────────────────────────────────────────────

@DriftDatabase(
  tables: [
    LocalTracks,
    LocalAlbums,
    LocalArtists,
    LocalGenres,
    LocalTrackGenres,
    LocalFavorites,
    LocalPlaylists,
    LocalPlaylistTracks,
    PlayEvents,
    Downloads,
    AlbumSnapshots,
    AlbumSnapshotTracks,
    CollectionPieces,
    CollectionItems,
    QueuedDownloads,
    UnsentPlays,
    UnsentHearts,
    MovedItems,
    RemovedTracks,
    Pins,
    RecentFound,
    LyricShifts,
  ],
)
class LocalMusicDatabase extends _$LocalMusicDatabase {
  LocalMusicDatabase() : super(_openConnection());

  /// Test-only constructor that accepts an arbitrary [QueryExecutor]
  /// (typically `NativeDatabase.memory()`). Production code uses the
  /// no-arg constructor which opens the on-disk SQLite file via
  /// `drift_flutter`.
  @visibleForTesting
  LocalMusicDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 20;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await _createIndexes();
      await _createDownloadsIndexes();
      await _createCollectionIndexes();
      await _createKeyIndexes();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await customStatement(
          'ALTER TABLE local_tracks ADD COLUMN folder_image_path TEXT',
        );
      }
      if (from < 3) {
        await customStatement(
          'ALTER TABLE local_tracks ADD COLUMN artist_folder_image_path TEXT',
        );
      }
      if (from < 4) {
        await customStatement(
          'ALTER TABLE local_albums ADD COLUMN date_created INTEGER',
        );
      }
      if (from < 5) {
        await customStatement(
          'ALTER TABLE local_tracks ADD COLUMN release_date TEXT',
        );
        await customStatement(
          'ALTER TABLE local_tracks ADD COLUMN composer TEXT',
        );
      }
      if (from < 6) {
        // Composite PK migration: every per-server table grows its
        // PK from `{id}` (or `{trackId, genreId}` / `{playlistId,
        // trackId}` for the join tables) to also include `serverId`.
        // SQLite can't ALTER PRIMARY KEY in place, so Drift's
        // [TableMigration] does the rename-dance: CREATE new table
        // matching the current Dart definition, INSERT-SELECT all
        // rows, DROP old, RENAME new. Indexes are dropped along the
        // way and re-created at the end.
        //
        // Existing rows are safe: the old `{id}` PK guaranteed every
        // id was unique within the table, and `{id, serverId}` is a
        // strictly weaker constraint, so no UNIQUE collisions can
        // arise during the copy.
        //
        // `TableMigration` is marked experimental upstream but is the
        // documented API for PK changes — accept the API stability
        // tradeoff (the alternative is hand-written CREATE/INSERT/DROP
        // SQL for every table, much more error-prone).
        // ignore_for_file: experimental_member_use
        await m.alterTable(
          TableMigration(
            localTracks,
            newColumns: [
              localTracks.titleKey,
              localTracks.namesKey,
              localTracks.readAgain,
              localTracks.ownerName,
              localTracks.fingerprint,
            ],
          ),
        );
        await m.alterTable(
          TableMigration(
            localAlbums,
            newColumns: [localAlbums.nameKey, localAlbums.artistKey],
          ),
        );
        await m.alterTable(
          TableMigration(localArtists, newColumns: [localArtists.nameKey]),
        );
        await m.alterTable(
          TableMigration(localGenres, newColumns: [localGenres.nameKey]),
        );
        await m.alterTable(
          TableMigration(
            localPlaylists,
            newColumns: [
              localPlaylists.nameKey,
              localPlaylists.sourcePath,
              localPlaylists.sourceModifiedAt,
            ],
          ),
        );
        await m.alterTable(TableMigration(localTrackGenres));
        await m.alterTable(TableMigration(localPlaylistTracks));
        await _createIndexes();
      }
      if (from < 7) {
        // Pure addition: a brand-new table plus its indexes. Nothing
        // existing is rewritten, unlike the v6 rename-dance above, so
        // there is no data-loss surface here at all.
        await m.createTable(playEvents);
        await _createIndexes();
      }
      if (from < 8) {
        // Indexes only — no table is rewritten. The new set matches the
        // queries the app actually runs (every one leads with server_id);
        // three old ones were never used by any query and only cost writes.
        await _dropRetiredIndexes();
        await _createIndexes();
      }
      if (from < 9) {
        // Pure addition, like v7: the offline index and the album snapshots
        // move out of their per-server JSON sidecars. The rows are filled by
        // `LegacyDownloadsImport` on first use of each server, not here — a
        // migration has no business reading files under the server dirs.
        await m.createTable(downloads);
        await m.createTable(albumSnapshots);
        await m.createTable(albumSnapshotTracks);
        await _createDownloadsIndexes();
      }
      if (from < 10) {
        // Indexes only, like v8: the tracks of an album or an artist are
        // found by server and owner together.
        await _dropRetiredIndexes();
        await _createIndexes();
      }
      if (from < 11) {
        // Pure addition: the user's own Library.
        await m.createTable(collectionPieces);
        await m.createTable(collectionItems);
        await _createCollectionIndexes();
      }
      if (from < 12) {
        // What was downloaded before counts as asked for. From before v9 the
        // table was created above, with the column.
        await _addMissing(m, downloads, [downloads.automatic]);
        await m.createTable(queuedDownloads);
        await m.createTable(unsentPlays);
      }
      if (from < 13) await transaction(() => _addKeys(m));
      if (from < 14) {
        await _addMissing(m, localFavorites, [localFavorites.itemJson]);
      }
      if (from < 15) await transaction(() => _readAllAgain(m));
      if (from < 16) {
        // What was downloaded before stays as it is.
        await _addMissing(m, downloads, [downloads.forPlaylist]);
        await _addMissing(m, albumSnapshots, [albumSnapshots.follows]);
      }
      if (from < 17) await m.createTable(pins);
      if (from < 18) {
        await _addMissing(m, albumSnapshots, [albumSnapshots.leftOut]);
      }
      if (from < 19) {
        await _addMissing(m, playEvents, [playEvents.title]);
        await m.createTable(recentFound);
        await m.createTable(lyricShifts);
      }
      if (from < 20) {
        await m.createTable(removedTracks);
        await m.createTable(unsentHearts);
      }
    },
    beforeOpen: (details) async {
      // WAL: readers do not wait on the indexer's writes, and with
      // synchronous=NORMAL a commit is one append instead of the two fsyncs
      // of a rollback journal, one pair per indexed batch.
      // An in-memory database answers `memory` and ignores this.
      await customStatement('PRAGMA journal_mode=WAL');
      await customStatement('PRAGMA synchronous=NORMAL');
    },
  );

  /// Indexes that schemas v8 and v10 removed. Kept as a list so an upgrade can
  /// drop them (a fresh database never creates them).
  @visibleForTesting
  static const retiredIndexes = [
    // Superseded by idx_tracks_server_play_count — every play-count query
    // filters on server_id first.
    'idx_tracks_play_count',
    // No query on play_events groups by artist or looks up one track: the
    // taste profile reads the newest events per server and does the rest
    // in Dart (`PlayEventStore.recentEvents`).
    'idx_play_events_server_artist',
    'idx_play_events_server_track',
    // Superseded by idx_tracks_server_album and idx_tracks_server_artist.
    // Without statistics SQLite rates one matched column the same in every
    // index, so it can pick a server_id one and walk the whole server for
    // each album.
    'idx_tracks_album',
    'idx_tracks_artist',
    // Superseded by idx_track_genres_genre, for the same reason: led by
    // server_id, it gets picked to find the genres of a page of tracks, and
    // that walks every link of the server.
    'idx_track_genres_server_genre',
    // Superseded by the same on the names' keys ([_createKeyIndexes]).
    'idx_tracks_server_title',
    'idx_albums_server_name',
    'idx_artists_server_name',
    'idx_collection_items_name',
    // Superseded by idx_tracks_server_added.
    'idx_tracks_server_modified',
  ];

  Future<void> _dropRetiredIndexes() async {
    for (final name in retiredIndexes) {
      await customStatement('DROP INDEX IF EXISTS $name');
    }
  }

  /// Index set re-applied after every schema change that recreates a
  /// table — `alterTable` drops them along with the temp-rename dance.
  Future<void> _createIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tracks_server ON local_tracks(server_id)',
    );
    // The tracks of one album or artist, looked up once per row by the
    // orders and filters that need plays. With the third column the index
    // alone answers an album's plays and an artist's last one.
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tracks_server_album '
      'ON local_tracks(server_id, album_id, play_count)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tracks_server_artist '
      'ON local_tracks(server_id, artist_id, last_played_at)',
    );
    // v8: indexes matching the real queries. Every list query is
    // `WHERE server_id = ? ORDER BY <sort> LIMIT ?`, so each sortable
    // column gets an index led by server_id; those of names and titles are in
    // [_createKeyIndexes].
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tracks_server_added '
      'ON local_tracks(server_id, added_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tracks_server_last_played '
      'ON local_tracks(server_id, last_played_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tracks_server_play_count '
      'ON local_tracks(server_id, play_count)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_albums_server_created '
      'ON local_albums(server_id, date_created)',
    );
    // A genre's tracks and albums: the primary key leads with track_id. The
    // genre comes before the server, so that a lookup by track never picks
    // this index over the primary key.
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_track_genres_genre '
      'ON local_track_genres(genre_id, server_id, track_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_albums_server ON local_albums(server_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_albums_artist ON local_albums(artist_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_artists_server ON local_artists(server_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_genres_server ON local_genres(server_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_favorites_server ON local_favorites(server_id)',
    );
    // The taste profile reads the log one way: "this server's events newest
    // first" (decay + session windowing; the prune uses it too).
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_play_events_server_time '
      'ON play_events(server_id, started_at)',
    );
  }

  /// v9's index, apart from [_createIndexes]: the upgrade steps before v9
  /// run that set while the `downloads` table does not exist yet.
  Future<void> _createDownloadsIndexes() async {
    // "Does any download of this server still use this album's cover".
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_downloads_server_album '
      'ON downloads(server_id, album_id)',
    );
  }

  /// v11's indexes, apart for the same reason as [_createDownloadsIndexes].
  Future<void> _createCollectionIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_collection_items_album '
      'ON collection_items(server_id, album_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_collection_items_artist '
      'ON collection_items(server_id, artist_id)',
    );
  }

  /// v13's indexes, apart for the same reason: every list by name is in the
  /// order of its key.
  Future<void> _createKeyIndexes() async {
    for (final (index, on) in const [
      ('idx_tracks_server_title_key', 'local_tracks(server_id, title_key)'),
      ('idx_albums_server_name_key', 'local_albums(server_id, name_key)'),
      ('idx_artists_server_name_key', 'local_artists(server_id, name_key)'),
      (
        'idx_collection_items_name_key',
        'collection_items(server_id, kind, name_key)',
      ),
    ]) {
      await customStatement('CREATE INDEX IF NOT EXISTS $index ON $on');
    }
  }

  /// Adds the [columns] that [table] does not have yet. Each step of an upgrade
  /// is on the disk before SQLite is told the version, at the very end: an app
  /// closed in between goes through all of them again.
  Future<void> _addMissing(
    Migrator m,
    TableInfo<Table, Object?> table,
    List<GeneratedColumn> columns,
  ) async {
    final there = {
      for (final r in await customSelect(
        'PRAGMA table_info(${table.actualTableName})',
      ).get())
        r.read<String>('name'),
    };
    for (final column in columns) {
      if (!there.contains(column.name)) await m.addColumn(table, column);
    }
  }

  /// v13: names have a key without accents, and an artist's name is cut in
  /// fewer places, so the files where that may matter are read again.
  ///
  /// Each part can run twice ([_addMissing]).
  Future<void> _addKeys(Migrator m) async {
    for (final (table, columns)
        in <(TableInfo<Table, Object?>, List<GeneratedColumn>)>[
          (
            localTracks,
            [localTracks.titleKey, localTracks.namesKey, localTracks.readAgain],
          ),
          (localAlbums, [localAlbums.nameKey, localAlbums.artistKey]),
          (localArtists, [localArtists.nameKey]),
          (localGenres, [localGenres.nameKey]),
          (localPlaylists, [localPlaylists.nameKey]),
          (collectionItems, [collectionItems.nameKey]),
        ]) {
      await _addMissing(m, table, columns);
    }
    await m.createTable(movedItems);

    for (final (table, key, names) in const [
      ('local_tracks', 'title_key', ['title']),
      ('local_tracks', 'names_key', ['artist_name', 'album_name']),
      ('local_albums', 'name_key', ['name']),
      ('local_albums', 'artist_key', ['artist_name']),
      ('local_artists', 'name_key', ['name']),
      ('local_genres', 'name_key', ['name']),
      ('local_playlists', 'name_key', ['name']),
      ('collection_items', 'name_key', ['name']),
    ]) {
      final written = [
        for (final n in names) "IFNULL($n, '')",
      ].join(' || char(10) || ');
      // SQLite makes the plain letters small by itself.
      await customStatement('UPDATE $table SET $key = LOWER($written)');
      final others = await customSelect(
        'SELECT rowid AS r, $written AS n FROM $table '
        "WHERE $written GLOB '*[^' || char(1) || '-~]*'",
      ).get();
      await batch((b) {
        for (final r in others) {
          b.customStatement('UPDATE $table SET $key = ? WHERE rowid = ?', [
            nameKey(r.read<String>('n')),
            r.read<int>('r'),
          ]);
        }
      });
    }

    final shared = await customSelect(
      'SELECT t.rowid AS r, t.artist_name AS written, a.name AS artist '
      'FROM local_tracks t JOIN local_artists a '
      'ON a.id = t.artist_id AND a.server_id = t.server_id '
      'WHERE t.artist_name <> a.name',
    ).get();
    await batch((b) {
      for (final r in shared) {
        final written = r.read<String>('written');
        final before = ArtistResolver.legacyPrimary(written);
        if (before != r.read<String>('artist') ||
            before == ArtistResolver.primaryOf(written)) {
          continue;
        }
        b.customStatement(
          'UPDATE local_tracks SET read_again = 1 WHERE rowid = ?',
          [r.read<int>('r')],
        );
      }
    });
    await _dropRetiredIndexes();
    await _createKeyIndexes();
  }

  /// v15: artists and albums are told apart by the key of their name, and a
  /// file says more than was read of it (a compilation, what tells it from the
  /// others), so every file is read again by the next run, which has what names
  /// the old ids follow. An album is as old here as its first song.
  ///
  /// Each part can run twice.
  Future<void> _readAllAgain(Migrator m) async {
    await _addMissing(m, localTracks, [
      localTracks.ownerName,
      localTracks.fingerprint,
    ]);
    await _addMissing(m, localPlaylists, [
      localPlaylists.sourcePath,
      localPlaylists.sourceModifiedAt,
    ]);
    await customStatement('UPDATE local_tracks SET read_again = 1');
    await _dropRetiredIndexes();
    await _createIndexes();
    await customStatement(
      'UPDATE local_albums SET date_created = (SELECT MIN(t.added_at) '
      'FROM local_tracks t WHERE t.server_id = local_albums.server_id '
      'AND t.album_id = local_albums.id)',
    );
  }

  /// Opens `local_music.sqlite` in the application support directory,
  /// moving it there from the documents directory first if an older version
  /// left it there ([DatabaseLocation]).
  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'local_music',
      native: const DriftNativeOptions(databasePath: DatabaseLocation.resolve),
    );
  }
}

// ─── Provider ─────────────────────────────────────────────────────────────────

final localMusicDatabaseProvider = Provider<LocalMusicDatabase>((ref) {
  final db = LocalMusicDatabase();
  ref.onDispose(() => db.close());
  return db;
});
