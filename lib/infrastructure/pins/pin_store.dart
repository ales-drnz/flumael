import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';

/// What the user pinned of one server, on disk: whole items, so that they show
/// at once and without the server.
///
/// The favourite songs are pinned from the start: while nothing is written of
/// them they come first, and let go they leave a row that says so.
class PinStore {
  PinStore(this._db, this.serverId);

  final LocalMusicDatabase _db;
  final String serverId;

  static const int _letGo = -1;

  Future<List<MediaEntity>> load() async {
    final rows =
        await (_db.select(_db.pins)
              ..where((t) => t.serverId.equals(serverId))
              ..orderBy([(t) => OrderingTerm(expression: t.position)]))
            .get();
    return [
      if (!rows.any((r) => r.itemId == favouriteSongsId))
        favouriteSongsPlaylist(''),
      for (final r in rows)
        if (r.position > _letGo) ?_entity(r.itemJson),
    ];
  }

  static MediaEntity? _entity(String json) {
    try {
      return MediaEntity.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (_) {
      // Best effort: one row gone bad costs itself alone.
      return null;
    }
  }

  /// Makes [change] of what the disk has by now, and answers what it became:
  /// an index may have turned an album to another id meanwhile.
  Future<List<MediaEntity>> edit(
    List<MediaEntity> Function(List<MediaEntity>) change,
  ) => _db.transaction(() async {
    final now = change(await load());
    await (_db.delete(
      _db.pins,
    )..where((t) => t.serverId.equals(serverId))).go();
    final letGo = !now.any((e) => e.isFavouriteSongs);
    await _db.batch(
      (b) => b.insertAll(_db.pins, [
        for (final (i, e) in [
          if (letGo) (_letGo, favouriteSongsPlaylist('')),
          ...now.indexed,
        ])
          PinsCompanion.insert(
            serverId: serverId,
            itemId: e.id,
            kind: e.type.name,
            position: i,
            itemJson: jsonEncode(e.toJson()),
          ),
      ]),
    );
    return now;
  });
}
