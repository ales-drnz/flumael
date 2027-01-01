import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/player/audio/core/mpv_player.dart';
import 'package:flumael/player/audio/core/playlist_changes.dart';
import 'package:flumael/player/audio/core/replay_gain_plan.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';

/// The stream URL mpv opens for the queue entry [url], when that is not what
/// it opens itself. `isRetry` asks for a new one, since the last did not open.
typedef StreamResolver =
    Future<String?> Function(String url, {required bool isRetry});

/// A small broadcast stream that also remembers its latest value, so call sites
/// can read `.value` synchronously and `StreamBuilder` gets a seed.
class ValueStream<T> {
  ValueStream(this._value);
  final _controller = StreamController<T>.broadcast();
  T _value;
  int _changes = 0;

  T get value => _value;
  Stream<T> get stream => _controller.stream;

  /// The value now, then each one that comes, for a provider. One that nobody
  /// watches is paused, as in an app with no window: what changes meanwhile
  /// is not lost, and only the last of it is told, once.
  Stream<T> get following => Stream.multi((to) {
    var paused = false;
    var heard = _changes;
    var told = _changes;

    final changes = stream.listen((next) {
      heard++;
      if (paused || heard <= told) return;
      told = heard;
      to.addSync(next);
    }, onDone: to.close);
    to
      ..onPause = (() => paused = true)
      ..onResume = () {
        paused = false;
        if (told == _changes) return;
        told = _changes;
        to.add(_value);
      }
      ..onCancel = changes.cancel
      ..add(_value);
  });

  void add(T next) {
    _value = next;
    _changes++;
    if (!_controller.isClosed) _controller.add(next);
  }

  /// [add], unless [next] equals the current value by [equals]. A fresh
  /// collection every tick is never `==` the last one, and each emission
  /// rebuilds whatever watches it.
  void addIfChanged(T next, bool Function(T a, T b) equals) {
    if (equals(_value, next)) return;
    add(next);
  }

  /// Whether anything is subscribed right now.
  bool get hasListener => _controller.hasListener;

  Future<void> close() => _controller.close();
}

/// The single playback hub: owns the mpv [Player] (via [MpvPlayer]), the queue,
/// and all derived state, and publishes to the OS media session natively
/// through mpv_audio_kit.
///
/// OS transport controls and interruptions are handled by
/// [Player.setMediaSession]. Inbound OS commands are applied to the player by
/// mpv_audio_kit (play, pause, seek, shuffle, repeat), so they flow back
/// through the player's own streams and into the snapshot here. Next and
/// previous are the exception: the app routes them itself
/// ([mediaSessionCommands], `PlayerController`), since a listening room's guest
/// must ask the host, and "previous" restarts a track played for more than 3 s,
/// as the app's own button does.
class PlaybackService {
  PlaybackService() : _mpv = MpvPlayer();

  /// Over an engine made elsewhere (a test's fake): [attach] instead of
  /// [init].
  @visibleForTesting
  PlaybackService.withEngine(this._mpv);

  final MpvPlayer _mpv;

  /// The current track, the queue, and the control-state snapshot.
  final current = ValueStream<PlayableTrack?>(null);
  final queue = ValueStream<List<PlayableTrack>>(const []);
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());

  /// Engine decode and output stats (container, codec, bitrate…), polled once a
  /// second while playing and while something listens.
  final engineStats = ValueStream<Map<String, String>>(const {});

  /// Underlying mpv player, for direct stream/state reads (spectrum, etc.).
  Player get player => _mpv.player;

  Stream<Duration> get positionStream => player.stream.position;

  /// Whether the next track is being loaded ahead of its time.
  Stream<bool> get preparingNext => player.stream.prefetchState
      .map((s) => s == PrefetchState.loading)
      .distinct();

  /// Whether playback holds until the network is back. While what was read
  /// before still plays, it does not.
  Stream<bool> get waitsForNetwork => player.stream.networkWait
      .map((w) => w.phase == NetworkWaitPhase.waiting)
      .distinct();

  /// Whether the player stopped trying, after minutes with no answer, and is
  /// paused where the track was: Play tries again.
  Stream<bool> get gaveUpOnNetwork => player.stream.networkWait
      .map((w) => w.phase == NetworkWaitPhase.givenUp)
      .distinct();

  /// Counts the times Play ended with nothing playing, because the track did
  /// not open and none came after it.
  Stream<int> get couldNotPlay => _couldNotPlay.stream;
  final _couldNotPlay = StreamController<int>.broadcast();
  int _failures = 0;

  /// A track did not open or broke off: the engine may be left with no file,
  /// where neither play nor a seek does anything.
  bool _failed = false;

  /// Whether music was asked for, which the engine forgets when it fails.
  bool _wanted = false;

  /// Counts [play] and [pause], so that the last one wins over a wait.
  int _asked = 0;

  /// The entry the queue was opened at and from where, until a file loads.
  (int, Duration)? _start;

  /// Whether playback is wanted (the play/pause button's state) — unlike
  /// [PlaybackSnapshot.playing], it does not flip while mpv seeks or
  /// buffers.
  bool get playWhenReady => player.state.playback.playWhenReady;
  Stream<bool> get playWhenReadyStream => player.stream.playWhenReady;

  /// Commands from the OS media session (lock screen, headset, media keys,
  /// audio focus), after mpv_audio_kit applied the ones it applies itself.
  Stream<MediaSessionCommand> get mediaSessionCommands =>
      player.stream.mediaSessionCommands;

  /// The playhead now (as of mpv's last position event). After the system's
  /// Stop, where it was until the queue is open there again.
  Duration get position {
    final now = player.state.playback.position;
    final stopped = _stoppedAt;
    if (stopped == null) return now;
    if (_reopening != null || now <= Duration.zero) return stopped;
    _stoppedAt = null;
    return now;
  }

  /// Fires once every time mpv finishes a seek
  /// (`MPV_EVENT_PLAYBACK_RESTART`).
  Stream<void> get seekCompletedStream => player.stream.seekCompleted;

  StreamResolver? _streamResolver;
  Timer? _statsTimer;

  /// Counts what replaces the queue ([playQueue], [clear]), so that a load
  /// overtaken by a later one leaves the player alone.
  int _loads = 0;

  /// The entries of [queue], and those the player's playlist holds, as keys:
  /// the same track queued twice has two. An edit changes [queue] at once, and
  /// the player follows in its own time ([_follow]).
  List<int> _shown = const [];
  List<int> _held = const [];
  final _uris = <int, String>{};
  int _lastKey = 0;

  /// The entry the player was last known to be on.
  int? _playing;

  /// The edits of the player's playlist, one after the other: each counts on
  /// the entries the one before left.
  Future<void> _edits = Future.value();

  /// The one command of an edit the player is carrying out.
  Future<void>? _step;

  /// Runs [body] after the edits before it. It passes each command to `step`,
  /// which answers false once the queue was replaced: what is left of the
  /// edit is of a playlist that is gone.
  Future<void> _edit(
    Future<void> Function(
      Future<bool> Function(Future<void> Function() command) step,
    )
    body,
  ) {
    final load = _loads;
    Future<bool> step(Future<void> Function() command) async {
      if (load != _loads) return false;
      final running = command();
      final settled = running.then<void>((_) {}, onError: (Object _) {});
      _step = settled;
      try {
        await running;
      } finally {
        if (identical(_step, settled)) _step = null;
      }
      return load == _loads;
    }

    final done = _edits.then((_) => load == _loads ? body(step) : null);
    // A failure is the caller's; the next edit runs all the same.
    _edits = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  /// New keys for [tracks].
  List<int> _keysFor(List<PlayableTrack> tracks) => [
    for (final t in tracks) _keyFor(t),
  ];

  int _keyFor(PlayableTrack track) {
    _uris[++_lastKey] = track.mediaId;
    return _lastKey;
  }

  /// Shows the queue as the entries [keys], of which [added] are new.
  void _show(
    List<int> keys, {
    List<int> added = const [],
    List<PlayableTrack> tracks = const [],
  }) {
    final byKey = {
      for (final (i, key) in _shown.indexed) key: queue.value[i],
      for (final (i, key) in added.indexed) key: tracks[i],
    };
    _shown = keys;
    queue.add(List.unmodifiable([for (final key in keys) byKey[key]!]));
  }

  /// Has the player's playlist follow the queue as it is now. An edit whose
  /// turn comes later finds its own part done already. Answers false once the
  /// queue was replaced.
  Future<bool> _follow(
    Future<bool> Function(Future<void> Function() command) step,
  ) async {
    for (final change in playlistChanges(_held, _shown)) {
      final next = [..._held];
      final Future<void> Function() command;
      switch (change) {
        case RemoveEntry(:final at):
          command = () => player.remove(at);
          next.removeAt(at);
        case InsertEntry(:final key, :final at):
          final media = Media(_uris[key]!);
          command = at == next.length
              ? () => player.add(media)
              : () => player.insert(at, media);
          next.insert(at, key);
        case MoveEntry(:final from, :final to):
          command = () => player.move(from, to);
          next.insert(from < to ? to - 1 : to, next.removeAt(from));
      }
      if (!await step(command)) return false;
      _held = next;
    }
    return true;
  }

  /// Whether [items] are the entries in [_held], in that order.
  bool _isHeld(List<Media> items) {
    if (items.length != _held.length) return false;
    for (var i = 0; i < items.length; i++) {
      if (items[i].uri != _uris[_held[i]]) return false;
    }
    return true;
  }

  /// The order the queue had before it was shuffled, as entry ids, while
  /// shuffle is on and that order is known. What is added since is in it too;
  /// what was taken out may still be.
  List<String>? _startOrder;
  List<String>? get startOrder => _startOrder;

  /// Whether the user put something in this queue or moved something in it:
  /// it is then not only what it was started from.
  bool handMade = false;

  /// mpv shuffled the playlist itself, and can put it back in one command.
  bool _shuffledByPlayer = false;

  /// Where the system's Stop found the playhead, and the queue being opened
  /// there again.
  Duration? _stoppedAt;
  Future<void>? _reopening;

  // ── Init ────────────────────────────────────────────────────────────

  Future<void> init() async {
    await _mpv.init();
    await attach();
  }

  /// Installs the media session and the source resolver, and starts to
  /// follow the player.
  @visibleForTesting
  Future<void> attach() async {
    try {
      await _enableMediaSession();
    } catch (e, s) {
      // The music plays without it: the app must open.
      ErrorReporter.report(e, s, source: 'player', context: 'media session');
    }
    await player.setSourceResolver(_resolveSource);
    _listenToEvents();
    _listenToDuration();
    _listenToSessionCommands();
  }

  /// The media-session actions offered outside a listening room.
  static const _sessionActions = {
    MediaAction.play,
    MediaAction.pause,
    MediaAction.playPause,
    MediaAction.stop,
    MediaAction.next,
    MediaAction.previous,
    MediaAction.seek,
    MediaAction.setRepeatMode,
    MediaAction.setShuffle,
  };

  /// While a guest in a listening room: shuffle and repeat are the host's
  /// alone, so the lock screen does not offer them.
  bool _roomMode = false;

  /// Enters or leaves the listening-room guest mode of the media session.
  Future<void> setRoomMode(bool on) async {
    if (_roomMode == on) return;
    _roomMode = on;
    final existing = player.state.settings.mediaSession;
    if (existing == null) return;
    await player.setMediaSession(
      existing.copyWith(
        actions: on
            ? {
                for (final a in _sessionActions)
                  if (a != MediaAction.setShuffle &&
                      a != MediaAction.setRepeatMode)
                    a,
              }
            : _sessionActions,
      ),
    );
  }

  void _listenToSessionCommands() {
    player.stream.mediaSessionCommands.listen((command) {
      switch (command) {
        case MediaSessionCommandSetShuffle(:final shuffle):
          if (_roomMode) {
            // The host's playlist, not ours: undo it (a guest's playlist
            // is never shuffled — the room's order is the host's).
            if (shuffle) {
              unawaited(player.setShuffle(false).catchError((Object _) {}));
            }
          } else {
            // mpv already reordered (or is about to): the queue follows,
            // as for the app's own shuffle button.
            unawaited(
              (shuffle ? _shuffle(asked: true) : _unshuffle(asked: true))
                  .catchError((Object _) {}),
            );
          }
        case MediaSessionCommandSetRepeatMode():
          if (_roomMode) {
            // Likewise: a guest never loops on its own, it follows.
            unawaited(
              player
                  .setLoop(TrackRepeatMode.off.loop)
                  .catchError((Object _) {}),
            );
          }
        case MediaSessionCommandPlay() || MediaSessionCommandPlayPause()
            when _failed && !_roomMode:
          // The engine's own play did nothing if no file is open.
          unawaited(play());
        case MediaSessionCommandStop():
          final reopening = _reopenStopped();
          _reopening = reopening;
          unawaited(
            reopening.whenComplete(() {
              if (identical(_reopening, reopening)) _reopening = null;
            }),
          );
        default:
          break;
      }
    });
  }

  /// The system's Stop is a pause: mpv_audio_kit has just emptied the
  /// player's playlist, and the queue goes back in it, paused where it was.
  Future<void> _reopenStopped() async {
    if (queue.value.isEmpty) return;
    final state = player.state.playback;
    final entry = _currentEntry();
    final key = _shown[entry < 0 ? 0 : entry];
    // At the end there is nothing to go on from.
    final at = state.completed ? Duration.zero : position;
    _stoppedAt = at;
    final load = ++_loads;
    final emptied = state.playlist.items.isEmpty
        ? Future<void>.value()
        : player.stream.playlist
              .firstWhere((p) => p.items.isEmpty)
              .timeout(const Duration(seconds: 1));
    // Edits made meanwhile wait for the queue to be open.
    final ready = Completer<void>();
    _edits = ready.future;
    try {
      try {
        await emptied;
      } catch (_) {
        // No word of it: opening replaces whatever is there.
      }
      if (load != _loads) return;
      await _open(key, play: false, at: at);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'player',
        key: 'reopen-stopped',
        context: 'putting the queue back after a stop',
      );
    } finally {
      ready.complete();
    }
  }

  /// The OS media-session capabilities Flumael advertises. Interruptions (phone
  /// calls, focus loss) are handled natively via
  /// [InterruptionPolicy.pauseAndResume].
  Future<void> _enableMediaSession() async {
    // artwork (embedded) and interruptionPolicy (pauseAndResume) are the
    // MediaSession defaults; we only widen the advertised action set and
    // name the app, which Linux and Windows show beside the controls.
    // Next / previous are not auto-applied: see the class comment.
    await player.setMediaSession(
      const MediaSession(
        actions: _sessionActions,
        autoApplyPlaylistNavigation: false,
        appName: 'Flumael',
        // The app's id, which names its menu entry.
        desktopEntry: 'io.github.ales_drnz.flumael',
      ),
    );
  }

  /// Pushes the current track's metadata + artwork to the OS media session.
  /// Called whenever the current track changes.
  Future<void> _publishSessionMetadata(PlayableTrack? track) async {
    final existing = player.state.settings.mediaSession;
    if (existing == null) return;
    if (track == null) {
      await player.setMediaSession(
        existing.copyWith(
          title: null,
          artist: null,
          album: null,
          duration: null,
          artwork: MediaSessionArtwork.embedded,
        ),
      );
      return;
    }
    // A resolved artUri (file/network) feeds the lockscreen directly; with
    // none, fall back to mpv's own embedded-cover extraction (covers local
    // files whose art lives in the tags).
    final art = track.artUri != null
        ? MediaSessionArtwork.uri(track.artUri!)
        : MediaSessionArtwork.embedded;
    await player.setMediaSession(
      existing.copyWith(
        title: track.title,
        artist: track.artist,
        album: track.album,
        duration: track.duration,
        artwork: art,
      ),
    );
  }

  // ── Stream resolver ───────────────────────────────

  void setStreamResolver(StreamResolver resolver) => _streamResolver = resolver;

  /// The player's source resolver: it runs before every open, the early one
  /// of the next track included, and once more after an open that failed.
  ///
  /// The entry's own URL is its identity; [SourceResolveRequest.uri] is what
  /// it was last resolved to.
  Future<String?> _resolveSource(SourceResolveRequest request) async {
    final marker = request.media.uri;
    String? url;
    try {
      url = await _streamResolver?.call(marker, isRetry: request.isRetry);
    } catch (e, s) {
      // The player waits for the network only on an error of `dart:io`; a
      // server client's own reads as a refusal, and skips the track.
      if (!isNetworkFailure(e)) rethrow;
      Error.throwWithStackTrace(TimeoutException('$e'), s);
    }
    // The one scheme mpv has no word of.
    if (url == null && marker.startsWith('plex-transcode://')) {
      ErrorReporter.reportOnce(
        StateError('unknown transcode session'),
        StackTrace.current,
        source: 'player',
        key: 'unknown-stream',
        context: 'resolving the stream URL',
      );
    }
    return url;
  }

  /// Gives the current track mpv's length when its own is unknown, so that
  /// the seek bar has an end: a real length goes on the entity, an estimate
  /// from the bitrate only beside it ([PlayableTrack.estimatedDuration]).
  ///
  /// On the queue entry too: stamped on `current` alone, the next patch of
  /// the entry (the lyrics arriving) would put the unknown length back.
  void _stampDuration() {
    final cur = current.value;
    if (cur == null || cur.track.durationTicks != null) return;
    final state = player.state;
    // While a file opens the length is already its own, and the current
    // track can still be the one before.
    if (state.network.buffering) return;
    if (state.playback.playlist.current?.uri != cur.id) return;
    final length = state.playback.duration;
    if (length <= Duration.zero) return;
    if (!state.playback.durationEstimated) {
      patchTrack(
        cur.copyWith(
          track: cur.track.copyWith(durationTicks: length.inMicroseconds * 10),
        ),
      );
      return;
    }
    final known = cur.estimatedDuration;
    if (known != null && (length - known).abs() < const Duration(seconds: 1)) {
      return;
    }
    patchTrack(cur.copyWith(estimatedDuration: length));
  }

  void _listenToDuration() {
    player.stream.duration.listen((duration) {
      if (duration > Duration.zero) _start = null;
      _stampDuration();
    });
    player.stream.durationEstimated.listen((_) => _stampDuration());
    player.stream.buffering.listen((_) => _stampDuration());
  }

  // ── Snapshot ──────────────────────────────────────────────────────────

  PlaybackProcessing _processing() {
    if (player.state.playback.completed) return PlaybackProcessing.completed;
    if (player.state.network.buffering || player.state.network.pausedForCache) {
      return PlaybackProcessing.buffering;
    }
    return PlaybackProcessing.ready;
  }

  bool _pendingSnapshot = false;
  void _scheduleSnapshot() {
    if (_pendingSnapshot) return;
    _pendingSnapshot = true;
    Future.microtask(() {
      _pendingSnapshot = false;
      _publishSnapshot();
    });
  }

  /// Where the current track is in [queue], or -1.
  ///
  /// The same track can be queued twice, and its id alone finds the first:
  /// the entry mpv is on is the one, or the one it was on while its word of an
  /// edit has yet to come.
  int _currentEntry() {
    final id = current.value?.id;
    if (id == null) return -1;
    final Playlist(:items, index: at) = player.state.playback.playlist;
    if (at >= 0 && at < items.length && items[at].uri == id && _isHeld(items)) {
      final entry = _shown.indexOf(_held[at]);
      if (entry >= 0) {
        _playing = _held[at];
        return entry;
      }
    }
    if (_playing case final key? when _uris[key] == id) {
      final entry = _shown.indexOf(key);
      if (entry >= 0) return entry;
    }
    final list = queue.value;
    var found = -1;
    for (var i = 0; i < list.length; i++) {
      if (list[i].id != id) continue;
      if (found < 0 || (i - at).abs() < (found - at).abs()) found = i;
    }
    return found;
  }

  void _publishSnapshot({int? queueIndexOverride}) {
    final playlist = player.state.playback.playlist;
    final repeat = TrackRepeatMode.fromLoop(player.state.playback.loop);
    final qLen = queue.value.length;
    // Prefer the position of the accepted current track: raw
    // playlist.index can transiently point at the outgoing entry during
    // an openAll transition, and mapping that number onto the new queue
    // would flash the wrong row in index-bound UI (queue sheet, mini
    // player). Falls back to the raw index for cache-miss edge cases.
    final entry = _currentEntry();
    final index = entry >= 0
        ? entry
        : (playlist.index >= 0 && playlist.index < qLen ? playlist.index : 0);
    final hasNext = index < qLen - 1 || repeat == TrackRepeatMode.all;
    snapshot.add(
      PlaybackSnapshot(
        playing: player.state.playback.playing,
        playWhenReady: player.state.playback.playWhenReady,
        processing: _processing(),
        repeatMode: repeat,
        shuffle: player.state.playback.shuffle,
        speed: player.state.settings.rate,
        queueIndex: queueIndexOverride ?? index,
        hasNext: hasNext,
        hasPrevious: index > 0,
      ),
    );
  }

  // ── Transport ─────────────────────────────────────────────────────────

  Future<void> play() async {
    // A play right after the system's Stop waits for the queue to be back.
    final asked = ++_asked;
    _wanted = true;
    if (_reopening case final reopening?) await reopening;
    if (await _openAgain(asked)) return;
    await player.play();
  }

  /// Opens the current entry again for [play], when the engine was left with
  /// no file. A room's guest does not: it asks for play at every tick.
  Future<bool> _openAgain(int asked, {bool fromStart = false}) async {
    if (!_failed || _roomMode || !await _hasNoFile()) return false;
    if (asked != _asked) return true;
    final entry = _currentEntry();
    if (entry < 0) return false;
    final start = _start;
    final load = _loads;
    _failed = false;
    await skipToIndex(entry);
    if (asked != _asked || load != _loads) return true;
    await player.play();
    if (fromStart || start == null || start.$1 != _shown[entry]) return true;
    await _seekToStart(start.$2);
    return true;
  }

  Future<bool> _hasNoFile() async =>
      await player.getRawProperty('idle-active') == 'yes';

  Future<void> pause() async {
    _asked++;
    _wanted = false;
    await player.pause();
  }

  Future<void> seek(Duration position) async {
    if (_reopening case final reopening?) await reopening;
    _stoppedAt = null;
    await player.seek(position);
    _scheduleSnapshot();
  }

  Future<void> skipToNext() async {
    if (!snapshot.value.hasNext) return;
    if (_reopening case final reopening?) await reopening;
    _stoppedAt = null;
    _beginTransition();
    await player.next();
  }

  /// Whether "previous" goes back to the start of the track playing.
  bool get previousRestarts =>
      position > const Duration(seconds: 3) ||
      player.state.playback.playlist.index <= 0;

  Future<void> skipToPrevious() async {
    if (_reopening case final reopening?) await reopening;
    if (previousRestarts) {
      _stoppedAt = null;
      await player.seek(Duration.zero);
      return;
    }
    _stoppedAt = null;
    _beginTransition();
    await player.previous();
  }

  Future<void> skipToIndex(int index) async {
    if (index < 0 || index >= _shown.length) return;
    final key = _shown[index];
    if (_reopening case final reopening?) await reopening;
    var at = _held.indexOf(key);
    if (at < 0) {
      // It is on its way into the player.
      await _edits;
      at = _held.indexOf(key);
      if (at < 0) return;
    }
    _stoppedAt = null;
    await player.jump(at);
  }

  /// Moves the entry at [oldIndex] before the one at [newIndex].
  Future<void> moveQueueItem(int oldIndex, int newIndex) async {
    handMade = true;
    final keys = [..._shown];
    final key = keys.removeAt(oldIndex);
    keys.insert(newIndex > oldIndex ? newIndex - 1 : newIndex, key);
    _show(keys);
    await _edit(_follow);
  }

  /// Publishes an immediate snapshot so the UI reflects a skip/jump before
  /// mpv's playlist event lands.
  void _beginTransition() {
    _publishSnapshot(queueIndexOverride: snapshot.value.queueIndex);
  }

  /// Shuffle on or off, the way the shuffle button means it: mpv reorders
  /// its playlist (`playlist-shuffle` / `playlist-unshuffle`), the queue
  /// follows it (see [_followPlaylistOrder]) and, turning it on, the track
  /// that is playing moves to the front — otherwise it lands anywhere and
  /// everything shuffled in front of it counts as already played.
  ///
  /// Off, the queue is again in the order it had before, also when it was
  /// started shuffled ([startOrder]), and what plays goes on from its place.
  Future<void> setShuffle(bool enabled) => enabled ? _shuffle() : _unshuffle();

  /// [asked]: mpv_audio_kit has told the player to shuffle already.
  Future<void> _shuffle({bool asked = false}) => _edit((step) async {
    if (!asked && !await _follow(step)) return;
    _startOrder ??= [for (final t in queue.value) t.id];
    _shuffledByPlayer = true;
    if (!await _reorder(step, true, asked: asked)) return;
    final at = _currentEntry();
    if (at > 0) {
      final keys = [..._shown];
      _show(keys..insert(0, keys.removeAt(at)));
    }
    await _follow(step);
  });

  /// Has mpv shuffle its playlist, or put it back, and the queue follow.
  /// False when the queue was replaced meanwhile.
  Future<bool> _reorder(
    Future<bool> Function(Future<void> Function() command) step,
    bool shuffle, {
    required bool asked,
  }) async {
    if (!asked) {
      // The word of an edit just made is not the new order.
      if (!_isHeld(player.state.playback.playlist.items)) {
        try {
          await player.stream.playlist
              .firstWhere((p) => _isHeld(p.items))
              .timeout(const Duration(milliseconds: 500));
        } catch (_) {
          // None came: what is said next is the order.
        }
        if (!await step(Future.value)) return false;
      }
    }
    final followed = _expectReorder();
    if (!asked && !await step(() => player.setShuffle(shuffle))) return false;
    await followed;
    if (!await step(Future.value)) return false;
    // Its word may have come before it was awaited.
    _followPlaylistOrder(player.state.playback.playlist);
    return true;
  }

  /// Puts the queue back in [_startOrder]. [asked]: as for [_shuffle].
  Future<void> _unshuffle({bool asked = false}) => _edit((step) async {
    if (_shuffledByPlayer) {
      if (!asked && !await _follow(step)) return;
      if (!await _reorder(step, false, asked: asked)) return;
    } else if (!asked) {
      await setShuffleFlag(false);
    }
    final order = _startOrder;
    _startOrder = null;
    _shuffledByPlayer = false;
    // What mpv does not know: a queue started shuffled, and what was added
    // since.
    if (order != null) {
      final keys = _shown;
      final target = orderedBy([for (final t in queue.value) t.id], order);
      _show([for (final i in target) keys[i]]);
      _scheduleSnapshot();
    }
    await _follow(step);
  });

  /// The place of each entry of [queue] in [startOrder], to be saved: ids do
  /// not outlive the queue. Null when no such order is known.
  List<int>? get startRanks {
    final order = _startOrder;
    if (order == null) return null;
    final list = queue.value;
    final target = orderedBy([for (final t in list) t.id], order);
    final ranks = List.filled(list.length, 0);
    for (final (rank, i) in target.indexed) {
      ranks[i] = rank;
    }
    return ranks;
  }

  /// The order of [tracks] by [ranks] ([startRanks]), as entry ids.
  static List<String>? orderOf(List<PlayableTrack> tracks, List<int>? ranks) {
    if (ranks == null || ranks.length != tracks.length) return null;
    final by = [for (var i = 0; i < tracks.length; i++) i]
      ..sort((a, b) => ranks[a].compareTo(ranks[b]));
    return [for (final i in by) tracks[i].id];
  }

  /// Where the entries [ids] go to stand as [order] has them, as indices of
  /// [ids]. One that [order] does not name goes to the end.
  static List<int> orderedBy(List<String> ids, List<String> order) {
    final places = <String, List<int>>{};
    for (var i = ids.length - 1; i >= 0; i--) {
      (places[ids[i]] ??= []).add(i);
    }
    final out = <int>[];
    for (final id in order) {
      final left = places[id];
      if (left != null && left.isNotEmpty) out.add(left.removeLast());
    }
    if (out.length < ids.length) {
      final placed = out.toSet();
      for (var i = 0; i < ids.length; i++) {
        if (!placed.contains(i)) out.add(i);
      }
    }
    return out;
  }

  /// The next playlist reorder, within half a second, is a shuffle toggle the queue
  /// should follow (see [_followPlaylistOrder]). Completes when it has, or
  /// when none came: the order was that one already.
  Future<void> _expectReorder() {
    _reordered();
    _reorderExpected = true;
    final followed = _reorderFollowed = Completer<void>();
    _reorderTimer = Timer(const Duration(milliseconds: 500), _reordered);
    return followed.future;
  }

  /// No reorder is awaited any more.
  void _reordered() {
    _reorderTimer?.cancel();
    _reorderExpected = false;
    final followed = _reorderFollowed;
    _reorderFollowed = null;
    followed?.complete();
  }

  /// Only the flag, with the playlist as it is: a queue that was already
  /// built shuffled ("Shuffle" on an album) shows shuffle on, and one
  /// built in order ("Play") shows it off. `setShuffle` would reshuffle it.
  /// mpv's `shuffle` option only reorders a playlist it loads itself,
  /// which this app never does (see `openAll`).
  Future<void> setShuffleFlag(bool enabled) async {
    if (player.state.playback.shuffle == enabled) return;
    await player.setRawProperty('shuffle', enabled ? 'yes' : 'no');
  }

  Future<void> setRepeat(TrackRepeatMode mode) async =>
      player.setLoop(mode.loop);

  /// A reorder of mpv's own (a shuffle toggle) the queue should follow.
  bool _reorderExpected = false;
  Timer? _reorderTimer;
  Completer<void>? _reorderFollowed;

  /// Makes [queue] take the order of mpv's [playlist], when it holds the same
  /// entries as before in a different order. Returns whether it did.
  ///
  /// Only right after a shuffle toggle ([_reorderExpected]): at any other
  /// moment a playlist event can still describe the order from before one
  /// of our own edits (a move lands in [queue] first, in mpv a round trip
  /// later), and following it would put the row back where it was.
  bool _followPlaylistOrder(Playlist playlist) {
    final Playlist(:items, :index) = playlist;
    if (items.isEmpty || items.length != _held.length || _isHeld(items)) {
      return false;
    }
    // The same track can be queued twice: take each entry once, and the one
    // playing where mpv is.
    final playing = _playing;
    final keep =
        playing != null &&
        index >= 0 &&
        index < items.length &&
        items[index].uri == _uris[playing] &&
        _held.contains(playing);
    final byUri = <String, List<int>>{};
    for (final key in _held.reversed) {
      if (keep && key == playing) continue;
      (byUri[_uris[key]!] ??= []).add(key);
    }
    final order = <int>[];
    for (final (i, m) in items.indexed) {
      if (keep && i == index) {
        order.add(playing);
        continue;
      }
      final left = byUri[m.uri];
      if (left == null || left.isEmpty) return false;
      order.add(left.removeLast());
    }
    final before = _held.toSet();
    _held = order;
    _show(_withEdits(order, before));
    return true;
  }

  /// The player's new [order] with what was added to the queue and taken out
  /// of it while the player, which held [before], was shuffling: what was
  /// added last stays last, the rest after the entry it was put after.
  List<int> _withEdits(List<int> order, Set<int> before) {
    final shown = _shown.toSet();
    final out = [
      for (final key in order)
        if (shown.contains(key)) key,
    ];
    var tail = _shown.length;
    while (tail > 0 && !before.contains(_shown[tail - 1])) {
      tail--;
    }
    if (tail > 0 && _shown[tail - 1] == _playing) tail = _shown.length;
    for (var i = 0; i < tail; i++) {
      if (before.contains(_shown[i])) continue;
      out.insert(i == 0 ? 0 : out.indexOf(_shown[i - 1]) + 1, _shown[i]);
    }
    return out..addAll(_shown.skip(tail));
  }

  /// Removes the queue entry at [index] — never the one playing (mpv would
  /// stop it); [skipToIndex] first for that.
  Future<void> removeQueueItem(int index, {int count = 1}) async {
    if (index < 0 || index + count > _shown.length) return;
    final now = _currentEntry();
    if (now >= index && now < index + count) return;
    _show([..._shown]..removeRange(index, index + count));
    _scheduleSnapshot();
    await _edit(_follow);
  }

  /// Removes everything after the track that is playing.
  Future<void> clearUpcoming() async {
    final entry = _currentEntry();
    final cur = entry < 0 ? snapshot.value.queueIndex : entry;
    if (cur < 0 || cur >= _shown.length - 1) return;
    _show(_shown.sublist(0, cur + 1));
    _scheduleSnapshot();
    await _edit(_follow);
  }

  // ── Queue ops ─────────────────────────────────────────────────────────

  /// Replaces the queue with [tracks] and starts playback at [index] —
  /// from [at] when given, and paused when [play] is false (a listening
  /// room's guest puts its own queue back this way when it leaves).
  ///
  /// [startOrder] is the order [tracks] had before they were shuffled, as
  /// their ids: turning shuffle off puts them back in it.
  Future<void> playQueue(
    List<PlayableTrack> tracks, {
    int index = 0,
    bool play = true,
    Duration? at,
    List<String>? startOrder,
  }) async {
    if (tracks.isEmpty) return;
    _loads++;
    handMade = false;
    _stoppedAt = null;
    _startOrder = startOrder == null ? null : [...startOrder];
    _uris.clear();
    _shown = _keysFor(tracks);
    queue.add(List.unmodifiable(tracks));
    await _open(_shown[index.clamp(0, tracks.length - 1)], play: play, at: at);
  }

  /// Opens the queue in the player, in place of what is there, at the entry
  /// [start].
  Future<void> _open(int start, {required bool play, Duration? at}) async {
    final load = _loads;
    _shuffledByPlayer = false;
    _reordered();
    _playing = start;
    final track = queue.value[_shown.indexOf(start)];
    current.add(track);
    unawaited(_publishSessionMetadata(track));
    _beginTransition();
    _failed = false;
    _wanted = play;
    _start = at == null || at <= Duration.zero ? null : (start, at);
    // Edits made meanwhile wait for the queue to be open.
    final opened = Completer<void>();
    _edits = _edits.then((_) => opened.future);
    try {
      // An entry on its way into the old playlist would land in this one.
      if (_step case final step?) {
        await step;
        if (load != _loads) return;
      }
      _held = _shown;
      await player.openAll(
        [for (final key in _held) Media(_uris[key]!)],
        play: play,
        index: _held.indexOf(start),
      );
    } finally {
      opened.complete();
    }
    if (load != _loads) return;
    _publishSnapshot();
    if (at == null || at <= Duration.zero) return;
    await _seekToStart(at);
  }

  Future<void> _seekToStart(Duration at) async {
    try {
      // The file is still opening: it starts from there.
      await player.seek(at);
    } on MpvCommandException {
      // Not even opening: the engine is still letting go of a file that never
      // answered.
      final load = _loads;
      unawaited(
        player.stream.duration
            .firstWhere((d) => d > Duration.zero)
            .timeout(const Duration(seconds: 10))
            .then((_) async {
              if (load == _loads) await player.seek(at);
            })
            .catchError(_reportNoStart),
      );
    } catch (e, s) {
      _reportNoStart(e, s);
    }
  }

  static void _reportNoStart(Object e, StackTrace s) =>
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'player',
        key: 'start-position',
        context: 'starting a queue from its position',
      );

  /// Stops and empties the queue.
  Future<void> clear() async {
    final load = ++_loads;
    handMade = false;
    _startOrder = null;
    _stoppedAt = null;
    // Edits made meanwhile are of a queue that goes.
    final stopped = Completer<void>();
    _edits = _edits.then((_) => stopped.future);
    try {
      if (_step case final step?) {
        await step;
        if (load != _loads) return;
      }
      await player.stop();
      if (load != _loads) return;
      _shown = _held = const [];
      _uris.clear();
      _playing = null;
      queue.add(const []);
      current.add(null);
    } finally {
      stopped.complete();
    }
    unawaited(_publishSessionMetadata(null));
    _publishSnapshot();
  }

  /// Whether a speed other than 1 keeps the pitch (mpv's scaletempo).
  bool get pitchCorrection => player.state.settings.pitchCorrection;
  Future<void> setPitchCorrection(bool on) async {
    if (player.state.settings.pitchCorrection == on) return;
    await player.setPitchCorrection(on);
  }

  /// In a listening room everyone hears the same speed: while [on] it is the
  /// normal one, and the setting's comes back after.
  Future<void> holdNormalSpeed(bool on) => _mpv.holdNormalSpeed(on);

  /// The playback speed (1 = normal). A listening room's guest nudges it a
  /// percent or two to stay with the host; mpv keeps the pitch.
  Future<void> setRate(double rate) async {
    if ((player.state.settings.rate - rate).abs() < 0.0005) return;
    await player.setRate(rate);
  }

  /// Appends [tracks] to the queue, in order — one queue update for all of
  /// them. [byHand]: the user did it.
  Future<void> addAllToQueue(
    List<PlayableTrack> tracks, {
    bool byHand = true,
  }) async {
    if (tracks.isEmpty) return;
    if (byHand) handMade = true;
    final added = _keysFor(tracks);
    _show([..._shown, ...added], added: added, tracks: tracks);
    _startOrder?.addAll([for (final t in tracks) t.id]);
    await _edit(_follow);
  }

  /// Inserts [tracks] in order right after the track that is playing, or after
  /// the entry [after] while that is still to come.
  Future<void> playAllNext(List<PlayableTrack> tracks, {String? after}) async {
    if (tracks.isEmpty) return;
    handMade = true;
    final now = _currentEntry();
    final idx = now < 0 || after == null
        ? now
        : math.max(now, queue.value.indexWhere((t) => t.id == after, now));
    after = idx >= 0 ? queue.value[idx].id : '';
    _insert(idx >= 0 ? idx + 1 : _shown.length, tracks);
    if (_startOrder case final order?) {
      final at = order.indexOf(after);
      order.insertAll(at < 0 ? order.length : at + 1, [
        for (final t in tracks) t.id,
      ]);
    }
    await _edit(_follow);
  }

  /// Plays [track] at once, right after the current one: the rest follows it.
  /// The current one starts again, and one still to come moves up.
  Future<void> playNow(PlayableTrack track) async {
    final list = queue.value;
    final now = _currentEntry();
    if (now < 0) {
      final order = _startOrder;
      return playQueue(
        [...list, track],
        index: list.length,
        startOrder: order == null ? null : [...order, track.id],
      );
    }
    if (list[now].id == track.id) {
      final asked = ++_asked;
      _wanted = true;
      if (await _openAgain(asked, fromStart: true)) return;
      await seek(Duration.zero);
      return play();
    }
    // Something played is not something put in the queue by hand.
    final byHand = handMade;
    final later = list.indexWhere((t) => t.id == track.id, now + 1);
    final edit = switch (later) {
      < 0 => playAllNext([track]),
      _ when later == now + 1 => Future<void>.value(),
      _ => moveQueueItem(later, now + 1),
    };
    handMade = byHand;
    final load = _loads;
    await skipToIndex(now + 1);
    await edit;
    if (load == _loads) await play();
  }

  void _insert(int at, List<PlayableTrack> tracks) {
    final added = _keysFor(tracks);
    _show([..._shown]..insertAll(at, added), added: added, tracks: tracks);
  }

  /// Puts [tracks] back where they were taken out, from [at], after the
  /// entry whose id is [after]. Never before the one playing; not at all in a
  /// queue that has been replaced since.
  Future<void> restoreToQueue(
    List<PlayableTrack> tracks, {
    required int at,
    required String after,
  }) async {
    final list = queue.value;
    var place = at;
    if (at < 1 || at > list.length || list[at - 1].id != after) {
      place = list.indexWhere((t) => t.id == after) + 1;
      if (place == 0) return;
    }
    final current = _currentEntry();
    if (place <= current) place = current + 1;
    _insert(place, tracks);
    _scheduleSnapshot();
    await _edit(_follow);
  }

  /// Replaces the current track's metadata in place (favourite toggled,
  /// artwork resolved) without restarting playback.
  void updateCurrent(PlayableTrack track) {
    current.add(track);
    _patchQueue(track);
    unawaited(_publishSessionMetadata(track));
  }

  /// Replaces the queue entry with [track]'s id, and the current track too
  /// if it is that one. Unlike [updateCurrent] this is safe for a track
  /// that is not playing: it never makes [track] current.
  void patchTrack(PlayableTrack track) {
    _patchQueue(track);
    if (current.value?.id == track.id) {
      current.add(track);
      unawaited(_publishSessionMetadata(track));
    }
  }

  /// Every copy of [track] in the queue, each with its own place in a room.
  void _patchQueue(PlayableTrack track) {
    if (!queue.value.any((t) => t.id == track.id)) return;
    queue.add([
      for (final t in queue.value)
        t.id == track.id ? track.copyWith(room: t.room) : t,
    ]);
  }

  // ── Settings / stats passthrough ──────────────────────────────────────

  Future<void> setVolume(double volume) => _mpv.setVolume(volume);
  Future<void> updateSettings(Map<String, dynamic> extras) =>
      _mpv.updateSettings(extras);

  /// The outputs there are now, and then at every change.
  Stream<List<Device>> get audioDevices => _mpv.audioDevices;

  /// The output chosen, while it is not there and the system's is in use.
  ValueListenable<String?> get missingDevice => _mpv.missingDevice;

  /// The track playing, for ReplayGain (see `effectiveReplayGain`).
  Future<void> setReplayGainContext(ReplayGainContext context) =>
      _mpv.setReplayGainContext(context);

  Future<void> refreshStats() async {
    final stats = await _mpv.getEngineStats();
    final out = <String, String>{};
    stats.forEach((k, v) {
      if (k == 'type') return;
      final s = v?.toString();
      if (s != null && s.isNotEmpty && s != 'null') out[k] = s;
    });
    if (out.isNotEmpty) engineStats.addIfChanged(out, mapEquals);
  }

  // ── Events ────────────────────────────────────────────────────────────

  void _listenToEvents() {
    player.stream.playing.listen((_) => _scheduleSnapshot());
    player.stream.playWhenReady.listen((_) => _scheduleSnapshot());
    player.stream.buffering.listen((_) => _scheduleSnapshot());
    player.stream.pausedForCache.listen((_) => _scheduleSnapshot());
    player.stream.completed.listen((completed) {
      _scheduleSnapshot();
      // The last track sends no end: it stays open on it.
      if (completed) {
        final network = player.state.network;
        _reportCut(network.readError, network.skippedSegments);
      }
    });
    player.stream.endFile.listen((event) {
      if (event.reason == MpvEndFileReason.eof) {
        _reportCut(event.readError, event.skippedSegments);
      }
    });
    player.stream.shuffle.listen((_) => _scheduleSnapshot());
    player.stream.loop.listen((_) => _scheduleSnapshot());
    player.stream.volume.listen((_) => _scheduleSnapshot());

    // A dropped connection is the player's to mend: it keeps the track and
    // reads it again once the network is back.
    player.stream.error.listen((error) {
      _reportEngineError(error);
      _scheduleSnapshot();
      if (error is EndFileError) unawaited(_onFailed());
    });
    player.stream.internalLog.listen((entry) {
      if (!entry.text.startsWith('Source resolver')) return;
      ErrorReporter.reportOnce(
        entry.text,
        null,
        source: 'player',
        key: 'source-resolver',
        context: 'resolving the stream URL',
      );
    });

    player.stream.playlist.listen((playlist) {
      if (_reorderExpected && _followPlaylistOrder(playlist)) {
        _reordered();
      }
      final index = playlist.index;
      if (index >= 0 && index < playlist.items.length) {
        final currentMedia = playlist.items[index];
        // URI match ONLY — no positional fallback. During an openAll
        // transition the engine truthfully reports the OUTGOING entry as
        // current while the new queue builds up; a positional fallback
        // would map that frame onto the new queue and flash track 1
        // before the selected one. URI matching is sufficient: the
        // engine re-attaches the original Media (our mediaId) from its
        // cache even when hooks or the source resolver rewrote the URL.
        // The same track can be queued twice: the copy mpv is on, first.
        final list = queue.value;
        PlayableTrack? matching;
        if (index < list.length && list[index].id == currentMedia.uri) {
          matching = list[index];
        } else {
          for (final t in list) {
            if (t.id == currentMedia.uri) {
              matching = t;
              break;
            }
          }
        }

        if (matching != null && current.value?.id != matching.id) {
          if (_reopening == null) _stoppedAt = null;
          current.add(matching);
          unawaited(_publishSessionMetadata(matching));
          _publishSnapshot();
          _stampDuration();
          return;
        }

        // Same track: adopt mpv-extracted embedded cover (data: URI) if the
        // current entry doesn't have one yet.
        final embeddedArtUri = currentMedia.extras?['artUri'] as String?;
        final cur = current.value;
        if (embeddedArtUri != null &&
            embeddedArtUri.startsWith('data:') &&
            cur != null &&
            cur.artUri?.toString() != embeddedArtUri) {
          // On the queue entry too (see [_listenToDuration]).
          patchTrack(cur.copyWith(artUri: Uri.parse(embeddedArtUri)));
        }
      }
      _scheduleSnapshot();
    });

    // Only while something shows them (the track info sheet), which is almost
    // never.
    _statsTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (player.state.playback.playing && engineStats.hasListener) {
        refreshStats();
      }
    });
  }

  /// Reports a track that ended as if whole, with a part never heard.
  static void _reportCut(bool? readError, int? skipped) {
    if (readError != true && (skipped ?? 0) == 0) return;
    ErrorReporter.reportOnce(
      StateError('read error: ${readError ?? false}, skipped: ${skipped ?? 0}'),
      null,
      source: 'player',
      key: 'cut-short',
      context: 'playing a track to its end',
    );
  }

  /// Says that nothing plays, unless the engine went on to another track.
  Future<void> _onFailed() async {
    _failed = true;
    final asked = _asked;
    final load = _loads;
    if (!_wanted || _roomMode || !await _hasNoFile()) return;
    if (asked != _asked || load != _loads || _couldNotPlay.isClosed) return;
    _wanted = false;
    _couldNotPlay.add(++_failures);
  }

  /// Reports what keeps a track from being heard. mpv's other error lines
  /// are warnings about a stream that goes on playing, and a failed attempt
  /// to reach the network is followed by another.
  static void _reportEngineError(PlayerError error) {
    final (key, context) = switch (error) {
      EndFileError(:final code) => ('end-file-$code', 'playing a track'),
      LogError(prefix: 'mpv_audio_kit') => (
        'audio-output',
        'opening the audio output',
      ),
      NetworkError(givenUp: true) => (
        'network-given-up',
        'waiting for the network',
      ),
      LogError() || NetworkError() => (null, null),
    };
    if (key == null) return;
    ErrorReporter.reportOnce(
      error,
      null,
      source: 'player',
      key: key,
      context: context,
    );
  }

  Future<void> dispose() async {
    _statsTimer?.cancel();
    _reorderTimer?.cancel();
    await _mpv.dispose();
    await current.close();
    await queue.close();
    await snapshot.close();
    await engineStats.close();
    await _couldNotPlay.close();
  }
}

extension CurrentEntry on PlaybackService {
  /// Where in the queue the player is, or -1. The same track can be queued
  /// twice, and its id alone finds the first.
  int get currentIndex {
    final id = current.value?.id;
    if (id == null) return -1;
    final list = queue.value;
    final at = snapshot.value.queueIndex;
    if (at >= 0 && at < list.length && list[at].id == id) return at;
    return list.indexWhere((t) => t.id == id);
  }

  PlayableTrack? get currentEntry {
    final at = currentIndex;
    return at < 0 ? current.value : queue.value[at];
  }
}
