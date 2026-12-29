import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';

/// A download that was asked for and has not finished, as it was saved.
typedef SavedDownload = ({
  String batchId,
  String? name,
  MediaEntity? collection,
  List<MediaEntity> tracks,
  bool onMobile,
});

/// The downloads still to do, in the `queued_downloads` table: what lets them
/// go on after the app was closed. Pure Dart over the database, as
/// `DownloadIndexStore` is; every query filters on the server.
class DownloadQueueStore {
  DownloadQueueStore(this._db);

  final LocalMusicDatabase _db;

  /// The batch of the songs asked for one by one.
  static const String looseBatch = 'loose_songs';

  Future<void> save(
    String serverId,
    String batchId,
    List<MediaEntity> tracks, {
    String? name,
    MediaEntity? collection,
    bool onMobile = false,
  }) async {
    final now = DateTime.now();
    await _db.batch((b) {
      for (final (i, track) in tracks.indexed) {
        b.insert(
          _db.queuedDownloads,
          QueuedDownloadsCompanion.insert(
            serverId: serverId,
            batchId: batchId,
            trackId: track.id,
            position: i,
            trackJson: jsonEncode(track.toJson()),
            batchName: Value(name),
            collectionJson: Value(
              i == 0 && collection != null
                  ? jsonEncode(collection.toJson())
                  : null,
            ),
            onMobile: Value(onMobile),
            queuedAt: now,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  /// Everything [serverId] has left to do, in the order it was asked for. A
  /// row whose track no longer parses is left out.
  Future<List<SavedDownload>> load(String serverId) async {
    final rows =
        await (_db.select(_db.queuedDownloads)
              ..where((t) => t.serverId.equals(serverId))
              ..orderBy([
                (t) => OrderingTerm(expression: t.queuedAt),
                (t) => OrderingTerm(expression: t.position),
              ]))
            .get();
    final batches = <String, List<QueuedDownloadRow>>{};
    for (final row in rows) {
      (batches[row.batchId] ??= []).add(row);
    }
    return [
      for (final MapEntry(key: id, value: rows) in batches.entries)
        if ([for (final r in rows) ?_entity(r.trackJson)] case final tracks
            when tracks.isNotEmpty)
          (
            batchId: id,
            name: rows.first.batchName,
            collection: _entity(
              rows.map((r) => r.collectionJson).nonNulls.firstOrNull,
            ),
            tracks: tracks,
            onMobile: rows.every((r) => r.onMobile),
          ),
    ];
  }

  Future<void> remove(String serverId, String batchId, String trackId) =>
      (_db.delete(_db.queuedDownloads)..where(
            (t) =>
                t.serverId.equals(serverId) &
                t.batchId.equals(batchId) &
                t.trackId.equals(trackId),
          ))
          .go();

  Future<void> removeTrack(String serverId, String trackId) =>
      (_db.delete(_db.queuedDownloads)..where(
            (t) => t.serverId.equals(serverId) & t.trackId.equals(trackId),
          ))
          .go();

  Future<void> removeBatch(String serverId, String batchId) =>
      (_db.delete(_db.queuedDownloads)..where(
            (t) => t.serverId.equals(serverId) & t.batchId.equals(batchId),
          ))
          .go();

  Future<void> clear(String serverId) => (_db.delete(
    _db.queuedDownloads,
  )..where((t) => t.serverId.equals(serverId))).go();

  /// The servers with something to do, for a wipe of them all, which then goes
  /// one server at a time.
  Future<Set<String>> servers() async {
    final server = _db.queuedDownloads.serverId;
    final rows = await (_db.selectOnly(
      _db.queuedDownloads,
      distinct: true,
    )..addColumns([server])).get();
    return {for (final r in rows) r.read(server)!};
  }

  static MediaEntity? _entity(String? json) {
    if (json == null) return null;
    try {
      return MediaEntity.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
