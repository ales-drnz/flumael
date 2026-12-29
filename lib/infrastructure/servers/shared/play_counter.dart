import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';

/// Records the plays of an indexed library, which has no server to do it:
/// when a track was last started, and one more play once enough was heard.
class PlayCounter {
  PlayCounter(this._db, this._serverId);

  final LocalMusicDatabase _db;
  final String _serverId;

  /// Seconds heard before a play counts.
  static const _countsAfterSeconds = 30;

  String? _itemId;
  int _heardSeconds = 0;

  /// The end of the last stretch counted; null while paused.
  DateTime? _lastProgressAt;

  Future<void> started(String itemId) async {
    _itemId = itemId;
    _heardSeconds = 0;
    _lastProgressAt = DateTime.now();

    await (_db.update(_db.localTracks)
          ..where((t) => t.id.equals(itemId) & t.serverId.equals(_serverId)))
        .write(LocalTracksCompanion(lastPlayedAt: Value(DateTime.now())));
  }

  /// Only time spent playing counts: a pause report closes the running
  /// stretch, and the next playing report opens a new one.
  void progress(String itemId, {required bool isPaused}) {
    if (_itemId != itemId) return;
    final now = DateTime.now();
    _addStretchUntil(now);
    _lastProgressAt = isPaused ? null : now;
  }

  Future<void> stopped(String itemId) async {
    if (_itemId != itemId) return;
    _addStretchUntil(DateTime.now());

    if (_heardSeconds >= _countsAfterSeconds) {
      await _db.customStatement(
        'UPDATE local_tracks SET play_count = play_count + 1 '
        'WHERE id = ? AND server_id = ?',
        [itemId, _serverId],
      );
    }

    _itemId = null;
    _heardSeconds = 0;
    _lastProgressAt = null;
  }

  void _addStretchUntil(DateTime now) {
    final since = _lastProgressAt;
    if (since != null) _heardSeconds += now.difference(since).inSeconds;
  }
}
