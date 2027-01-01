import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/providers/player_volume_provider.dart';
import 'package:flumael/player/audio/services/queue_persistence.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/providers/play_event_providers.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/player/services/unsent_plays.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Below this, a play is a mis-tap or a queue flick, not a listen. Recording
/// it would pollute the taste profile with tracks the user never heard.
const Duration minimumMeaningfulPlay = Duration(seconds: 5);

/// At or above this fraction of the track, the listen counts as completed —
/// the strongest positive signal the profile has.
const double _completionThreshold = 0.8;

/// Below this fraction *and* under 30s, the listen counts as a skip, which
/// the profile weights negatively. Both conditions matter: 20% of a
/// twelve-minute track is still two and a half minutes of deliberate
/// listening, and calling that a rejection would be wrong.
const double _skipRatioThreshold = 0.25;
const Duration _skipAbsoluteCeiling = Duration(seconds: 30);

/// Whether a playhead that went from [from] to [to] played the track to its
/// end and began again: repeat one, or the same track queued twice in a row.
/// Neither changes the current entry. A seek back from the middle is not one.
bool isNewLap(Duration from, Duration to, Duration? length) {
  if (length == null || length <= Duration.zero) return false;
  final quarter = length ~/ 4;
  final edge = quarter < _lapEdge ? quarter : _lapEdge;
  return from >= length - edge && to <= edge;
}

/// The position comes a few times a second, and a server's length can be a
/// little off the file's.
const Duration _lapEdge = Duration(seconds: 3);

/// Finds the laps in the positions of one track.
///
/// At an automatic step the player can say the next file's start before it says
/// that the file is the next one: a lap counts once the playhead has gone on
/// from there with the track still the same.
class LapWatch {
  Duration _last = Duration.zero;
  DateTime? _since;

  /// Where the track was last heard: its end, while a lap is in doubt.
  Duration get position => _last;

  /// Another track, or the same from its start.
  void reset() {
    _last = Duration.zero;
    _since = null;
  }

  /// Takes the playhead at [p], in a track as long as [length]. When a lap is
  /// over, answers where it ended and when the next one began.
  ({Duration end, DateTime next})? add(Duration p, Duration? length) {
    if (_since case final since?) {
      if (length != null && p < _lapSure && p < length ~/ 8) return null;
      final end = _last;
      _since = null;
      _last = p;
      return (end: end, next: since);
    }
    if (isNewLap(_last, p, length)) {
      _since = DateTime.now();
      return null;
    }
    _last = p;
    return null;
  }
}

/// Far more than passes between the two words of the player.
const Duration _lapSure = Duration(seconds: 1);

/// The longest the player goes on with a file once another is asked for.
const Duration _leaving = Duration(seconds: 10);

/// How much of a track was heard: how far the playhead went by playing. What a
/// seek jumps over is not heard, and what it goes back over is heard again.
class HeardTime {
  HeardTime([this._now = DateTime.now]);

  final DateTime Function() _now;

  Duration _at = Duration.zero;
  DateTime? _when;

  Duration get heard => _heard;
  Duration _heard = Duration.zero;

  /// Another listen, from [at].
  void restart([Duration at = Duration.zero]) {
    _heard = Duration.zero;
    _at = at;
    _when = _now();
  }

  /// The music goes on after a pause, which was no time to hear anything in.
  void resume() => _when = _now();

  /// Takes the playhead at [p], [playing] or moved while paused.
  void add(Duration p, {required bool playing}) {
    final now = _now();
    final passed = now.difference(_when ?? now);
    final went = p - _at;
    // At twice the speed, the most there is, and a position said late.
    if (playing && went > Duration.zero && went <= passed * 2 + _late) {
      _heard += went;
    }
    _at = p;
    _when = now;
  }

  static const Duration _late = Duration(milliseconds: 500);
}

/// Tells the server what is playing, and records each listen locally.
///
/// Pure of Riverpod and mpv — it is fed streams — so the rules are
/// testable (`test/player/playback_reporter_test.dart`):
///
/// - **Start** is reported the first time a new item is actually heard
///   ([audible]), after mpv opened the stream: a Plex timeline report
///   before that could reap the transcode session it is about to use.
/// - **Progress** goes out every [progressInterval] while playing, from a
///   timer: the control snapshot never changes while a track simply plays.
/// - **Pause and resume** are reported when they happen, from the play
///   intent ([intent]: the button, not mpv's transient core-idle, which
///   flips on every seek and buffering stall).
/// - **Stop** carries the last position seen *while the item was current*:
///   after a gapless step mpv's playhead already belongs to the next file, and
///   would report the old track stopped at 0:01.
/// - **Each lap** of a repeated track is a play of its own ([LapWatch]):
///   stopped at its end, and started again.
/// - **The end of the queue** ([ended]) closes the last track's play, which no
///   other track comes to close. Played again, it is another one.
/// - **What was heard** ([HeardTime]) is the log's alone: a server goes by the
///   position.
/// - **A pause** is told to the log as well ([onPause]): the system may close a
///   paused app without a word.
class PlaybackReporter {
  PlaybackReporter({
    required Stream<PlayableTrack?> current,
    required Stream<Duration> position,
    required Stream<bool> audible,
    required Stream<bool> intent,
    required Stream<bool> ended,
    required bool Function() isAudible,
    required bool Function() isIntendedPlaying,
    required MusicService? Function(PlayableTrack track) serviceFor,
    required int Function() volume,
    FutureOr<void> Function(
      PlayableTrack track,
      Duration position,
      Duration heard,
      DateTime start,
    )?
    onListen,
    FutureOr<void> Function(
      PlayableTrack track,
      Duration heard,
      DateTime start,
    )?
    onPause,
    PlayableTrack? initial,
    DateTime Function() now = DateTime.now,
    this.progressInterval = const Duration(seconds: 12),
  }) : _serviceFor = serviceFor,
       _volume = volume,
       _onListen = onListen,
       _onPause = onPause,
       _now = now,
       _heard = HeardTime(now),
       _isAudible = isAudible,
       _isIntendedPlaying = isIntendedPlaying {
    _subs
      ..add(current.listen(_onCurrent))
      ..add(position.listen(_onPosition))
      ..add(audible.listen(_onAudible))
      ..add(intent.distinct().listen(_onIntent))
      ..add(ended.listen(_onEnded));
    if (initial != null) _onCurrent(initial);
  }

  final Duration progressInterval;
  final MusicService? Function(PlayableTrack track) _serviceFor;
  final int Function() _volume;
  final FutureOr<void> Function(PlayableTrack, Duration, Duration, DateTime)?
  _onListen;
  final FutureOr<void> Function(PlayableTrack, Duration, DateTime)? _onPause;
  final DateTime Function() _now;
  final bool Function() _isAudible;
  final bool Function() _isIntendedPlaying;
  final List<StreamSubscription<Object?>> _subs = [];

  PlayableTrack? _track;
  DateTime? _startedAt;
  bool _started = false;
  bool _paused = false;
  final _laps = LapWatch();
  final HeardTime _heard;

  /// Where the player was last, whatever it played.
  Duration _playhead = Duration.zero;

  /// Where the track before was left, and when, until the player is heard to
  /// have left it too.
  ({Duration at, DateTime since})? _before;
  Timer? _progress;

  /// What is being written of the plays that are over.
  final _writing = <Future<void>>{};
  Future<void>? _closing;

  /// Whether the app is going away ([close]).
  bool get closing => _closed;
  bool _closed = false;

  /// The service that heard the start. Progress and stop go to it, and
  /// only while [_serviceFor] still answers it: after a switch of server
  /// (or a new connection to it) they are not sent to a service that
  /// never heard the start.
  MusicService? _startedOn;

  MusicService? _reportTo(PlayableTrack track) {
    final now = _serviceFor(track);
    return now != null && identical(now, _startedOn) ? now : null;
  }

  void _onCurrent(PlayableTrack? item) {
    // A patch of the same entry (lyrics, artwork, favourite) is not a new
    // play.
    if (item?.id == _track?.id) {
      if (item != null) _track = item;
      return;
    }
    _finish();
    _track = item;
    // Near a start it is the next file's already.
    _before = _playhead > _lapEdge ? (at: _playhead, since: _now()) : null;
    _startedAt = null;
    _started = false;
    _paused = false;
    _laps.reset();
    if (item != null && _isAudible()) _start();
  }

  void _onPosition(Duration p) {
    _playhead = p;
    // The player may still be in the file before, further on than it was.
    if (_before case final before?) {
      if (p >= before.at && _now().difference(before.since) < _leaving) return;
      _before = null;
    }
    final track = _track;
    if (track == null || !_started) return;
    final lap = _laps.add(p, track.duration);
    if (lap == null) return _heard.add(p, playing: !_paused);
    _finish(lap.end);
    _start(lap.next, p);
  }

  void _onAudible(bool playing) {
    if (playing && _track != null && !_started) _start();
  }

  void _onIntent(bool playing) {
    if (!_started || _track == null) return;
    if (playing == !_paused) return;
    _paused = !playing;
    if (playing) {
      _heard.resume();
    } else {
      _write(_onPause?.call(_track!, _heard.heard, _startedAt!));
    }
    _reportProgress();
    _syncTimer();
  }

  void _onEnded(bool ended) {
    if (!ended) {
      // Heard again, with nothing in between to say so.
      if (_track != null && !_started && _isAudible()) _start();
      return;
    }
    _finish();
    // Its start is not a lap of what ended here.
    _laps.reset();
  }

  void _start([DateTime? at, Duration from = Duration.zero]) {
    final track = _track!;
    _heard.restart(from);
    _started = true;
    _startedAt = at ?? DateTime.now();
    _paused = !_isIntendedPlaying();
    _startedOn = _serviceFor(track);
    _startedOn?.reportPlaybackStart(
      track.itemId,
      playSessionId: track.playSessionId,
      duration: track.duration,
    );
    _syncTimer();
  }

  void _syncTimer() {
    _progress?.cancel();
    _progress = null;
    if (!_started || _paused) return;
    _progress = Timer.periodic(progressInterval, (_) => _reportProgress());
  }

  void _reportProgress() {
    final track = _track;
    if (track == null || !_started) return;
    _reportTo(track)?.reportPlaybackProgress(
      track.itemId,
      position: _laps.position,
      isPaused: _paused,
      volume: _volume(),
      playSessionId: track.playSessionId,
      duration: track.duration,
    );
  }

  /// Closes out the item being tracked: the server hears it stopped and
  /// the listen is recorded.
  void _finish([Duration? at]) {
    final position = at ?? _laps.position;
    _progress?.cancel();
    _progress = null;
    final track = _track;
    final start = _startedAt;
    if (track == null || !_started || start == null) return;
    final stopped = _reportTo(track)?.reportPlaybackStopped(
      track.itemId,
      position: position,
      playSessionId: track.playSessionId,
      duration: track.duration,
    );
    // A request on its way ends with the app.
    if (_closed && stopped != null) _writing.add(stopped);
    _write(_onListen?.call(track, position, _heard.heard, start));
    _started = false;
    _startedOn = null;
  }

  void _write(FutureOr<void> written) {
    if (written is! Future<void>) return;
    _writing.add(written);
    unawaited(written.whenComplete(() => _writing.remove(written)));
  }

  /// Closes the play under way and waits until it is told and written: there
  /// is no next track to close it. For when the app goes away, before what it
  /// is written with does; who calls it says how long it may take.
  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    _closed = true;
    _finish();
    dispose();
    await Future.wait(_writing);
  }

  /// Stops listening. What is playing is not closed: that is [close].
  void dispose() {
    _progress?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _subs.clear();
  }
}

/// Whether a server that did not hear of [track] may be told later: another's
/// music is not this server's, and a private session is told to nobody.
bool mayTellLater(
  PlayableTrack track, {
  required String? ownServerId,
  required bool privateSession,
}) =>
    ownServerId != null &&
    !privateSession &&
    track.room == null &&
    track.isFromOwnServer(ownServerId);

void initPlaybackReporting(Ref ref) => ref.read(playbackReporterProvider);

/// How long the server has, while the app goes away, to say that it heard of
/// the last play: it is kept to be told later otherwise.
const Duration _lastAnswer = Duration(milliseconds: 300);

/// Reports what the player plays. Closed on the way out, by `main`.
final playbackReporterProvider = Provider<PlaybackReporter>((ref) {
  final service = ref.read(playbackServiceProvider);

  /// The listen written last, and the row it goes on with.
  ({DateTime start, Future<PlayEvent?> from})? listen;

  /// The listen of [track] the launch before left half way, as the queue put
  /// back says: written then, it ends now.
  Future<PlayEvent?> leftHalfWay(PlayableTrack track) async {
    final left = ref.read(queuePersistenceProvider).takeLeft();
    if (left == null ||
        left.id != track.id ||
        left.position < minimumMeaningfulPlay ||
        isNewLap(left.position, Duration.zero, track.duration)) {
      return null;
    }
    final last = await ref.read(playEventStoreProvider).recentEvents(limit: 1);
    return last.firstOrNull?.trackId == track.itemId ? last.first : null;
  }

  /// Writes one row to the device-local listening log, at a pause and at the
  /// end: the same one for one listen.
  ///
  /// Runs for every backend, which is the whole point: Plex and Jellyfin keep
  /// their own play counts but in incompatible shapes and with no notion of a
  /// skip, and SMB/Local have only whatever the indexer wrote. This log is the
  /// one signal the recommendation engine can rely on identically everywhere.
  ///
  /// Best-effort by design — a listen that fails to record must never surface
  /// as an error to someone who was only trying to play a song.
  Future<void> writeListen(
    PlayableTrack track,
    Duration heard,
    DateTime start,
  ) async {
    try {
      // Someone else's room: their queue, not this listener's taste — unless
      // the user asked for it to count (off by default).
      if (track.room != null &&
          !ref.read(roomSettingsControllerProvider).countListens) {
        return;
      }
      // Queued before a server switch: the log is per server, and the ids
      // are the previous one's.
      if (track.room == null &&
          !track.isFromOwnServer(ref.read(ownServerIdProvider))) {
        return;
      }

      final again = listen?.start == start;
      if (!again) listen = (start: start, from: leftHalfWay(track));
      final from = await listen!.from;
      final all = heard + Duration(milliseconds: from?.playedMs ?? 0);
      if (all < minimumMeaningfulPlay) return;

      final entity = track.track;
      final durationMs = track.duration?.inMilliseconds;
      final playedMs = all.inMilliseconds;
      final ratio = (durationMs != null && durationMs > 0)
          ? (playedMs / durationMs).clamp(0.0, 1.0)
          : null;

      final store = ref.read(playEventStoreProvider);
      // A room track's ids are the host's and mean nothing on this server:
      // only the names (artist, genres) carry over.
      final foreign = track.room != null;
      final event = PlayEvent(
        trackId: foreign ? 'room:${entity.id}' : entity.id,
        title:
            foreign ||
                ref.read(friendsControllerProvider).settings.privateSession
            ? null
            : entity.name,
        albumId: foreign ? null : entity.albumId,
        artistId: foreign ? null : entity.artistId,
        artistName: entity.artist,
        genres: entity.genres,
        productionYear: entity.productionYear,
        startedAt: from?.startedAt ?? start,
        playedMs: playedMs,
        durationMs: durationMs,
        completed: ratio != null && ratio >= _completionThreshold,
        skipped:
            ratio != null &&
            ratio < _skipRatioThreshold &&
            all < _skipAbsoluteCeiling,
      );
      if ((again || from != null) && await store.revise(event)) return;
      final crossedRevision = await store.record(event);
      // The store deliberately doesn't reach into Riverpod itself; it reports
      // whether this write crossed a revision boundary and the owner decides.
      if (crossedRevision) {
        ref.read(playEventRevisionProvider.notifier).bump();
      }
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'player', context: 'play event');
    }
  }

  // One at a time: the end of the queue is a pause too.
  var writing = Future<void>.value();
  Future<void> logPlayEvent(
    PlayableTrack track,
    Duration heard,
    DateTime start,
  ) => writing = writing.then((_) => writeListen(track, heard, start));

  final unsent = ref.read(unsentPlaysProvider);

  Future<void> keepIfUnheard(
    PlayableTrack track,
    Duration position,
    DateTime start, {
    required bool leaving,
  }) async {
    try {
      final own = ref.read(ownServerIdProvider);
      final private = ref
          .read(friendsControllerProvider)
          .settings
          .privateSession;
      if (!mayTellLater(track, ownServerId: own, privateSession: private)) {
        return;
      }
      await unsent.stopped(
        own!,
        track.itemId,
        startedAt: start,
        played: position,
        length: track.duration,
        answerWithin: leaving ? _lastAnswer : null,
      );
    } catch (e, st) {
      ErrorReporter.report(e, st, source: 'player', context: 'unheard play');
    }
  }

  late final PlaybackReporter reporter;
  reporter = PlaybackReporter(
    current: service.current.stream,
    initial: service.current.value,
    position: service.positionStream,
    audible: service.snapshot.stream.map((s) => s.playing).distinct(),
    intent: service.playWhenReadyStream,
    ended: service.snapshot.stream
        .map((s) => s.processing == PlaybackProcessing.completed)
        .distinct(),
    isAudible: () => service.snapshot.value.playing,
    isIntendedPlaying: () => service.playWhenReady,
    // A room track's id is the host's, and one queued before a server
    // switch belongs to the previous server: neither is reported to the
    // server in use (it would count someone else's id as its own play).
    serviceFor: (track) => track.isFromOwnServer(ref.read(ownServerIdProvider))
        ? ref.read(ownMusicServiceProvider)
        : null,
    volume: () => (ref.read(playerVolumeProvider) * 100).toInt(),
    onListen: (track, position, heard, start) => Future.wait([
      logPlayEvent(track, heard, start),
      keepIfUnheard(track, position, start, leaving: reporter.closing),
    ]),
    onPause: logPlayEvent,
  );

  ref.onDispose(reporter.dispose);
  return reporter;
});
