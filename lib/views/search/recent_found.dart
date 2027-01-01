import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/views/search/recent_searches.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the user opened or played from the results of a search, the newest
/// first: whole items of one server, so that they show at once and offline.
class RecentFoundStore {
  RecentFoundStore(this._db, this.serverId);

  final LocalMusicDatabase _db;
  final String serverId;

  static const int max = 20;

  Stream<List<MediaEntity>> watch() =>
      (_db.select(_db.recentFound)
            ..where((t) => t.serverId.equals(serverId))
            ..orderBy([(t) => OrderingTerm.desc(t.foundAt)]))
          .watch()
          .map((rows) => [for (final r in rows) ?_entity(r.itemJson)]);

  static MediaEntity? _entity(String json) {
    try {
      return MediaEntity.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (_) {
      // Best effort: one row gone bad costs itself alone.
      return null;
    }
  }

  Future<void> add(MediaEntity item) => _db.transaction(() async {
    await _db
        .into(_db.recentFound)
        .insertOnConflictUpdate(
          RecentFoundCompanion.insert(
            serverId: serverId,
            itemId: item.id,
            kind: item.type.name,
            foundAt: DateTime.now().microsecondsSinceEpoch,
            // Whether it is a favourite is not this row's to remember.
            itemJson: jsonEncode(item.copyWith(isFavorite: null).toJson()),
          ),
        );
    await _db.customUpdate(
      'DELETE FROM recent_found WHERE server_id = ?1 AND item_id NOT IN '
      '(SELECT item_id FROM recent_found WHERE server_id = ?1 '
      'ORDER BY found_at DESC LIMIT ?2)',
      variables: [Variable(serverId), const Variable(max)],
      updates: {_db.recentFound},
      updateKind: UpdateKind.delete,
    );
  });

  Future<void> remove(String id) => (_db.delete(
    _db.recentFound,
  )..where((t) => t.serverId.equals(serverId) & t.itemId.equals(id))).go();

  Future<void> clear() => (_db.delete(
    _db.recentFound,
  )..where((t) => t.serverId.equals(serverId))).go();
}

final Provider<RecentFoundStore?> recentFoundStoreProvider = Provider((ref) {
  final server = ref.watch(ownServerIdProvider);
  return server == null
      ? null
      : RecentFoundStore(ref.watch(localMusicDatabaseProvider), server);
});

/// The user's own server's, also while a room host's library is browsed.
final StreamProvider<List<MediaEntity>> recentFoundProvider = StreamProvider(
  (ref) =>
      ref.watch(recentFoundStoreProvider)?.watch() ?? Stream.value(const []),
);

/// Remembers [item], found by searching for [query], in the place of the words
/// that led to it. A host's item is not: its id means nothing outside the room.
void rememberFound(WidgetRef ref, MediaEntity item, String query) {
  const kept = {
    MediaItemType.artist,
    MediaItemType.album,
    MediaItemType.playlist,
    MediaItemType.song,
  };
  final store = ref.read(recentFoundStoreProvider);
  if (store == null ||
      !kept.contains(item.type) ||
      ref.read(activeRoomLibraryProvider) != null) {
    return;
  }
  ref.read(recentSearchesProvider.notifier).found(query);
  unawaited(changeFound(() => store.add(item)));
}

/// A list of what was found is not worth a message when it cannot be written.
Future<void> changeFound(Future<void> Function() change) async {
  try {
    await change();
  } catch (e, s) {
    ErrorReporter.reportOnce(
      e,
      s,
      source: 'search',
      key: 'recent-found',
      context: 'keeping what was found',
    );
  }
}
