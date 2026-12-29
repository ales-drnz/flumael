import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Android's back gesture on a surface that opens with [value]: the player,
/// and a phone's sheet in it.
///
/// Held, the gesture only previews: a full swipe takes the surface [peek] of
/// the way. Let go it is [settle]d at 0, or taken back at 1, with the speed it
/// has. A page's own gesture is its route's.
class BackFollow {
  BackFollow({
    required TickerProvider vsync,
    required this.value,
    required this.settle,
  }) {
    _pace = vsync.createTicker(_onTick);
  }

  final AnimationController value;
  final void Function(double target, double velocity) settle;

  static const double peek = 0.15;

  /// The system says how far the finger is, never how fast it goes.
  late final Ticker _pace;
  Duration _last = Duration.zero;
  double _was = 0;
  double _speed = 0;

  bool _held = false;
  bool _follows = false;
  double _from = 1;

  bool get held => _held;

  /// Under reduce motion it does not [follows]: only its end counts.
  void start({required bool follows}) {
    drop();
    _held = true;
    _follows = follows;
    if (!follows) return;
    value.stop();
    _from = _was = value.value;
    _last = Duration.zero;
    _speed = 0;
    _pace.start();
  }

  void to(double progress) {
    if (!_held || !_follows) return;
    value.value = _from * (1 - peek * progress.clamp(0.0, 1.0));
  }

  void commit() => _end(0);

  void cancel() => _end(1);

  /// Something else moves the surface now: the rest of the gesture is
  /// nothing.
  void drop() {
    _held = false;
    _pace.stop();
  }

  void dispose() {
    drop();
    _pace.dispose();
  }

  void _end(double target) {
    if (!_held) return;
    drop();
    if (_follows) {
      settle(target, _speed);
    } else if (target == 0) {
      settle(0, 0);
    }
  }

  void _onTick(Duration elapsed) {
    final dt =
        (elapsed - _last).inMicroseconds / Duration.microsecondsPerSecond;
    if (dt <= 0) return;
    final now = value.value;
    _speed = (_speed + (now - _was) / dt) / 2;
    _was = now;
    _last = elapsed;
  }

  /// How large the player is drawn at [e] of its way after a gesture took it
  /// from the whole window: smaller as far as the gesture goes, and whole
  /// again in its place.
  static double drawnIn(double e) {
    final out = e > 1 - peek ? (1 - e) / peek : e / (1 - peek);
    final rest = 1 - out.clamp(0.0, 1.0);
    return 1 - 0.1 * (1 - math.pow(rest, 2));
  }
}

/// What of the open player goes back before the player does: a phone's sheet,
/// which puts itself here.
class PlayerBack {
  BackFollow? sheet;
}
