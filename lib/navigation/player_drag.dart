import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The player under the finger, between its place in the window and the
/// whole of it.
///
/// A vertical drag on it moves [expansion] with the finger. Where its
/// content scrolls the list keeps the drag until it is at its top: pulling
/// further down then pulls the player closed. [settle] animates it to an end
/// with a starting velocity (in expansions per second).
class PlayerDrag {
  final AnimationController expansion;
  final void Function(double target, double velocity) settle;

  /// How far the player travels between closed and open, in pixels.
  double travel = 1;

  bool _pulling = false;

  /// How far the finger has to go back up before the list may follow it: what
  /// the player is still pulled down by. One finger moves one thing.
  double get held => _pulling ? (1 - expansion.value) * travel : 0;

  /// Where the player stood when the drag began (null between drags).
  double? _from;

  /// The ends of the way the finger has made since.
  double _lowest = 1;
  double _highest = 0;

  PlayerDrag({required this.expansion, required this.settle});

  /// A flick faster than this (expansions per second) goes its way.
  static const double flingVelocity = 0.3;

  /// Any drag past a tap's jitter goes on to the other end: the slightest
  /// pull down closes the player.
  static const double commitDistance = 4;

  /// Brought back farther than this from its farthest point, the drag was
  /// thought better of: the player goes back to where it was.
  static const double returnDistance = 24;

  void dragBy(double dy) {
    expansion.stop();
    _from ??= _lowest = _highest = expansion.value;
    final at = (expansion.value - dy / travel).clamp(0.0, 1.0);
    _lowest = math.min(_lowest, at);
    _highest = math.max(_highest, at);
    expansion.value = at;
  }

  void dragEnd(double vy) {
    final v = -vy / travel;
    final at = expansion.value;
    final from = _from ?? (at > 0.5 ? 1.0 : 0.0);
    final moved = at - from;
    final back = _from == null
        ? 0.0
        : moved > 0
        ? _highest - at
        : at - _lowest;
    _from = null;
    final double target;
    if (v.abs() > flingVelocity) {
      target = v > 0 ? 1.0 : 0.0;
    } else if (moved.abs() * travel > commitDistance &&
        back * travel <= returnDistance) {
      target = moved > 0 ? 1.0 : 0.0;
    } else {
      target = from > 0.5 ? 1.0 : 0.0;
    }
    settle(target, v);
  }

  /// The finger turned out not to be dragging. A tap also ends here: it leaves
  /// the player on the way it was making.
  void dragCancel() {
    if (_from != null) dragEnd(0);
  }

  /// Feed the open player's scroll notifications here.
  bool onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is OverscrollNotification &&
        n.dragDetails != null &&
        (n.overscroll < 0 || held > 0)) {
      _pulling = true;
      dragBy(-n.overscroll);
    } else if (n is ScrollEndNotification && _pulling) {
      _pulling = false;
      dragEnd(n.dragDetails?.velocity.pixelsPerSecond.dy ?? 0);
    }
    return false;
  }
}

/// The platform's scroll physics, except that a list at its top never
/// bounces past it: the overscroll is the player's ([PlayerDrag.onScroll]).
/// While the player is pulled down the list stands still, the finger going
/// back up included.
class _PlayerScrollPhysics extends ScrollPhysics {
  final PlayerDrag drag;

  const _PlayerScrollPhysics(this.drag, {super.parent});

  @override
  _PlayerScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      _PlayerScrollPhysics(drag, parent: buildParent(ancestor));

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final min = position.minScrollExtent;
    if (value < position.pixels && position.pixels <= min) {
      return value - position.pixels;
    }
    if (value < min && min < position.pixels) return value - min;
    if (drag.held > 0 && value > position.pixels) {
      return math.min(value - position.pixels, drag.held);
    }
    return super.applyBoundaryConditions(position, value);
  }

  /// Let go with the player pulled, the speed is the player's alone.
  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) => drag.held > 0
      ? null
      : super.createBallisticSimulation(position, velocity);
}

/// Puts [_PlayerScrollPhysics] under every list of [child] that sets none of
/// its own. [drag] is what those lists pull.
class PlayerScrollScope extends StatelessWidget {
  final PlayerDrag drag;
  final Widget child;

  const PlayerScrollScope({super.key, required this.drag, required this.child});

  @override
  Widget build(BuildContext context) {
    final behavior = ScrollConfiguration.of(context);
    return ScrollConfiguration(
      behavior: behavior.copyWith(
        physics: _PlayerScrollPhysics(
          drag,
          parent: behavior.getScrollPhysics(context),
        ),
      ),
      child: child,
    );
  }
}
