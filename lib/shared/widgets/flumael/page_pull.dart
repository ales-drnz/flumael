import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/shared/widgets/flumael/flumael_loading.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

/// Asks the page on screen to be read again, as if it had been pulled down: a
/// keyboard has no other way.
abstract final class PageRefresh {
  static final ValueNotifier<int> _asked = ValueNotifier(0);

  static void ask() => _asked.value++;
}

/// Pulls a page down from its top to read it again: the page itself goes down
/// with the finger, and a shape stands in the room it leaves, until
/// [onRefresh] is done.
///
/// [builder] gives its scroll view the physics it is handed: they take the
/// finger's way before the page scrolls by it.
class PagePull extends StatefulWidget {
  final RefreshCallback onRefresh;

  /// What covers the top of the page: the system's clock.
  final double top;

  /// Wraps what stands in the room, in the colour the page starts with, where
  /// it has one of its own.
  final Widget Function(Widget child)? ground;
  final Widget Function(BuildContext context, ScrollPhysics physics) builder;

  const PagePull({
    super.key,
    required this.onRefresh,
    this.top = 0,
    this.ground,
    required this.builder,
  });

  /// The room the page leaves while it is read again, and how far it has to
  /// be pulled for that.
  static const double room = 72;

  @override
  State<PagePull> createState() => _PagePullState();
}

class _PagePullState extends State<PagePull>
    with SingleTickerProviderStateMixin {
  /// The page follows less and less, and never past this.
  static const double _most = 200;
  static const double _follow = 0.8;

  /// How far down the page stands.
  late final AnimationController _down = AnimationController.unbounded(
    vsync: this,
    value: 0,
  )..addStatusListener(_onStatus);
  late final _PullPhysics _physics = _PullPhysics(
    this,
    parent: const AlwaysScrollableScrollPhysics(),
  );

  /// A finger has moved the page, and is still on it.
  bool _held = false;
  bool _reading = false;

  /// Let go now, the page would be read again: felt once as it becomes so.
  bool _armed = false;

  /// The shape turns by itself, until the page is back in its place.
  final ValueNotifier<bool> _turning = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    PageRefresh._asked.addListener(_onAsked);
  }

  /// Every page there is hears of it; the one in sight answers.
  void _onAsked() {
    if (_reading ||
        !TickerMode.valuesOf(context).enabled ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    unawaited(_read());
    _goTo(PagePull.room);
  }

  @override
  void dispose() {
    PageRefresh._asked.removeListener(_onAsked);
    _down.dispose();
    _turning.dispose();
    super.dispose();
  }

  static double _placeOf(double finger) {
    final way = finger * _follow;
    return _most * way / (_most + way);
  }

  static double _fingerAt(double place) =>
      _most * place / (_most - place) / _follow;

  bool get _open => _down.value > 0;

  /// Takes what it wants of a finger's way, down when positive, and answers
  /// what is left for the page to scroll by.
  double _take(double way, {required bool atTop}) {
    if (!atTop || way == 0 || (way < 0 && !_open)) return way;
    _held = true;
    final finger = _fingerAt(math.max(_down.value, 0)) + way;
    final place = _placeOf(math.max(finger, 0));
    // Being read already, there is nothing more to pull for.
    _down.value = _reading ? math.min(place, PagePull.room) : place;
    final armed = !_reading && place >= PagePull.room;
    if (armed && !_armed) unawaited(HapticFeedback.lightImpact());
    _armed = armed;
    return math.min(finger, 0);
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollEndNotification) {
      _release();
    } else if (n is ScrollUpdateNotification &&
        n.dragDetails == null &&
        _open &&
        n.metrics.pixels > n.metrics.minScrollExtent) {
      // Scrolled by a wheel or a key: the room goes with the page's top.
      _held = _armed = false;
      _goTo(0);
    }
    return false;
  }

  void _release() {
    if (!_held) return;
    _held = _armed = false;
    final far = _down.value;
    if (_reading) {
      _goTo(far < PagePull.room / 2 ? 0 : PagePull.room);
    } else if (far >= PagePull.room) {
      unawaited(_read());
      _goTo(PagePull.room);
    } else {
      _goTo(0);
    }
  }

  Future<void> _read() async {
    _reading = true;
    _turning.value = true;
    try {
      await widget.onRefresh();
    } finally {
      _reading = false;
      if (mounted && !_held) _goTo(0);
    }
  }

  void _goTo(double place) {
    if ((_open || place > 0) && !FlumaelMotion.reduced(context)) {
      _down.animateWith(
        ArrivingSpring(
          FlumaelSprings.calm,
          from: _down.value,
          to: place,
          velocity: _down.isAnimating ? _down.velocity : 0,
        ),
      );
      return;
    }
    _down.value = place;
    _settled();
  }

  void _onStatus(AnimationStatus status) {
    if (!status.isAnimating) _settled();
  }

  void _settled() {
    if (!_held && !_open) _turning.value = _reading;
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      AnimatedBuilder(
        animation: _down,
        builder: (context, child) {
          final down = math.max(_down.value, 0.0);
          return ClipRect(
            clipBehavior: down > 0 ? Clip.hardEdge : Clip.none,
            child: Transform.translate(offset: Offset(0, down), child: child),
          );
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: widget.builder(context, _physics),
        ),
      ),
      AnimatedBuilder(
        animation: Listenable.merge([_down, _turning]),
        builder: (context, _) => _down.value <= 0
            ? const SizedBox.shrink()
            : _Room(
                down: _down.value,
                top: widget.top,
                turning: _turning.value,
                ground: widget.ground,
              ),
      ),
    ],
  );
}

/// The room over a page pulled down, with the shape in its middle.
class _Room extends StatelessWidget {
  final double down;
  final double top;
  final bool turning;
  final Widget Function(Widget child)? ground;

  const _Room({
    required this.down,
    required this.top,
    required this.turning,
    required this.ground,
  });

  static const double _size = 48;

  @override
  Widget build(BuildContext context) {
    final share = math.min(down / PagePull.room, 1.0);
    final shape = Center(
      child: ExcludeSemantics(
        excluding: !turning,
        child: Opacity(
          opacity: share,
          child: Transform.scale(
            scale: 0.4 + 0.6 * share,
            child: FlumaelLoading(value: turning ? null : share),
          ),
        ),
      ),
    );
    return IgnorePointer(
      child: Stack(
        children: [
          if (ground case final ground?)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              // A little over the page's own, or a thin line shows between them.
              height: down + 1,
              child: ground(
                Builder(
                  builder: (context) =>
                      ColoredBox(color: FlumaelTokens.of(context).ground),
                ),
              ),
            ),
          Positioned(
            top: top + (down - _size) / 2,
            left: 0,
            right: 0,
            height: _size,
            child: ground?.call(shape) ?? shape,
          ),
        ],
      ),
    );
  }
}

/// The physics of a page that can be pulled: a finger at its top moves the
/// page before it scrolls it, on every platform alike.
class _PullPhysics extends ScrollPhysics {
  final _PagePullState pull;

  const _PullPhysics(this.pull, {super.parent});

  @override
  _PullPhysics applyTo(ScrollPhysics? ancestor) =>
      _PullPhysics(pull, parent: buildParent(ancestor));

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    final left = pull._take(
      offset,
      atTop: position.pixels <= position.minScrollExtent,
    );
    return left == 0 ? 0 : super.applyPhysicsToUserOffset(position, left);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    // The page goes back by itself: a bounce of its own would be a second.
    if (pull._open && position.pixels == position.minScrollExtent) return null;
    return super.createBallisticSimulation(position, velocity);
  }
}
