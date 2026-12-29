import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/shared/services/error_reporter.dart';

/// A favourite kept on this device, and since when.
typedef KeptFavourite = ({MediaEntity item, DateTime since});

/// The favourites of a Plex or a Jellyfin server that stay on this device. An
/// indexed library's own are in the same table, by id alone.
class FavouritesStore {
  FavouritesStore(this._db, this.serverId);

  final LocalMusicDatabase _db;
  final String serverId;

  /// All of them, the last added first.
  Future<List<KeptFavourite>> all() async {
    final rows =
        await (_db.select(_db.localFavorites)
              ..where(
                (t) => t.serverId.equals(serverId) & t.itemJson.isNotNull(),
              )
              ..orderBy([
                (t) => OrderingTerm.desc(t.createdAt),
                (t) => OrderingTerm.asc(t.itemId),
              ]))
            .get();
    return [
      for (final r in rows)
        if (_item(r.itemJson!) case final item?)
          (item: item, since: r.createdAt),
    ];
  }

  static MediaEntity? _item(String json) {
    try {
      return MediaEntity.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'favourites',
        key: 'row',
        context: 'reading a favourite of this device',
      );
      return null;
    }
  }

  /// The version of the cover is left out: it would grow old here, and the
  /// cover would be fetched again each time it is drawn.
  LocalFavoritesCompanion _row(MediaEntity item, DateTime since) =>
      LocalFavoritesCompanion.insert(
        itemId: item.id,
        serverId: serverId,
        itemType: item.type.name,
        createdAt: Value(since),
        itemJson: Value(
          jsonEncode(
            item
                .copyWith(
                  isFavorite: true,
                  artworkVersion: null,
                  playlistItemId: null,
                )
                .toJson(),
          ),
        ),
      );

  Future<void> put(MediaEntity item, DateTime since) =>
      _db.into(_db.localFavorites).insertOnConflictUpdate(_row(item, since));

  Future<void> remove(String id) => (_db.delete(
    _db.localFavorites,
  )..where((t) => t.serverId.equals(serverId) & t.itemId.equals(id))).go();

  /// [items] in the place of what was kept, all or nothing.
  Future<void> replaceAll(List<KeptFavourite> items) =>
      _db.transaction(() async {
        await (_db.delete(
          _db.localFavorites,
        )..where((t) => t.serverId.equals(serverId))).go();
        await _db.batch(
          (b) => b.insertAllOnConflictUpdate(_db.localFavorites, [
            for (final f in items) _row(f.item, f.since),
          ]),
        );
      });
}
