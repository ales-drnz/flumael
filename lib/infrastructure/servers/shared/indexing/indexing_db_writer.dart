import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/folder_images.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/folder_names.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/moved_items.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/artist_resolver.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/metadata_extractor.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:path/path.dart' as p;

/// Shared helpers of the indexing: ids, and the index maintenance
/// ([removeMissing], [settleNames], [updateCounts]). The writes go through
/// `IndexingRun` and its [IndexingBatchWriter].
abstract final class IndexingDbWriter {
  // ─── Static helpers ───────────────────────────────────────────────────────

  /// Generates a stable 32-char hex ID from any string.
  static String makeId(String input) =>
      md5.convert(utf8.encode(input)).toString();

  /// Returns null for null, empty, or whitespace-only strings.
  static String? nonEmpty(String? s) {
    if (s == null) return null;
    final trimmed = s.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Extracts a human-readable title from a filename like "03 - Song Name".
  static String titleFromFilename(String fileName) {
    final match = RegExp(r'^(\d+)\s*[-.\s]\s*(.+)$').firstMatch(fileName);
    return match != null ? match.group(2)!.trim() : fileName;
  }

  /// Extracts a track number from a filename like "03 - Song Name".
  static int? trackNumberFromFilename(String fileName) {
    final match = RegExp(r'^(\d+)\s*[-.\s]').firstMatch(fileName);
    return match != null ? int.tryParse(match.group(1)!) : null;
  }

  /// The id of an artist: "OK/KO" and "Ok/Ko" are one, and so is a name whose
  /// accents are written in pieces.
  static String artistIdOf(String serverId, String artist) =>
      makeId(serverId + nameKey(artist));

  static String albumIdOf(String serverId, String artist, String album) =>
      makeId('$serverId${nameKey(artist)}\n${nameKey(album)}');

  /// The id of an album of several artists, which none of them names: where it
  /// is does.
  static String compilationIdOf(String serverId, String folder, String album) =>
      makeId('$serverId\n$folder\n${nameKey(album)}');

  // ─── Index maintenance ────────────────────────────────────────────────────

  /// What the index holds for each file of [serverId], by its path, read once
  /// per run (one query, not one per file).
  static Future<Map<String, IndexedFileState>> loadIndexedFiles(
    LocalMusicDatabase db,
    String serverId,
  ) async {
    final t = db.localTracks;
    final rows =
        await (db.selectOnly(t)
              ..addColumns([
                t.id,
                t.filePath,
                t.title,
                t.artistName,
                t.albumName,
                t.durationMs,
                t.trackNumber,
                t.fingerprint,
                t.fileModifiedAt,
                t.fileSize,
                t.albumId,
                t.artistId,
                t.folderImagePath,
                t.artistFolderImagePath,
                t.readAgain,
              ])
              ..where(t.serverId.equals(serverId)))
            .get();
    return {
      for (final r in rows)
        r.read(t.filePath)!: IndexedFileState(
          id: r.read(t.id)!,
          path: r.read(t.filePath)!,
          title: r.read(t.title)!,
          artist: r.read(t.artistName),
          album: r.read(t.albumName),
          durationMs: r.read(t.durationMs),
          trackNumber: r.read(t.trackNumber),
          fingerprint: r.read(t.fingerprint),
          modifiedAt: r.read(t.fileModifiedAt),
          size: r.read(t.fileSize),
          albumId: r.read(t.albumId),
          artistId: r.read(t.artistId),
          readAgain: r.read(t.readAgain)!,
          images: (
            folder: r.read(t.folderImagePath),
            artistFolder: r.read(t.artistFolderImagePath),
          ),
        ),
    };
  }

  /// The songs of [serverId] whose file is gone, and that did not come back.
  static Future<List<IndexedFileState>> loadRemoved(
    LocalMusicDatabase db,
    String serverId,
  ) async => [
    for (final r in await (db.select(
      db.removedTracks,
    )..where((t) => t.serverId.equals(serverId))).get())
      IndexedFileState(
        id: r.id,
        path: r.filePath,
        title: r.title,
        durationMs: r.durationMs,
        fingerprint: r.fingerprint,
      ),
  ];

  /// Gives the songs that came back their plays, and the day they were added.
  static Future<void> takeBack(LocalMusicDatabase db, String serverId) =>
      db.transaction(() async {
        await db.customStatement(
          'UPDATE local_tracks SET added_at = r.added_at, '
          'play_count = local_tracks.play_count + r.play_count, '
          'last_played_at = COALESCE(local_tracks.last_played_at, '
          'r.last_played_at) FROM removed_tracks r '
          'WHERE local_tracks.server_id = ?1 AND r.server_id = ?1 '
          'AND r.id = local_tracks.id',
          [serverId],
        );
        await db.customStatement(
          'DELETE FROM removed_tracks WHERE server_id = ?1 AND id IN '
          '(SELECT id FROM local_tracks WHERE server_id = ?1)',
          [serverId],
        );
      });

  /// Deletes the tracks of [serverId] whose id is not in [kept] (their files
  /// are gone), their genre links, and then every album, artist and genre
  /// no track points at any more. One transaction. Returns how many tracks
  /// went.
  ///
  /// [kept] holds what a walk did not see for sure, too: never call this after
  /// one that was cancelled or failed.
  ///
  /// Playlists, favourites and the play counts of the surviving tracks are
  /// not touched. A playlist entry of a deleted track stays in its table and
  /// is hidden by the join, so the track comes back in place if the file
  /// does: `removed_tracks` remembers its id and its plays ([takeBack]).
  static Future<int> removeMissing(
    LocalMusicDatabase db,
    String serverId,
    Set<String> kept,
  ) async {
    final t = db.localTracks;
    final missing = [
      for (final r
          in await (db.selectOnly(t)
                ..addColumns([t.id])
                ..where(t.serverId.equals(serverId)))
              .get())
        if (!kept.contains(r.read(t.id))) r.read(t.id)!,
    ];
    await db.transaction(() async {
      for (var i = 0; i < missing.length; i += 500) {
        final chunk = missing.sublist(i, (i + 500).clamp(0, missing.length));
        await _remember(db, serverId, chunk);
        await (db.delete(db.localTrackGenres)..where(
              (g) => g.serverId.equals(serverId) & g.trackId.isIn(chunk),
            ))
            .go();
        await (db.delete(
          db.localTracks,
        )..where((t) => t.serverId.equals(serverId) & t.id.isIn(chunk))).go();
      }
      await removeOrphans(db, serverId);
    });
    return missing.length;
  }

  static Future<void> _remember(
    LocalMusicDatabase db,
    String serverId,
    List<String> ids,
  ) async {
    final rows = await (db.select(
      db.localTracks,
    )..where((t) => t.serverId.equals(serverId) & t.id.isIn(ids))).get();
    await db.batch((b) {
      b
        // The last one that was in a place is the one that may be back there.
        ..deleteWhere(
          db.removedTracks,
          (t) =>
              t.serverId.equals(serverId) &
              t.filePath.isIn([for (final r in rows) r.filePath]),
        )
        ..insertAll(db.removedTracks, [
          for (final r in rows)
            RemovedTracksCompanion.insert(
              serverId: serverId,
              id: r.id,
              filePath: r.filePath,
              title: r.title,
              durationMs: Value(r.durationMs),
              fingerprint: Value(r.fingerprint),
              playCount: r.playCount,
              lastPlayedAt: Value(r.lastPlayedAt),
              addedAt: r.addedAt,
            ),
        ], mode: InsertMode.insertOrReplace);
    });
  }

  /// Genre links, albums, artists and genres that no track of [serverId]
  /// refers to — left behind when a file is deleted or retagged.
  static Future<void> removeOrphans(
    LocalMusicDatabase db,
    String serverId,
  ) async {
    await db.customStatement(
      'DELETE FROM local_track_genres WHERE server_id = ? AND track_id NOT IN '
      '(SELECT id FROM local_tracks WHERE server_id = ?)',
      [serverId, serverId],
    );
    await db.customStatement(
      'DELETE FROM local_albums WHERE server_id = ? AND id NOT IN '
      '(SELECT album_id FROM local_tracks '
      'WHERE server_id = ? AND album_id IS NOT NULL)',
      [serverId, serverId],
    );
    await db.customStatement(
      'DELETE FROM local_artists WHERE server_id = ? AND id NOT IN '
      '(SELECT artist_id FROM local_tracks '
      'WHERE server_id = ? AND artist_id IS NOT NULL)',
      [serverId, serverId],
    );
    await db.customStatement(
      'DELETE FROM local_genres WHERE server_id = ? AND id NOT IN '
      '(SELECT genre_id FROM local_track_genres WHERE server_id = ?)',
      [serverId, serverId],
    );
  }

  /// What several files say in more than one way, once they are all written:
  /// an artist and an album have the spelling most of their tracks have, an
  /// album has an artist only when all of its tracks have the same one, and it
  /// is as old here as its first song.
  static Future<void> settleNames(
    LocalMusicDatabase db,
    String serverId,
  ) async {
    final server = [Variable.withString(serverId)];
    final artists = <String, Map<String, int>>{};
    for (final r
        in await db
            .customSelect(
              'SELECT artist_id, owner_name, COUNT(*) AS n FROM local_tracks '
              'WHERE server_id = ? AND artist_id IS NOT NULL '
              'AND owner_name IS NOT NULL GROUP BY artist_id, owner_name',
              variables: server,
            )
            .get()) {
      final spellings = artists[r.read<String>('artist_id')] ??= {};
      spellings[r.read<String>('owner_name')] = r.read('n');
    }
    final albums = <String, Map<String, int>>{};
    final owners = <String, Set<String?>>{};
    final since = <String, DateTime>{};
    for (final r
        in await db
            .customSelect(
              'SELECT album_id, album_name, artist_id, COUNT(*) AS n, '
              'MIN(added_at) AS added FROM local_tracks '
              'WHERE server_id = ? AND album_id IS NOT NULL AND album_name IS NOT NULL '
              'GROUP BY album_id, album_name, artist_id',
              variables: server,
            )
            .get()) {
      final id = r.read<String>('album_id');
      (albums[id] ??= {}).update(
        r.read('album_name'),
        (n) => n + r.read<int>('n'),
        ifAbsent: () => r.read('n'),
      );
      (owners[id] ??= {}).add(r.readNullable('artist_id'));
      final added = r.read<DateTime>('added');
      final first = since[id];
      if (first == null || added.isBefore(first)) since[id] = added;
    }

    final names = <String, String>{};
    final artistRows = await (db.select(
      db.localArtists,
    )..where((a) => a.serverId.equals(serverId))).get();
    final albumRows = await (db.select(
      db.localAlbums,
    )..where((a) => a.serverId.equals(serverId))).get();
    await db.batch((b) {
      for (final a in artistRows) {
        final name = names[a.id] = _commonest(artists[a.id]) ?? a.name;
        if (name == a.name) continue;
        b.update(
          db.localArtists,
          LocalArtistsCompanion(
            name: Value(name),
            nameKey: Value(nameKey(name)),
          ),
          where: (t) => t.serverId.equals(serverId) & t.id.equals(a.id),
        );
      }
      for (final a in albumRows) {
        final name = _commonest(albums[a.id]) ?? a.name;
        final owner = owners[a.id];
        final whose = owner == null || owner.length != 1 ? null : owner.single;
        final artist = whose == null
            ? ArtistResolver.several
            : names[whose] ?? a.artistName;
        final added = since[a.id] ?? a.dateCreated;
        if (name == a.name &&
            whose == a.artistId &&
            artist == a.artistName &&
            added == a.dateCreated) {
          continue;
        }
        b.update(
          db.localAlbums,
          LocalAlbumsCompanion(
            name: Value(name),
            nameKey: Value(nameKey(name)),
            artistId: Value(whose),
            artistName: Value(artist),
            artistKey: Value(nameKey(artist ?? '')),
            dateCreated: Value(added),
          ),
          where: (t) => t.serverId.equals(serverId) & t.id.equals(a.id),
        );
      }
    });
  }

  /// Of as many, the first by letter: the same whatever order they came in.
  static String? _commonest(Map<String, int>? spellings) {
    if (spellings == null || spellings.isEmpty) return null;
    return spellings.entries
        .reduce(
          (a, b) =>
              b.value > a.value ||
                  b.value == a.value && b.key.compareTo(a.key) < 0
              ? b
              : a,
        )
        .key;
  }

  /// Updates album track counts and artist album counts after indexing.
  ///
  /// COUNT(DISTINCT) leaves out the tracks without an album by itself. An
  /// `album_id IS NOT NULL`, or the column without its `+`, has SQLite walk
  /// the album index of the whole server for each artist.
  static Future<void> updateCounts(
    LocalMusicDatabase db,
    String serverId,
  ) async {
    await db.customStatement(
      '''
      UPDATE local_albums
      SET track_count = (
        SELECT COUNT(*) FROM local_tracks
        WHERE local_tracks.album_id = local_albums.id
          AND local_tracks.server_id = local_albums.server_id
      )
      WHERE local_albums.server_id = ?
    ''',
      [serverId],
    );

    await db.customStatement(
      '''
      UPDATE local_artists
      SET album_count = (
        SELECT COUNT(DISTINCT +album_id) FROM local_tracks
        WHERE local_tracks.artist_id = local_artists.id
          AND local_tracks.server_id = local_artists.server_id
      )
      WHERE local_artists.server_id = ?
    ''',
      [serverId],
    );
  }
}

/// What the index remembers about a file, to tell whether it changed.
class IndexedFileState {
  final String id;
  final String path;
  final String title;
  final String? artist;
  final String? album;
  final int? durationMs;
  final int? trackNumber;
  final String? fingerprint;
  final DateTime? modifiedAt;
  final int? size;
  final String? albumId;
  final String? artistId;
  final TrackImages images;

  /// To be read whether it changed or not.
  final bool readAgain;

  const IndexedFileState({
    required this.id,
    required this.path,
    required this.title,
    this.artist,
    this.album,
    this.durationMs,
    this.trackNumber,
    this.fingerprint,
    this.modifiedAt,
    this.size,
    this.albumId,
    this.artistId,
    this.images = (folder: null, artistFolder: null),
    this.readAgain = false,
  });

  /// What tells this file from the others wherever it is, or null when too
  /// little is known of it.
  String? get mark =>
      fingerprint ??
      markOf(
        size: size,
        title: title,
        artist: artist,
        album: album,
        durationMs: durationMs,
        trackNumber: trackNumber,
      );

  /// For a file read before fingerprints were kept.
  static String? markOf({
    required int? size,
    required String title,
    required String? artist,
    required String? album,
    required int? durationMs,
    required int? trackNumber,
  }) => size == null || durationMs == null
      ? null
      : [size, durationMs, trackNumber, title, artist, album].join('\n');

  /// Whether a file now [modifiedAt] / [size] differs from this entry.
  ///
  /// Compared at whole seconds: Drift stores a `DateTime` as Unix seconds,
  /// so a file's millisecond mtime never equals what came back from the
  /// table. Any difference counts, not only a newer time — a file restored
  /// from a backup is older and still different.
  bool differsFrom({DateTime? modifiedAt, int? size}) {
    final stored = this.modifiedAt;
    if (stored == null || modifiedAt == null) return true;
    if (stored.millisecondsSinceEpoch ~/ 1000 !=
        modifiedAt.millisecondsSinceEpoch ~/ 1000) {
      return true;
    }
    return size != null && this.size != null && size != this.size;
  }
}

/// One track row, with the album, artist and genre it implies.
class IndexedTrack {
  final String filePath;
  final String title;
  final String primaryArtist;
  final String displayArtist;
  final String albumName;
  final String artistId;
  final String albumId;

  /// An album of several artists: this one is not its own.
  final bool compilation;

  /// The artist the ids were made of before, when it was another.
  final String? legacyArtist;
  final int? trackNumber;
  final int? discNumber;
  final int? year;
  final String? releaseDate;
  final String? composer;
  final int? durationMs;
  final int? sampleRate;
  final int? bitDepth;
  final int? channels;
  final int? bitrate;
  final String? genreName;
  final String? genreId;
  final String ext;
  final String? folderImagePath;
  final String? artistFolderImagePath;
  final int? fileSize;
  final DateTime? fileModifiedAt;
  final String? fingerprint;

  /// The file was not given: a network that dropped, a permission it lacks. All
  /// this says comes from the names, and the next run reads the file.
  final bool unread;

  const IndexedTrack({
    required this.filePath,
    required this.title,
    required this.primaryArtist,
    required this.displayArtist,
    required this.albumName,
    required this.artistId,
    required this.albumId,
    this.compilation = false,
    this.legacyArtist,
    this.trackNumber,
    this.discNumber,
    this.year,
    this.releaseDate,
    this.composer,
    this.durationMs,
    this.sampleRate,
    this.bitDepth,
    this.channels,
    this.bitrate,
    this.genreName,
    this.genreId,
    required this.ext,
    this.folderImagePath,
    this.artistFolderImagePath,
    this.fileSize,
    this.fileModifiedAt,
    this.fingerprint,
    this.unread = false,
  });

  /// What [meta] says of the file at [filePath], and where it is silent the
  /// [folders] it is in, counted from the library's own.
  factory IndexedTrack.of({
    required String serverId,
    required String filePath,
    required List<String> folders,
    required AudioMetadata meta,
    String? fingerprint,
    TrackImages images = (folder: null, artistFolder: null),
    int? fileSize,
    DateTime? fileModifiedAt,
    bool unread = false,
  }) {
    const nonEmpty = IndexingDbWriter.nonEmpty;
    final fileName = p.basenameWithoutExtension(filePath);
    final names = FolderNames.of(folders);
    final artist = ArtistResolver.resolvePrimary(
      albumArtist: meta.albumArtist,
      trackArtist: meta.artist,
      folderArtist: names.artist,
    );
    final ownArtist = nonEmpty(meta.albumArtist) == null;
    // Whose it was, when only the track's artist said it and was cut shorter.
    final legacy = ownArtist && nonEmpty(meta.artist) != null
        ? ArtistResolver.legacyPrimary(meta.artist!.trim())
        : artist;
    final album =
        nonEmpty(meta.album) ?? nonEmpty(names.album) ?? 'Unknown Album';
    final compilation = meta.compilation && ownArtist;
    final genre = nonEmpty(nonEmpty(meta.genre)?.split('/').first);
    return IndexedTrack(
      filePath: filePath,
      title:
          nonEmpty(meta.title) ?? IndexingDbWriter.titleFromFilename(fileName),
      primaryArtist: artist,
      displayArtist: ArtistResolver.resolveDisplay(
        trackArtist: meta.artist,
        albumArtist: meta.albumArtist,
        folderArtist: names.artist,
      ),
      albumName: album,
      artistId: IndexingDbWriter.artistIdOf(serverId, artist),
      albumId: compilation
          ? IndexingDbWriter.compilationIdOf(serverId, names.albumFolder, album)
          : IndexingDbWriter.albumIdOf(serverId, artist, album),
      compilation: compilation,
      legacyArtist: legacy == artist ? null : legacy,
      trackNumber:
          meta.trackNumber ??
          IndexingDbWriter.trackNumberFromFilename(fileName),
      discNumber: meta.discNumber ?? names.disc,
      year: meta.year,
      releaseDate: meta.releaseDate,
      composer: meta.composer,
      durationMs: meta.durationMs,
      sampleRate: meta.sampleRate,
      bitDepth: meta.bitDepth,
      channels: meta.channels,
      bitrate: meta.bitrate,
      genreName: genre,
      genreId: genre == null
          ? null
          : IndexingDbWriter.makeId(serverId + nameKey(genre)),
      ext: p.extension(filePath).replaceFirst('.', '').toLowerCase(),
      folderImagePath: images.folder,
      artistFolderImagePath: images.artistFolder,
      fileSize: fileSize,
      fileModifiedAt: fileModifiedAt,
      fingerprint: fingerprint,
      unread: unread,
    );
  }

  /// As [IndexedFileState.markOf].
  String? get mark => IndexedFileState.markOf(
    size: fileSize,
    title: title,
    artist: displayArtist,
    album: albumName,
    durationMs: durationMs,
    trackNumber: trackNumber,
  );
}

/// A track about to be written under [id]. [same] when its file is the one the
/// index knows by it, unchanged: whatever is said of it anew is only read in
/// another way. [addedAt] counts for a row that is not there yet.
typedef IndexedRow = ({
  String id,
  IndexedTrack track,
  bool same,
  DateTime addedAt,
});

/// Collects indexed tracks and writes them [batchSize] at a time, each
/// batch in one transaction.
///
/// A transaction per track would be five statements and a commit each. The
/// album, artist and genre rows are written once per run unless what they
/// say changes.
///
/// The track upsert names only the columns indexing knows, so `play_count`,
/// `last_played_at` and `added_at` survive a re-read of the file.
class IndexingBatchWriter {
  final LocalMusicDatabase _db;
  final String _serverId;
  final int batchSize;

  final List<IndexedRow> _pending = [];
  final Map<String, Object?> _written = {};
  Future<void> _chain = Future<void>.value();

  IndexingBatchWriter(this._db, this._serverId, {this.batchSize = 250});

  void add(IndexedRow row) => _pending.add(row);

  /// Writes the pending tracks when a batch is full.
  Future<void> flushIfFull() => _pending.length >= batchSize ? flush() : _chain;

  /// Writes everything pending. Flushes run one after another, never
  /// overlapping, whoever calls them.
  Future<void> flush() {
    if (_pending.isEmpty) return _chain;
    final rows = List<IndexedRow>.of(_pending);
    _pending.clear();
    final next = _chain.then((_) => write(rows));
    _chain = next.catchError((Object _) {});
    return next;
  }

  /// Whether [key]'s row must be (re)written; remembers [value].
  bool _changed(String key, Object? value) {
    if (_written.containsKey(key) && _written[key] == value) return false;
    _written[key] = value;
    return true;
  }

  /// Writes [rows] at once, in one transaction.
  Future<void> write(List<IndexedRow> rows) async {
    final db = _db;
    final serverId = _serverId;
    final ids = [for (final r in rows) r.id];
    await db.transaction(() async {
      // With the tracks themselves: a run cut short here loses neither.
      await MovedItemsFollower(db, serverId).note(rows);
      await db.batch((b) {
        for (final (:id, track: t, same: _, :addedAt) in rows) {
          final row = LocalTracksCompanion.insert(
            id: id,
            serverId: serverId,
            filePath: t.filePath,
            title: t.title,
            titleKey: Value(nameKey(t.title)),
            namesKey: Value(nameKey('${t.displayArtist}\n${t.albumName}')),
            readAgain: const Value(false),
            albumId: Value(t.albumId),
            artistId: Value(t.artistId),
            artistName: Value(t.displayArtist),
            albumName: Value(t.albumName),
            trackNumber: Value(t.trackNumber),
            discNumber: Value(t.discNumber),
            year: Value(t.year),
            releaseDate: Value(t.releaseDate),
            composer: Value(t.composer),
            durationMs: Value(t.durationMs),
            sampleRate: Value(t.sampleRate),
            bitDepth: Value(t.bitDepth),
            channels: Value(t.channels),
            bitrate: Value(t.bitrate),
            codec: Value(t.ext.isEmpty ? null : t.ext),
            container: Value(t.ext.isEmpty ? null : t.ext),
            folderImagePath: Value(t.folderImagePath),
            artistFolderImagePath: Value(t.artistFolderImagePath),
            fileSize: Value(t.fileSize),
            // Without a time a file always reads as changed.
            fileModifiedAt: Value(t.unread ? null : t.fileModifiedAt),
            ownerName: Value(t.primaryArtist),
            fingerprint: Value(t.fingerprint),
          );
          b.insert(
            db.localTracks,
            row.copyWith(addedAt: Value(addedAt)),
            onConflict: DoUpdate((_) => row),
          );
        }

        for (final (id: _, track: t, same: _, :addedAt) in rows) {
          if (_changed('artist:${t.artistId}', t.primaryArtist)) {
            b.insert(
              db.localArtists,
              LocalArtistsCompanion.insert(
                id: t.artistId,
                serverId: serverId,
                name: t.primaryArtist,
                nameKey: Value(nameKey(t.primaryArtist)),
              ),
              onConflict: DoUpdate(
                (_) => LocalArtistsCompanion(
                  name: Value(t.primaryArtist),
                  nameKey: Value(nameKey(t.primaryArtist)),
                ),
              ),
            );
          }
          final album = (
            t.albumName,
            t.compilation ? null : t.artistId,
            t.compilation ? ArtistResolver.several : t.primaryArtist,
            t.year,
          );
          if (_changed('album:${t.albumId}', album)) {
            b.insert(
              db.localAlbums,
              LocalAlbumsCompanion.insert(
                id: t.albumId,
                serverId: serverId,
                name: t.albumName,
                nameKey: Value(nameKey(t.albumName)),
                artistKey: Value(nameKey(album.$3)),
                artistId: Value(album.$2),
                artistName: Value(album.$3),
                year: Value(t.year),
                dateCreated: Value(addedAt),
              ),
              onConflict: DoUpdate(
                (_) => LocalAlbumsCompanion(
                  name: Value(t.albumName),
                  nameKey: Value(nameKey(t.albumName)),
                  artistKey: Value(nameKey(album.$3)),
                  artistId: Value(album.$2),
                  artistName: Value(album.$3),
                  year: Value(t.year),
                ),
              ),
            );
          }
          final genreId = t.genreId;
          final genreName = t.genreName;
          if (genreId != null &&
              genreName != null &&
              _changed('genre:$genreId', genreName)) {
            b.insert(
              db.localGenres,
              LocalGenresCompanion.insert(
                id: genreId,
                serverId: serverId,
                name: genreName,
                nameKey: Value(nameKey(genreName)),
              ),
              onConflict: DoUpdate(
                (_) => LocalGenresCompanion(
                  name: Value(genreName),
                  nameKey: Value(nameKey(genreName)),
                ),
              ),
            );
          }
        }

        // A re-read file may carry a different genre now: replace its links.
        b.deleteWhere(
          db.localTrackGenres,
          (g) => g.serverId.equals(serverId) & g.trackId.isIn(ids),
        );
        b.insertAll(db.localTrackGenres, [
          for (final (:id, track: t, same: _, addedAt: _) in rows)
            if (t.genreId != null)
              LocalTrackGenresCompanion.insert(
                trackId: id,
                genreId: t.genreId!,
                serverId: serverId,
              ),
        ], mode: InsertMode.insertOrIgnore);
      });
    });
  }
}

/// Per-file failures of a run, reported once at the end instead of one
/// line per file, which would flood the log on an unreadable share.
class IndexingErrors {
  final String source;
  int count = 0;
  Object? _first;
  StackTrace? _firstStack;
  String? _firstWhere;

  IndexingErrors(this.source);

  void add(Object error, StackTrace stack, String where) {
    count++;
    if (_first == null) {
      _first = error;
      _firstStack = stack;
      _firstWhere = where;
    }
  }

  /// Reports what was collected, once, and clears it.
  void flush() {
    final first = _first;
    if (first == null) return;
    ErrorReporter.report(
      first,
      _firstStack,
      source: source,
      context: count == 1
          ? 'indexing $_firstWhere'
          : 'indexing $_firstWhere and ${count - 1} more files',
    );
    count = 0;
    _first = null;
    _firstStack = null;
    _firstWhere = null;
  }
}

/// Passes progress on at most every [interval] (~10 Hz), plus the last
/// step. Each update is a new state for every widget watching the indexing;
/// per file, a 10,000-track library rebuilt them 10,000 times.
class IndexingProgressThrottle {
  final IndexingProgressCallback _emit;
  final Duration interval;
  final Stopwatch _clock = Stopwatch()..start();
  Duration? _last;

  IndexingProgressThrottle(
    this._emit, {
    this.interval = const Duration(milliseconds: 100),
  });

  void call({
    required int scanned,
    required int total,
    String? currentFile,
    bool force = false,
  }) {
    final now = _clock.elapsed;
    final isLast = total > 0 && scanned >= total;
    if (!force && !isLast && _last != null && now - _last! < interval) return;
    _last = now;
    _emit(scanned: scanned, total: total, currentFile: currentFile);
  }
}
