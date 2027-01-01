import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How much later than its file says the playing song's text is shown, on this
/// device. Null where it could not be kept: in someone else's room.
final lyricShiftProvider = NotifierProvider<LyricShift, Duration?>(
  LyricShift.new,
);

class LyricShift extends Notifier<Duration?> {
  static const Duration step = Duration(milliseconds: 500);
  static const Duration most = Duration(seconds: 10);

  (String, String)? _song;
  Future<void> _writing = Future.value();

  LocalMusicDatabase get _db => ref.read(localMusicDatabaseProvider);

  @override
  Duration? build() {
    final song = _song = ref.watch(
      currentTrackProvider.select((s) {
        final track = s.value;
        final server = track?.serverId;
        return track == null || server == null || track.room != null
            ? null
            : (server, track.track.id);
      }),
    );
    if (song == null) return null;
    unawaited(_load(song));
    return Duration.zero;
  }

  Future<void> _load((String, String) song) async {
    try {
      final table = _db.lyricShifts;
      await _writing;
      final row =
          await (_db.select(table)..where(
                (t) => t.serverId.equals(song.$1) & t.trackId.equals(song.$2),
              ))
              .getSingleOrNull();
      // Moved meanwhile, that is the newer one.
      if (row == null || !ref.mounted || _song != song) return;
      if (state == Duration.zero) state = Duration(milliseconds: row.shiftMs);
    } catch (e, s) {
      _report(e, s);
    }
  }

  void later() => _set(step);
  void earlier() => _set(-step);
  void reset() => _set(-(state ?? Duration.zero));

  void _set(Duration by) {
    final song = _song;
    final now = state;
    if (song == null || now == null) return;
    final next = now + by;
    if (next.abs() > most) return;
    state = next;
    final db = _db;
    _writing = _writing.then((_) async {
      try {
        if (next == Duration.zero) {
          await (db.delete(db.lyricShifts)..where(
                (t) => t.serverId.equals(song.$1) & t.trackId.equals(song.$2),
              ))
              .go();
        } else {
          await db
              .into(db.lyricShifts)
              .insertOnConflictUpdate(
                LyricShiftsCompanion.insert(
                  serverId: song.$1,
                  trackId: song.$2,
                  shiftMs: next.inMilliseconds,
                ),
              );
        }
      } catch (e, s) {
        _report(e, s);
      }
    });
  }

  static void _report(Object e, StackTrace s) => ErrorReporter.reportOnce(
    e,
    s,
    source: 'player',
    key: 'lyric-shift',
    context: 'keeping where the lyrics were moved',
  );
}
