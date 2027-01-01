import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/models/listening_stats.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/shared/services/error_reporter.dart';

/// Owns the `play_events` table — the device-local listening log the For You
/// feed is derived from.
///
/// The store is deliberately thin: it writes rows, reads a bounded recent
/// window back as pure-Dart [PlayEvent]s, and enforces retention. All the
/// interpretation (decay, clustering, scoring) lives downstream in
/// `TasteProfile`, which never sees a database.
///
/// **Server scoping** mirrors `AlbumSnapshotStore`, and the asymmetry there is
/// deliberate here too: reads tolerate having no active server (startup runs
/// before one is connected, and "no history yet" is the right answer), writes
/// refuse it. A play with no server has no correct destination, and silently
/// dropping it would be worse than loud — the history would develop holes
/// nobody could explain later.
///
/// Not thread-safe and not meant to be: owned by a single provider.
class PlayEventStore {
  /// Hard cap on rows kept per server. Well past what any taste profile
  /// needs; it exists so a machine left playing for years doesn't grow the
  /// database without bound.
  static const int maxEventsPerServer = 20000;

  /// Rows older than this are dropped. Eighteen months keeps a full
  /// "Rediscover" horizon (which looks back a year) with room to spare.
  static const Duration retention = Duration(days: 540);

  /// How many events the profile pass loads. Decay makes anything past this
  /// numerically irrelevant, and it bounds the pure-Dart aggregation cost
  /// regardless of how large the table has grown.
  static const int profileWindowSize = 8000;

  /// Retention runs every N writes rather than on every one. Same reasoning
  /// as `DownloadService.enforceAutoSave`: the per-write cost has to stay
  /// near zero, because this runs on every track change. The first one runs
  /// it too: on a phone the app is closed long before the Nth.
  static const int _pruneEvery = 250;

  /// How many writes make a new "revision". The feed's freshness key includes
  /// this, so it regenerates after a listening session rather than after
  /// every single track.
  static const int revisionEvery = 12;

  final LocalMusicDatabase _db;

  /// Resolves the active server id, or null when none is connected. A
  /// callback rather than a stored value because the active server changes
  /// underneath the store.
  final String? Function() _resolveServerId;

  int _writesSincePrune = _pruneEvery;
  int _writesSinceRevision = 0;

  PlayEventStore(this._db, this._resolveServerId);

  String? get _serverIdOrNull => _resolveServerId();

  String get _requireServerId {
    final id = _serverIdOrNull;
    if (id == null) {
      throw StateError('PlayEventStore written with no active server');
    }
    return id;
  }

  /// Records one listen.
  ///
  /// Returns true when this write crossed a revision boundary, which the
  /// caller uses to decide whether to nudge the feed. The store does not
  /// reach back into Riverpod itself — same rule as `AlbumSnapshotStore`,
  /// which returns whether anything changed and lets the owner notify.
  Future<bool> record(PlayEvent event) async {
    final serverId = _requireServerId;

    await _db
        .into(_db.playEvents)
        .insert(
          PlayEventsCompanion.insert(
            serverId: serverId,
            trackId: event.trackId,
            title: Value(event.title),
            albumId: Value(event.albumId),
            artistId: Value(event.artistId),
            artistName: Value(event.artistName),
            genres: Value(event.genres.join('|')),
            productionYear: Value(event.productionYear),
            startedAt: event.startedAt,
            playedMs: Value(event.playedMs),
            durationMs: Value(event.durationMs),
            completed: Value(event.completed),
            skipped: Value(event.skipped),
          ),
        );

    if (++_writesSincePrune >= _pruneEvery) {
      _writesSincePrune = 0;
      // Fire-and-forget: retention is housekeeping and must never make the
      // caller — which sits on the track-change path — wait on it.
      unawaited(prune());
    }

    if (++_writesSinceRevision >= revisionEvery) {
      _writesSinceRevision = 0;
      return true;
    }
    return false;
  }

  /// Writes [event] over the row of the same listen, which has gone on since.
  /// Returns false when there is none.
  Future<bool> revise(PlayEvent event) async {
    final serverId = _requireServerId;
    final rows =
        await (_db.update(_db.playEvents)..where(
              (e) =>
                  e.serverId.equals(serverId) &
                  e.trackId.equals(event.trackId) &
                  e.startedAt.equals(event.startedAt),
            ))
            .write(
              PlayEventsCompanion(
                // Private for a part of it, it stays without its name.
                title: event.title == null
                    ? const Value(null)
                    : const Value.absent(),
                playedMs: Value(event.playedMs),
                completed: Value(event.completed),
                skipped: Value(event.skipped),
              ),
            );
    return rows > 0;
  }

  /// The most recent [limit] events for the active server, newest first.
  ///
  /// Returns empty when no server is connected — see the class docstring on
  /// why reads tolerate that and writes don't.
  Future<List<PlayEvent>> recentEvents({
    int limit = profileWindowSize,
    Duration? window,
  }) async {
    final serverId = _serverIdOrNull;
    if (serverId == null) return const [];

    final query = _db.select(_db.playEvents)
      ..where((e) => e.serverId.equals(serverId));
    if (window != null) {
      final cutoff = DateTime.now().subtract(window);
      query.where((e) => e.startedAt.isBiggerOrEqualValue(cutoff));
    }
    query
      ..orderBy([(e) => OrderingTerm.desc(e.startedAt)])
      ..limit(limit);

    final rows = await query.get();
    return rows.map(_toEvent).toList(growable: false);
  }

  /// Total rows held for the active server. Used by the cold-start check —
  /// below a handful of events there is no taste to speak of and the feed
  /// falls back to library-shape signals.
  Future<int> countEvents() async {
    final serverId = _serverIdOrNull;
    if (serverId == null) return 0;
    final count = _db.playEvents.id.count();
    final row =
        await (_db.selectOnly(_db.playEvents)
              ..addColumns([count])
              ..where(_db.playEvents.serverId.equals(serverId)))
            .getSingle();
    return row.read(count) ?? 0;
  }

  /// How long a track is heard before it is a listen in the statistics, the
  /// same 30 s after which a friend is told of it.
  static const Duration listenFrom = Duration(seconds: 30);

  /// A row that is a listen: not a skip, and heard for [listenFrom] or to
  /// its end, which a short interlude reaches sooner.
  static final String _isListen =
      '(skipped = 0 AND (completed = 1 OR played_ms >= '
      '${listenFrom.inMilliseconds}))';

  /// The last [limit] listens of the active server, newest first, again with
  /// each new one. A private session's have no title, and are left out.
  Stream<List<PlayEvent>> watchListens({required int limit}) {
    final serverId = _serverIdOrNull;
    if (serverId == null) return Stream.value(const []);
    return _db
        .customSelect(
          'SELECT * FROM play_events WHERE server_id = ? '
          'AND title IS NOT NULL AND $_isListen '
          'ORDER BY started_at DESC, id DESC LIMIT ?',
          variables: [Variable<String>(serverId), Variable<int>(limit)],
          readsFrom: {_db.playEvents},
        )
        .watch()
        .map(
          (rows) => [
            for (final r in rows) _toEvent(_db.playEvents.map(r.data)),
          ],
        );
  }

  /// How many listens are remembered of [servers]: what erasing them loses.
  Future<int> countListens(List<String> servers) async {
    if (servers.isEmpty) return 0;
    final row = await _db
        .customSelect(
          'SELECT COUNT(*) AS n FROM play_events '
          'WHERE server_id IN (${List.filled(servers.length, '?').join(', ')}) '
          'AND $_isListen',
          variables: [for (final id in servers) Variable<String>(id)],
          readsFrom: {_db.playEvents},
        )
        .getSingle();
    return row.read<int>('n');
  }

  /// A listen's time: `played_ms` is what was heard of it, never more than
  /// its length.
  static const String _ms =
      'MIN(played_ms, COALESCE(NULLIF(duration_ms, 0), played_ms))';

  /// How much is in the listens `l`.
  static const String _figures =
      'SELECT COUNT(*) AS plays, COALESCE(SUM(ms), 0) AS ms, '
      'COUNT(DISTINCT track_id) AS tracks, '
      // A room's listens have the artist's name alone.
      'COUNT(DISTINCT COALESCE(artist_id, (SELECT k.artist_id FROM l k '
      'WHERE k.artist_name = l.artist_name AND k.artist_id IS NOT NULL '
      'LIMIT 1), artist_name)) AS artists FROM l';

  /// How much the active server's log holds, from its first listen on: what
  /// [clearHistory] erases.
  Future<({int plays, Duration time, int tracks, int artists})> total() async {
    final row = await _db
        .customSelect(
          'WITH l AS (SELECT *, $_ms AS ms FROM play_events '
          'WHERE server_id = ? AND $_isListen) $_figures',
          variables: [Variable<String>(_serverIdOrNull ?? '')],
          readsFrom: {_db.playEvents},
        )
        .getSingle();
    return (
      plays: row.read<int>('plays'),
      time: Duration(milliseconds: row.read<int>('ms')),
      tracks: row.read<int>('tracks'),
      artists: row.read<int>('artists'),
    );
  }

  /// What the active server's log says about [period], up to [now]: the
  /// figures, the chart and the [top] most listened of each kind. Only what
  /// counts as a listen is in any of them. Nothing at all with no server.
  Future<ListeningStats> stats(
    ListeningPeriod period, {
    DateTime? now,
    int top = 5,
    int topGenres = 8,
  }) async {
    final serverId = _serverIdOrNull;
    final end = now ?? DateTime.now();
    final starts = period.bars(end);
    if (serverId == null) return ListeningStats(period: period);
    final server = Variable<String>(serverId);
    Variable<DateTime> at(DateTime t) => Variable<DateTime>(t);

    Future<List<QueryRow>> read(String sql, List<Variable> args) => _db
        .customSelect(sql, variables: args, readsFrom: {_db.playEvents})
        .get();

    // The period's listens, for the queries that rank them.
    final listens =
        'WITH l AS (SELECT *, $_ms AS ms FROM play_events '
        'WHERE server_id = ? AND started_at >= ? AND started_at <= ? '
        'AND $_isListen) ';
    final within = [server, at(starts.first), at(end)];

    Future<List<ListenedItem>> ranked(String column, String order) async {
      final rows = await read(
        '$listens SELECT $column AS item, COUNT(*) AS plays, SUM(ms) AS ms '
        "FROM l WHERE $column IS NOT NULL AND $column <> '' "
        // A room's track is the host's: its id names nothing here.
        "AND track_id NOT LIKE 'room:%' "
        'GROUP BY $column ORDER BY $order, MAX(started_at) DESC LIMIT ?',
        [...within, Variable<int>(top)],
      );
      return [
        for (final r in rows)
          ListenedItem(
            id: r.read<String>('item'),
            plays: r.read<int>('plays'),
            time: Duration(milliseconds: r.read<int>('ms')),
          ),
      ];
    }

    // The stretch as long as this one just before it, up to the same time
    // of the day.
    final days = period.days;
    final beforeStart = days == null
        ? null
        : DateTime(end.year, end.month, end.day - 2 * days + 1);
    final beforeEnd = days == null
        ? null
        : DateTime(
            end.year,
            end.month,
            end.day - days,
            end.hour,
            end.minute,
            end.second,
          );

    final (
      figures,
      first,
      before,
      bars,
      artists,
      albums,
      tracks,
      genres,
    ) = await (
      read('$listens $_figures', within),
      // Any row says how far back the log goes; only a listen makes it
      // more than empty.
      read(
        'SELECT MIN(started_at) AS first, '
        'MAX($_isListen) AS listened '
        'FROM play_events WHERE server_id = ?',
        [server],
      ),
      beforeStart == null
          ? Future.value(const <QueryRow>[])
          : read(
              'SELECT COALESCE(SUM($_ms), 0) AS ms FROM play_events '
              'WHERE server_id = ? AND started_at >= ? '
              'AND started_at <= ? AND $_isListen',
              [server, at(beforeStart), at(beforeEnd!)],
            ),
      // Each bar's edges are given, so its days are the user's own.
      read(
        'WITH bar(i, lo, hi) AS (VALUES '
        '${List.filled(starts.length, '(?, ?, ?)').join(', ')}) '
        'SELECT bar.i AS i, SUM($_ms) AS ms FROM bar JOIN play_events e '
        'ON e.server_id = ? AND e.started_at >= bar.lo '
        'AND e.started_at < bar.hi AND e.started_at <= ? '
        'WHERE $_isListen GROUP BY bar.i',
        [
          for (final (i, s) in starts.indexed) ...[
            Variable<int>(i),
            at(s),
            at(
              i + 1 < starts.length
                  ? starts[i + 1]
                  : end.add(const Duration(days: 1)),
            ),
          ],
          server,
          at(end),
        ],
      ),
      ranked('artist_id', 'SUM(ms) DESC'),
      ranked('album_id', 'SUM(ms) DESC'),
      ranked('track_id', 'COUNT(*) DESC, SUM(ms) DESC'),
      read(
        "$listens SELECT genres, SUM(ms) AS ms FROM l WHERE genres <> '' "
        'GROUP BY genres',
        within,
      ),
    ).wait;

    final heard = List.filled(starts.length, 0);
    for (final r in bars) {
      heard[r.read<int>('i')] = r.read<int>('ms');
    }
    final byGenre = <String, int>{};
    for (final r in genres) {
      final ms = r.read<int>('ms');
      for (final g in r.read<String>('genres').split('|').toSet()) {
        if (g.isNotEmpty) byGenre[g] = (byGenre[g] ?? 0) + ms;
      }
    }
    final names = byGenre.keys.toList()
      ..sort((a, b) {
        final c = byGenre[b]!.compareTo(byGenre[a]!);
        return c != 0 ? c : a.compareTo(b);
      });
    final all = figures.single;
    final oldest = first.single.readNullable<DateTime>('first');
    return ListeningStats(
      period: period,
      everListened: (first.single.readNullable<int>('listened') ?? 0) == 1,
      time: Duration(milliseconds: all.read<int>('ms')),
      plays: all.read<int>('plays'),
      artists: all.read<int>('artists'),
      tracks: all.read<int>('tracks'),
      before:
          beforeStart == null || oldest == null || oldest.isAfter(beforeStart)
          ? null
          : Duration(milliseconds: before.single.read<int>('ms')),
      bars: [
        for (final (i, s) in starts.indexed)
          (start: s, time: Duration(milliseconds: heard[i])),
      ],
      topArtists: artists,
      topAlbums: albums,
      topTracks: tracks,
      genres: names.take(topGenres).toList(),
    );
  }

  /// Drops everything older than [retention], then trims the active server
  /// back to [maxEventsPerServer] newest rows.
  ///
  /// Best-effort: a failure here is housekeeping noise, not a reason to
  /// surface an error to a user who was only trying to play a song.
  Future<void> prune() async {
    final serverId = _serverIdOrNull;
    if (serverId == null) return;
    try {
      final cutoff = DateTime.now().subtract(retention);
      await (_db.delete(_db.playEvents)..where(
            (e) =>
                e.serverId.equals(serverId) &
                e.startedAt.isSmallerThanValue(cutoff),
          ))
          .go();

      // Row-count trim. Deleting "everything below the id of the Nth newest
      // row" is one statement and, because ids are monotonic, equivalent to
      // "keep the N newest" without a second pass to collect ids.
      await _db.customStatement(
        'DELETE FROM play_events WHERE server_id = ? AND id NOT IN ('
        'SELECT id FROM play_events WHERE server_id = ? '
        'ORDER BY started_at DESC LIMIT ?)',
        [serverId, serverId, maxEventsPerServer],
      );
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'for-you',
        key: 'play-events-prune',
        context: 'pruning the listening history',
      );
    }
  }

  /// Erases the active server's listening history. Exposed in the settings: the
  /// app keeps a record of what the user listens to, so it offers a way to
  /// throw it away.
  Future<void> clearHistory() async {
    final serverId = _serverIdOrNull;
    if (serverId == null) return;
    await (_db.delete(
      _db.playEvents,
    )..where((e) => e.serverId.equals(serverId))).go();
    reset();
  }

  // The purge of a removed server does not come through here: it deletes from
  // `play_events` with every other per-server table, in one batch
  // (`purgeServerData`).

  /// Resets the write counters. Call on server change — the counters are
  /// about "how much has happened since we last pruned/nudged", and that
  /// question restarts with a new server, whose first write prunes.
  void reset() {
    _writesSincePrune = _pruneEvery;
    _writesSinceRevision = 0;
  }

  static PlayEvent _toEvent(PlayEventRow row) => PlayEvent(
    trackId: row.trackId,
    title: row.title,
    albumId: row.albumId,
    artistId: row.artistId,
    artistName: row.artistName,
    genres: row.genres.isEmpty
        ? const []
        : row.genres.split('|').where((g) => g.isNotEmpty).toList(),
    productionYear: row.productionYear,
    startedAt: row.startedAt,
    playedMs: row.playedMs,
    durationMs: row.durationMs,
    completed: row.completed,
    skipped: row.skipped,
  );
}
