import 'dart:async';

import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Right after a track change mpv can still report where the old file was: that
/// place is not the new track's.
class StalePosition {
  Duration? _at;
  Timer? _timer;

  /// Another track plays, and the position known is [position]. [onOver] runs if
  /// the player says nothing else for a while.
  void trackChanged(Duration position, VoidCallback onOver) {
    if (position <= const Duration(seconds: 2)) return;
    _at = position;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), () {
      _at = null;
      onOver();
    });
  }

  /// Whether [position] is still the old track's.
  bool holds(Duration position) {
    final at = _at;
    if (at == null) return false;
    if (position >= const Duration(seconds: 1) &&
        (position - at).abs() <= const Duration(seconds: 2)) {
      return true;
    }
    _at = null;
    _timer?.cancel();
    return false;
  }

  void dispose() => _timer?.cancel();
}

/// What a seek bar shows between the finger and the engine: the value under
/// the finger while dragging, the target until mpv says it got there, and
/// zero right after a track change while mpv still reports the old file's
/// position.
mixin SeekInteractionMixin<T extends ConsumerStatefulWidget>
    on ConsumerState<T> {
  /// The position shown in place of the engine's, in milliseconds.
  double? _held;
  bool _dragging = false;
  bool _awaitingSeek = false;

  String? _trackId;

  final _before = StalePosition();
  bool _stale = false;

  Timer? _seekTimer;
  StreamSubscription<void>? _seekDone;

  /// mpv may never report the end of a seek (a stalled stream): the bar goes
  /// back to the engine's position after this.
  static const Duration _seekLimit = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();
    _seekDone = ref
        .read(playbackServiceProvider)
        .seekCompletedStream
        .listen((_) => _release());
  }

  @override
  void dispose() {
    _before.dispose();
    _seekTimer?.cancel();
    _seekDone?.cancel();
    super.dispose();
  }

  void _release() {
    if (!mounted || !_awaitingSeek) return;
    _awaitingSeek = false;
    _seekTimer?.cancel();
    setState(() => _held = null);
  }

  /// Call in `build`, before [displayValueMs].
  void handleTrackChange(PlayableTrack? track, Duration position) {
    if (track?.id != _trackId) {
      final first = _trackId == null;
      _trackId = track?.id;
      if (first) return;
      _held = null;
      _dragging = false;
      _before.trackChanged(position, () => setState(() {}));
    }
    _stale = _before.holds(position);
  }

  void onDragStart() {
    _dragging = true;
    _awaitingSeek = false;
    _seekTimer?.cancel();
  }

  void onSliderChanged(double ms) => setState(() => _held = ms);

  void finalizeSeek(double ms) {
    // The track changed under the finger: this seek was for the last one.
    if (!_dragging && _held == null) return;
    _dragging = false;
    setState(() => _held = ms);
    _awaitingSeek = true;
    _seekTimer?.cancel();
    _seekTimer = Timer(_seekLimit, _release);
    ref
        .read(playerControllerProvider.notifier)
        .seek(Duration(milliseconds: ms.round()));
  }

  /// The position to show, in milliseconds.
  double displayValueMs(Duration position, Duration duration) =>
      (_held ?? (_stale ? 0 : position.inMilliseconds.toDouble())).clamp(
        0.0,
        duration.inMilliseconds.toDouble(),
      );
}
