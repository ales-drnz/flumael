import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/random_seeds.dart';

/// The orders of an indexed library's lists, as SQL terms.
///
/// It keeps the seeds of the shuffled lists being paged, so one instance
/// serves every list of a service.
class DbSorts {
  DbSorts(this._db, this._serverId);

  final LocalMusicDatabase _db;
  final String _serverId;

  /// Seeds of the shuffled lists being paged (see [RandomSeeds]).
  final RandomSeeds _randomSeeds = RandomSeeds();

  /// A prime above any rowid a library reaches; the shuffled order is the
  /// rowids multiplied by a seed modulo it: a permutation, the same for
  /// every page of one list. `ORDER BY RANDOM()` would draw again per page.
  static const _shufflePrime = 2147483629;

  /// The seeded order of [table]'s rows for the list named [list].
  Expression<int> _shuffled(String table, String list, int startIndex) {
    final seed = _randomSeeds.seedFor('$_serverId|$list', startIndex);
    return CustomExpression<int>(
      '(($table.rowid * $seed + ${seed ~/ 7}) % $_shufflePrime)',
    );
  }

  /// [sortBy] for a track list. [list] names it for a random order's seed.
  OrderingTerm tracks(
    SortField? sortBy,
    bool descending, {
    String list = 'tracks',
    int startIndex = 0,
  }) {
    final dir = descending ? OrderingMode.desc : OrderingMode.asc;
    return switch (sortBy) {
      SortField.playCount => OrderingTerm(
        expression: _db.localTracks.playCount,
        mode: dir,
      ),
      SortField.lastPlayed => OrderingTerm(
        expression: _db.localTracks.lastPlayedAt,
        mode: dir,
      ),
      SortField.dateAdded => OrderingTerm(
        expression: _db.localTracks.addedAt,
        mode: dir,
      ),
      SortField.year => OrderingTerm(
        expression: _db.localTracks.year,
        mode: dir,
      ),
      SortField.random => OrderingTerm(
        expression: _shuffled('local_tracks', list, startIndex),
      ),
      // By the key, which its index serves: "abba" and "Élan" stand before
      // "Zibaldo".
      SortField.name ||
      null => OrderingTerm(expression: _db.localTracks.titleKey, mode: dir),
    };
  }

  /// Plays of the row of [table] (`local_albums` / `local_artists`), as
  /// an aggregate over its tracks on this server: their total play count,
  /// or the last time one was played. Served by `idx_tracks_server_album` /
  /// `idx_tracks_server_artist`.
  ///
  /// The `+` before a column keeps SQLite from serving the aggregate with the
  /// index on that column, which walks the whole server for each row.
  static Expression<int> _tracksAggregate(
    String table,
    String ownerColumn,
    String aggregate,
  ) => CustomExpression<int>(
    '(SELECT $aggregate FROM local_tracks t '
    'WHERE t.$ownerColumn = $table.id AND t.server_id = $table.server_id)',
  );

  /// [sortBy] for an album list (the albums table alone, or joined with
  /// favourites). [list] names it for a random order's seed.
  OrderingTerm albums(
    SortField? sortBy,
    bool descending, {
    String list = 'albums',
    int startIndex = 0,
  }) {
    final dir = descending ? OrderingMode.desc : OrderingMode.asc;
    return switch (sortBy) {
      SortField.dateAdded => OrderingTerm(
        expression: _db.localAlbums.dateCreated,
        mode: dir,
      ),
      SortField.year => OrderingTerm(
        expression: _db.localAlbums.year,
        mode: dir,
      ),
      SortField.playCount => OrderingTerm(
        expression: _tracksAggregate(
          'local_albums',
          'album_id',
          'COALESCE(SUM(t.play_count), 0)',
        ),
        mode: dir,
      ),
      SortField.lastPlayed => OrderingTerm(
        expression: _tracksAggregate(
          'local_albums',
          'album_id',
          'MAX(+t.last_played_at)',
        ),
        mode: dir,
      ),
      SortField.random => OrderingTerm(
        expression: _shuffled('local_albums', list, startIndex),
      ),
      SortField.name ||
      null => OrderingTerm(expression: _db.localAlbums.nameKey, mode: dir),
    };
  }

  /// [sortBy] for an artist list; orders artists have no data for (a year,
  /// a date added) are by name.
  OrderingTerm artists(
    SortField? sortBy,
    bool descending, {
    required String list,
    int startIndex = 0,
  }) {
    final dir = descending ? OrderingMode.desc : OrderingMode.asc;
    return switch (sortBy) {
      SortField.playCount => OrderingTerm(
        expression: _tracksAggregate(
          'local_artists',
          'artist_id',
          'COALESCE(SUM(t.play_count), 0)',
        ),
        mode: dir,
      ),
      SortField.lastPlayed => OrderingTerm(
        expression: _tracksAggregate(
          'local_artists',
          'artist_id',
          'MAX(t.last_played_at)',
        ),
        mode: dir,
      ),
      SortField.random => OrderingTerm(
        expression: _shuffled('local_artists', list, startIndex),
      ),
      _ => OrderingTerm(expression: _db.localArtists.nameKey, mode: dir),
    };
  }

  /// The `ORDER BY` of a playlist list, whose table the query calls `p`.
  String playlists(
    SortField? sortBy,
    bool descending, {
    required String list,
    int startIndex = 0,
  }) {
    final dir = descending ? 'DESC' : 'ASC';
    return switch (sortBy) {
      SortField.dateAdded => 'p.created_at $dir, p.name_key',
      SortField.random =>
        '((p.rowid * ${_randomSeeds.seedFor('$_serverId|$list', startIndex)}) '
            '% $_shufflePrime)',
      _ => 'p.name_key $dir',
    };
  }

  /// A key naming a list by what narrows it, for [RandomSeeds].
  static String listKey(String kind, List<Object?> narrowing) =>
      '$kind|${narrowing.join('|')}';
}
