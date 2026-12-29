import 'dart:math' as math;

import 'package:flumael/theme/flumael_motion.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// Material's springs, named by what they move. A spatial one (shape, size,
/// place) may pass its target; an effects one (colour, opacity) never does.
abstract final class FlumaelSprings {
  /// A small control: a button's corners, a switch's knob.
  static const SpringDescription fast = Springs.expressiveFastSpatial;

  /// Part of a page: a card's cover, a menu.
  static const SpringDescription spatial = Springs.expressiveDefaultSpatial;

  /// What must not pass its target, or moves often.
  static const SpringDescription calm = Springs.standardDefaultSpatial;

  /// A large surface: the player, a phone's sheet and the menus' own, the
  /// column's turn. Critically damped: it comes to rest, and never bounces.
  static const SpringDescription surface = SpringDescription(
    mass: 1,
    stiffness: _surface * _surface,
    damping: 2 * _surface,
  );
  static const double _surface = 17.32;

  /// The same one for a route that asks for a curve and a time, till what is
  /// left cannot be seen.
  static const Curve surfaceCurve = _SurfaceCurve();
  static const Duration surfaceTime = Duration(milliseconds: 430);

  /// A pinned item of the sidebar, a row or a cover, as it is chosen:
  /// its fill opens a little past its end, and back.
  static const SpringDescription bounce = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 25.3,
  );

  /// The pill of a dock's chosen place on its way to another: its front edge
  /// ahead, the back one after it, and neither past its end. Held, the front
  /// one is with the finger.
  static const SpringDescription dockFront = SpringDescription(
    mass: 1,
    stiffness: 34 * 34,
    damping: 2 * 34,
  );
  static const SpringDescription dockBack = SpringDescription(
    mass: 1,
    stiffness: 19 * 19,
    damping: 2 * 19,
  );
  static const SpringDescription dockFinger = SpringDescription(
    mass: 1,
    stiffness: 90 * 90,
    damping: 2 * 90,
  );

  /// The same pill coming where none was chosen, and going.
  static const SpringDescription dockOpen = SpringDescription(
    mass: 1,
    stiffness: 26 * 26,
    damping: 2 * 26,
  );

  /// The sung line on its way to the middle of the lyrics: slow, for eyes
  /// that are reading, and never past it.
  static const SpringDescription follow = SpringDescription(
    mass: 1,
    stiffness: 100,
    damping: 20,
  );

  static const SpringDescription effects = Springs.expressiveDefaultEffects;
}

class _SurfaceCurve extends Curve {
  const _SurfaceCurve();

  static double _at(double seconds) {
    final t = FlumaelSprings._surface * seconds;
    return 1 - (1 + t) * math.exp(-t);
  }

  static final double _time =
      FlumaelSprings.surfaceTime.inMicroseconds /
      Duration.microsecondsPerSecond;
  static final double _end = _at(_time);

  @override
  double transformInternal(double t) => _at(t * _time) / _end;
}

/// A spring from [from] to [to] that is over once what is left of it cannot
/// be seen. Flutter's own waits for the velocity too, hundreds of
/// milliseconds after the last visible change, and holds every control
/// disabled "while it moves" for as long.
///
/// What is left is [still] of the way: less for a way as long as a window,
/// where the usual part is some pixels.
class ArrivingSpring extends Simulation {
  ArrivingSpring(
    SpringDescription spring, {
    double from = 0,
    this.to = 1,
    double velocity = 0,
    double still = 0.005,
  }) : _spring = SpringSimulation(spring, from, to, velocity),
       _omega = math.sqrt(spring.stiffness / spring.mass),
       _zeta = spring.damping / (2 * math.sqrt(spring.stiffness * spring.mass)),
       _still = math.max((to - from).abs(), 0.05) * still;

  final double to;
  final SpringSimulation _spring;
  final double _omega;
  final double _zeta;
  final double _still;

  @override
  double x(double time) => isDone(time) ? to : _spring.x(time);

  @override
  double dx(double time) => isDone(time) ? 0 : _spring.dx(time);

  /// The farthest it can still go: where it is, and what its speed adds.
  @override
  bool isDone(double time) {
    final off = _spring.x(time) - to;
    final speed = _spring.dx(time);
    final damped = _omega * math.sqrt(math.max(1 - _zeta * _zeta, 0.04));
    final swing = (speed + _zeta * _omega * off) / damped;
    return math.sqrt(off * off + swing * swing) < _still;
  }
}

/// Moves [value] by a spring when it changes and hands each step to
/// [builder]. For one thing on screen, never the rows of a long list.
///
/// Changed again on its way it keeps its speed: a number always, anything else
/// when it goes back to where it came from.
///
/// Its controller is made by the first change. Under reduce motion the new
/// value is there at once. [lerp] must bear a step a little under 0 and over
/// 1, where a spring passes its ends.
class SpringTo<T> extends StatefulWidget {
  final T value;
  final T Function(T a, T b, double t) lerp;
  final SpringDescription spring;
  final Widget Function(BuildContext context, T value, Widget? child) builder;
  final Widget? child;

  const SpringTo({
    super.key,
    required this.value,
    required this.lerp,
    this.spring = FlumaelSprings.fast,
    required this.builder,
    this.child,
  });

  /// For a length, a scale, a share.
  static SpringTo<double> number({
    Key? key,
    required double value,
    SpringDescription spring = FlumaelSprings.fast,
    required Widget Function(BuildContext context, double value, Widget? child)
    builder,
    Widget? child,
  }) => SpringTo<double>(
    key: key,
    value: value,
    lerp: (a, b, t) => a + (b - a) * t,
    spring: spring,
    builder: builder,
    child: child,
  );

  @override
  State<SpringTo<T>> createState() => _SpringToState<T>();
}

class _SpringToState<T> extends State<SpringTo<T>>
    with SingleTickerProviderStateMixin {
  AnimationController? _run;

  /// The two ends of the way: [_run] goes along it, and turns round on it when
  /// the value goes back, so its speed is still the same one.
  late T _from = widget.value;
  late T _to = widget.value;

  bool get _moving => _run?.isAnimating ?? false;

  T get _now => _moving ? widget.lerp(_from, _to, _run!.value) : widget.value;

  @override
  void didUpdateWidget(SpringTo<T> old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    if (FlumaelMotion.reduced(context)) {
      _run?.stop();
      return;
    }
    final run = _run ??= AnimationController.unbounded(vsync: this)
      ..addListener(_step);
    final goal = _moving ? _goalOnTheWay(widget.value) : null;
    if (goal != null) {
      run.animateWith(
        ArrivingSpring(
          widget.spring,
          from: run.value,
          to: goal,
          velocity: run.velocity,
        ),
      );
      return;
    }
    _from = _moving ? widget.lerp(_from, _to, run.value) : old.value;
    _to = widget.value;
    run.animateWith(ArrivingSpring(widget.spring));
  }

  /// Where [value] is on the way being made, or null if it is not on it. A
  /// number always is, also past the ends.
  double? _goalOnTheWay(T value) {
    if (value == _from) return 0;
    if (value == _to) return 1;
    final (from, to) = (_from, _to);
    return value is double && from is double && to is double
        ? (value - from) / (to - from)
        : null;
  }

  void _step() => setState(() {});

  @override
  void dispose() {
    _run?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _now, widget.child);
}
