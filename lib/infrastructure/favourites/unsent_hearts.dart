import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A favourite added, or let go, that its server was not told of.
typedef UnsentHeart = ({MediaEntity item, bool favourite, DateTime changedAt});

final unsentHeartsProvider = Provider<UnsentHeartStore>((ref) {
  final hearts = UnsentHeartStore(ref.watch(localMusicDatabaseProvider));
  ref.onDispose(hearts._dispose);
  return hearts;
});

/// The favourites changed while their server did not answer, one row for each
/// item: only the last word on it counts. `UnsentHeartsSender` tells of them.
class UnsentHeartStore {
  UnsentHeartStore(this._db);

  final LocalMusicDatabase _db;

  /// The items of each server known to have a row.
  final Map<String, Set<String>> _waiting = {};

  final StreamController<bool> _answers = StreamController.broadcast();

  /// True each time a server took a change, false when one has to wait.
  Stream<bool> get answers => _answers.stream;

  bool waits(String serverId, String id) =>
      _waiting[serverId]?.contains(id) ?? false;

  /// What [serverId] is to be told, the oldest first.
  Future<List<UnsentHeart>> of(String serverId) async {
    final rows =
        await (_db.select(_db.unsentHearts)
              ..where((t) => t.serverId.equals(serverId))
              ..orderBy([(t) => OrderingTerm.asc(t.changedAt)]))
            .get();
    if (rows.isNotEmpty) {
      (_waiting[serverId] ??= {}).addAll(rows.map((r) => r.itemId));
    }
    return [for (final r in rows) _heart(r)];
  }

  Future<UnsentHeart?> one(String serverId, String id) async {
    final row =
        await (_db.select(_db.unsentHearts)
              ..where((t) => t.serverId.equals(serverId) & t.itemId.equals(id)))
            .getSingleOrNull();
    return row == null ? null : _heart(row);
  }

  static UnsentHeart _heart(UnsentHeartRow r) => (
    item: MediaEntity.fromJson(jsonDecode(r.itemJson) as Map<String, dynamic>),
    favourite: r.favourite,
    changedAt: r.changedAt,
  );

  /// Keeps that [item] is a favourite of [serverId], or no longer, until the
  /// server hears of it.
  Future<void> keep(
    String serverId,
    MediaEntity item, {
    required bool favourite,
  }) async {
    await _db
        .into(_db.unsentHearts)
        .insertOnConflictUpdate(
          UnsentHeartsCompanion.insert(
            serverId: serverId,
            itemId: item.id,
            favourite: favourite,
            itemJson: jsonEncode(
              item
                  .copyWith(
                    isFavorite: favourite,
                    artworkVersion: null,
                    playlistItemId: null,
                  )
                  .toJson(),
            ),
            changedAt: DateTime.now(),
          ),
        );
    (_waiting[serverId] ??= {}).add(item.id);
    if (!_answers.isClosed) _answers.add(false);
  }

  /// [serverId] knows of [id], or will never take it.
  Future<void> told(String serverId, String id) async {
    await (_db.delete(
      _db.unsentHearts,
    )..where((t) => t.serverId.equals(serverId) & t.itemId.equals(id))).go();
    _waiting[serverId]?.remove(id);
    if (!_answers.isClosed) _answers.add(true);
  }

  /// The words with a server about one item, one after the other: an older one
  /// must not arrive last.
  final Map<(String, String), Future<void>> _turns = {};

  Future<T> inTurn<T>(
    String serverId,
    String id,
    Future<T> Function() tell,
  ) async {
    final key = (serverId, id);
    final before = _turns[key];
    final mine = Completer<void>();
    _turns[key] = mine.future;
    try {
      if (before != null) await before;
      return await tell();
    } finally {
      if (identical(_turns[key], mine.future)) unawaited(_turns.remove(key));
      mine.complete();
    }
  }

  void _dispose() => unawaited(_answers.close());
}
