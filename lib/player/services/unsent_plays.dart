import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_factory.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final unsentPlaysProvider = Provider<UnsentPlaysSender>((ref) {
  final sender = UnsentPlaysSender(ref);
  ref.onDispose(sender._dispose);
  return sender;
});

/// The plays a server did not hear of, told to it once it answers again.
///
/// Never twice: before it tells of a track it asks when the server last saw it
/// played, and leaves out every play from before that. A play the server did
/// count, though its answer was lost, is among them. So is one older than a
/// play made since, whose date would otherwise go back.
class UnsentPlaysSender {
  UnsentPlaysSender(this._ref) {
    _ref.onDispose(_ref.read(serverPurgeHooksProvider).register(_purge));
    _ref.listen(ownMusicServiceProvider, (_, _) => unawaited(send()));
    unawaited(send());
  }

  final Ref _ref;

  /// The most kept for a server; the oldest go first.
  static const int most = 500;

  /// The part of a track that has to be heard, as Plex counts it.
  static const double _heard = 0.5;

  /// How far the server's clock may be from this one's.
  static const Duration _clocks = Duration(seconds: 30);

  /// Between two tries, while there is something to send.
  @visibleForTesting
  static Duration again = const Duration(minutes: 10);

  LocalMusicDatabase get _db => _ref.read(localMusicDatabaseProvider);

  Timer? _timer;
  StreamSubscription<void>? _connections;
  Future<void>? _sending;

  /// Changed by a purge: what is being sent then is not put back.
  final Set<String> _purged = {};

  /// Keeps the play of [trackId] that has just stopped, unless [service] heard
  /// of it. Called right after the stop was reported. A server that has not
  /// said so [answerWithin] that long counts as one that did not hear: it is
  /// asked before it is told.
  Future<void> stopped(
    String serverId,
    String trackId, {
    required DateTime startedAt,
    required Duration played,
    required Duration? length,
    Duration? answerWithin,
  }) async {
    try {
      if (length == null || played < length * _heard) return;
      final service = _ref.read(ownMusicServiceProvider);
      if (service is LatePlays) {
        final heard = (service as LatePlays).heardOf(trackId);
        if (await (answerWithin == null
            ? heard
            : heard.timeout(answerWithin, onTimeout: () => false))) {
          // It answers: whatever waits can go.
          if (_timer != null) unawaited(send());
          return;
        }
      } else if (!_countsPlays()) {
        return;
      }
      if (!_ref.mounted) return;
      await _db.transaction(() async {
        await _db
            .into(_db.unsentPlays)
            .insert(
              UnsentPlaysCompanion.insert(
                serverId: serverId,
                trackId: trackId,
                startedAt: startedAt,
                playedMs: played.inMilliseconds,
                durationMs: Value(length.inMilliseconds),
              ),
            );
        await _db.customUpdate(
          'DELETE FROM unsent_plays WHERE server_id = ?1 AND id NOT IN ('
          'SELECT id FROM unsent_plays WHERE server_id = ?1 '
          'ORDER BY id DESC LIMIT $most)',
          variables: [Variable(serverId)],
          updates: {_db.unsentPlays},
        );
      });
      if (_ref.mounted) _tryLater();
    } catch (e, s) {
      _report(e, s, 'keeping a play');
    }
  }

  /// Away since the launch, a server has no service to ask: its kind says.
  bool _countsPlays() {
    final server = _ref
        .read(musicServiceControllerProvider)
        .value
        ?.currentServer;
    return server != null && isRemoteServerType(server.type);
  }

  /// Tells the server in use of what it missed.
  Future<void> send() => _sending ??= RequestScope.detached(
    _sendToAll,
  ).whenComplete(() => _sending = null);

  /// Once more when the server is another at the end: who asked for that one
  /// was given this run.
  Future<void> _sendToAll() async {
    while (_ref.mounted) {
      final serverId = _ref.read(ownServerIdProvider);
      final service = _ref.read(ownMusicServiceProvider);
      await _send(serverId, service);
      if (!_ref.mounted ||
          _ref.read(ownServerIdProvider) == serverId &&
              identical(_ref.read(ownMusicServiceProvider), service)) {
        return;
      }
    }
  }

  /// The tracks a run ended on, last in the next: one that never gets an
  /// answer must not keep the others from theirs.
  final Set<String> _stuck = {};

  /// The tracks in a row the server fails on before it is left alone.
  static const int _failures = 3;

  Future<void> _send(String? serverId, MusicService service) async {
    String? asking;
    try {
      if (serverId == null || service is! LatePlays) return _rest();
      final rows =
          await (_db.select(_db.unsentPlays)
                ..where((t) => t.serverId.equals(serverId))
                ..orderBy([(t) => OrderingTerm(expression: t.startedAt)]))
              .get();
      if (rows.isEmpty) return _rest();
      final late = service as LatePlays;
      final byTrack = <String, List<UnsentPlayRow>>{};
      for (final r in rows) {
        (byTrack[r.trackId] ??= []).add(r);
      }
      var left = false;
      var inRow = 0;
      for (final id in [
        ...byTrack.keys.where((id) => !_stuck.contains(id)),
        ...byTrack.keys.where(_stuck.contains),
      ]) {
        final plays = byTrack[id]!;
        asking = id;
        final MediaEntity? track;
        try {
          track = await late.itemNow(id);
        } catch (e, s) {
          if (isNetworkFailure(e) || isRequestCancelled(e)) rethrow;
          // Of this track alone: its plays stay, and the others go on.
          _report(e, s, 'asking for a track played before');
          left = true;
          _stuck.add(id);
          if (++inRow == _failures) break;
          continue;
        }
        inRow = 0;
        final last = track?.lastPlayedAt;
        for (final play in plays) {
          if (!_ref.mounted || _ref.read(ownServerIdProvider) != serverId) {
            return;
          }
          final counted =
              last != null && !last.isBefore(play.startedAt.subtract(_clocks));
          // Before it is sent: closed halfway, the app must not send it again.
          await _delete(play);
          if (track == null || counted) continue;
          try {
            await late.countPlay(id, play.startedAt);
          } catch (e, s) {
            // Without a date the server could not show it was counted.
            if (late.datesLatePlays && _mayAnswerLater(e)) {
              await _putBack(play);
            }
            if (isNetworkFailure(e) || isRequestCancelled(e)) rethrow;
            _report(e, s, 'telling of a past play');
            left = true;
            break;
          }
        }
        _stuck.remove(id);
      }
      left ? _tryLater() : _rest();
    } catch (e, s) {
      if (asking != null) _stuck.add(asking);
      if (!_mayAnswerLater(e)) _report(e, s, 'telling of past plays');
      if (_ref.mounted) _tryLater();
    }
  }

  static bool _mayAnswerLater(Object e) =>
      isNetworkFailure(e) || isServerError(e) || isRequestCancelled(e);

  Future<void> _delete(UnsentPlayRow play) =>
      (_db.delete(_db.unsentPlays)..where(
            (t) => t.serverId.equals(play.serverId) & t.id.equals(play.id),
          ))
          .go();

  Future<void> _putBack(UnsentPlayRow play) async {
    if (!_purged.contains(play.serverId)) {
      await _db.into(_db.unsentPlays).insert(play);
    }
  }

  void _tryLater() {
    _timer?.cancel();
    _timer = Timer(again, () => unawaited(send()));
    _connections ??= _ref
        .read(deviceNetworkProvider)
        .connections
        .listen(
          (_) => unawaited(send()),
          onError: (Object e, StackTrace s) => ErrorReporter.reportOnce(
            e,
            s,
            source: 'network',
            key: 'connections',
            context: 'waiting for a connection',
          ),
        );
  }

  /// Nothing left to send.
  void _rest() {
    _timer?.cancel();
    _timer = null;
    unawaited(_connections?.cancel());
    _connections = null;
  }

  Future<void> _purge(String serverId) async {
    _purged.add(serverId);
    await (_db.delete(
      _db.unsentPlays,
    )..where((t) => t.serverId.equals(serverId))).go();
  }

  void _dispose() => _rest();

  static void _report(Object e, StackTrace s, String what) =>
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'player',
        key: 'unsent-plays',
        context: what,
      );
}
