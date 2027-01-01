import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/providers/player_volume_provider.dart';
import 'package:flumael/player/audio/services/volume_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// When the music stops by itself.
@immutable
class SleepTimer {
  /// How many minutes are left, the one begun included; null: at the end of
  /// the track.
  final int? minutes;

  /// How long it was set for.
  final int? of;

  const SleepTimer.after(int this.of, {int? minutes}) : minutes = minutes ?? of;
  const SleepTimer.endOfTrack() : minutes = null, of = null;

  bool get atEnd => minutes == null;

  @override
  bool operator ==(Object other) =>
      other is SleepTimer && other.minutes == minutes && other.of == of;

  @override
  int get hashCode => Object.hash(minutes, of);
}

/// Stops the music after a while, or as the track ends: the queue stays, and
/// Play goes on from there. A guest of a room stops only their own sound. It
/// is never kept from one launch to the next.
final sleepTimerProvider = NotifierProvider<SleepTimerController, SleepTimer?>(
  SleepTimerController.new,
);

class SleepTimerController extends Notifier<SleepTimer?> {
  /// The choices, in minutes.
  static const List<int> choices = [15, 30, 45, 60];

  /// The sound goes down for this long before it stops.
  static const Duration fade = Duration(seconds: 10);
  static const Duration _step = Duration(milliseconds: 200);

  /// The pause lands this much before the end, or the next track is heard.
  static const Duration _before = Duration(milliseconds: 80);

  @visibleForTesting
  DateTime Function() now = DateTime.now;

  Timer? _timer;
  Timer? _fading;
  Timer? _end;
  StreamSubscription<Duration>? _position;
  StreamSubscription<bool>? _playing;

  @override
  SleepTimer? build() {
    ref.onDispose(_stopAll);
    return null;
  }

  void _stopAll() {
    _timer?.cancel();
    _end?.cancel();
    unawaited(_position?.cancel());
    unawaited(_playing?.cancel());
    _fading?.cancel();
    _timer = _end = _fading = null;
    _position = null;
    _playing = null;
  }

  void cancel() {
    final loud = _fading != null;
    _stopAll();
    state = null;
    if (loud) _volume(1);
  }

  void after(int minutes) {
    cancel();
    final end = now().add(Duration(minutes: minutes));
    _countDown(minutes, end);
    _playing = ref.read(playbackServiceProvider).playWhenReadyStream.listen((
      playing,
    ) {
      // It ended while the music was paused: there was nothing to stop.
      if (playing && _fading == null && !now().isBefore(end)) cancel();
    });
  }

  /// By the clock: a timer stands still while the device sleeps.
  void _countDown(int of, DateTime end) {
    final left = end.difference(now());
    if (left <= Duration.zero) return _fadeOut();
    final minutes = (left.inMicroseconds / Duration.microsecondsPerMinute)
        .ceil();
    state = SleepTimer.after(of, minutes: minutes);
    _timer = Timer(
      left - Duration(minutes: minutes - 1),
      () => _countDown(of, end),
    );
  }

  void atEndOfTrack() {
    cancel();
    state = const SleepTimer.endOfTrack();
    final service = ref.read(playbackServiceProvider);
    _position = service.positionStream.listen(_onPosition);
  }

  // ── After a while ──

  bool get _wanted =>
      ref.read(playerControllerProvider).value?.playWhenReady ?? false;

  /// [share] of the volume the user chose, which may change meanwhile.
  void _volume(double share) {
    final level = VolumeService.isMobile ? 1.0 : ref.read(playerVolumeProvider);
    ref.read(playerControllerProvider.notifier).setVolume(level * share);
  }

  void _fadeOut() {
    if (!_wanted) return cancel();
    final steps = fade.inMilliseconds ~/ _step.inMilliseconds;
    var done = 0;
    _fading = Timer.periodic(_step, (timer) async {
      // Paused by hand: there is nothing left to stop.
      if (!_wanted) return cancel();
      done++;
      if (done < steps) return _volume(1 - done / steps);
      timer.cancel();
      _volume(0);
      await ref.read(playerControllerProvider.notifier).pauseHere();
      // A moment for what is already on its way out.
      _fading = Timer(const Duration(milliseconds: 300), cancel);
    });
  }

  // ── At the end of the track ──

  Duration? _left(Duration position) {
    final length = ref.read(playbackServiceProvider).current.value?.duration;
    return length == null || length <= Duration.zero ? null : length - position;
  }

  void _onPosition(Duration position) {
    if (state?.atEnd != true) return;
    final left = _left(position);
    if (left == null || left > const Duration(seconds: 2)) {
      // Taken back, or another track.
      _end?.cancel();
      _end = null;
      return;
    }
    if (_end != null) return;
    final snapshot =
        ref.read(playerControllerProvider).value ?? const PlaybackSnapshot();
    if (!snapshot.playWhenReady) return;
    final real =
        (left - _before).inMilliseconds / math.max(0.1, snapshot.speed);
    _end = Timer(Duration(milliseconds: math.max(0, real.round())), _stopHere);
  }

  Future<void> _stopHere() async {
    _end = null;
    final service = ref.read(playbackServiceProvider);
    // It may have been taken back since the timer began.
    final left = _left(service.position);
    if (state?.atEnd != true ||
        !_wanted ||
        left == null ||
        left > const Duration(seconds: 1)) {
      return;
    }
    final player = ref.read(playerControllerProvider.notifier);
    final snapshot = ref.read(playerControllerProvider).value;
    final own = await player.pauseHere();
    // Play starts from the next one, or from the start of this, not from its
    // end.
    if (own && snapshot != null) {
      if (snapshot.repeatMode == TrackRepeatMode.one || !snapshot.hasNext) {
        player.seek(Duration.zero);
      } else {
        player.skipToNext();
      }
    }
    if (ref.mounted) cancel();
  }
}
