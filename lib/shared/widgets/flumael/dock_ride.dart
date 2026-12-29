import 'dart:math' as math;

import 'package:flumael/shared/widgets/flumael/touch_room.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Where a place of a dock starts, along it, and how long it is.
typedef DockRoom = ({double start, double width});

/// Where the places of a dock are with [chosen] among them, the pill on it
/// [open] so far, from nothing to its whole length.
typedef DockLayout = List<DockRoom> Function(int? chosen, double open);

/// The pill of a dock's chosen place on its way: it slides from one place to
/// another, its front edge ahead of the back one, so it is longer while it
/// goes and has its own length again as it arrives. It never passes its end.
///
/// Its edges are told in places and not in pixels: one ride serves docks of any
/// size, and more than one of them at once, as the bars of a phone's pages are.
class DockRide extends ChangeNotifier {
  DockRide({required TickerProvider vsync, int? selected})
    : _selected = selected,
      _first = _Spring(selected?.toDouble() ?? 0),
      _last = _Spring(selected?.toDouble() ?? 0),
      _open = _Spring(selected == null ? 0 : 1) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  final _Spring _first;
  final _Spring _last;
  final _Spring _open;
  final _Spring _turn = _Spring(1);
  double _now = 0;

  /// It is about to go to another place: where the places are not as wide as
  /// each other (`DockLines`), its sides turn from where they are now.
  VoidCallback? onTurn;

  int? _selected;

  /// Where the finger holds it, and where it was let go: that place is the
  /// chosen one as soon as the app says so.
  double? _finger;
  int? _dropped;

  /// Under reduce motion it goes nowhere: it fades on [_left] and comes on
  /// the chosen place.
  int? _left;
  double? _fadeSince;

  /// When it was let go: how long it waits there to be chosen.
  double _droppedAt = 0;
  static const double _patience = 0.5;

  int? get selected => _selected;
  bool get moving => _ticker.isActive;

  /// How far the change of colour of reduce motion is.
  double get _fade => switch (_fadeSince) {
    null => 1,
    final since =>
      ((_now - since) /
              (FlumaelMotion.micro.inMicroseconds /
                  Duration.microsecondsPerSecond))
          .clamp(0.0, 1.0),
  };

  /// The place its middle is over, and between which two.
  double get _middle => (_first.at(_now) + _last.at(_now)) / 2;

  /// Where it is, in places: its two ends and how far it is open, how far its
  /// sides have turned to those of [goal], and what fades under reduce motion.
  ({
    double first,
    double last,
    double open,
    double turned,
    double goal,
    int? left,
    double fade,
  })
  get now => (
    first: _first.at(_now),
    last: _last.at(_now),
    open: _open.at(_now).clamp(0.0, 1.0),
    turned: _turn.at(_now).clamp(0.0, 1.0),
    goal: _finger ?? _dropped?.toDouble() ?? _first._to,
    left: _left,
    fade: _fade,
  );

  /// It is on [place] at once, or nowhere.
  void put(int? place) {
    _selected = place;
    if (place != null) _jump(place.toDouble());
    _open.jump(place == null ? 0 : 1);
  }

  /// Places came or went, and [to] is the number each has now: it stays where
  /// it is, or on its way.
  void renumber(double Function(double place) to) {
    int? of(int? place) => place == null ? null : to(place.toDouble()).round();
    _selected = of(_selected);
    _dropped = of(_dropped);
    _left = of(_left);
    if (_finger case final finger?) _finger = to(finger);
    for (final edge in [_first, _last]) {
      edge.renumber(to, _now);
    }
  }

  void _turnTo({required bool still}) {
    if (onTurn == null) return;
    onTurn!();
    _turn.jump(still ? 1 : 0);
    if (!still) _turn.go(1, FlumaelSprings.dockFront, _now);
  }

  /// Takes it to [place], or away where none is chosen; [still] under reduce
  /// motion.
  void choose(int? place, {bool still = false}) {
    if (place == _selected) return;
    final before = _selected;
    _selected = place;
    _finger = null;
    final dropped = _dropped;
    _dropped = null;
    // It is there, or on its way there, already.
    if (place != null && dropped == place) return;
    if (still) {
      if (place != null) _jump(place.toDouble());
      _turn.jump(1);
      _open.jump(place == null ? 0 : 1);
      _run();
      _left = before;
      _fadeSince = _now;
      return;
    }
    if (place == null) {
      _open.go(0, FlumaelSprings.dockOpen, _now);
    } else {
      if (_open.at(_now) < 0.05) {
        _jump(place.toDouble());
        _turn.jump(1);
      } else {
        _turnTo(still: false);
        _send(place.toDouble());
      }
      _open.go(1, FlumaelSprings.dockOpen, _now);
    }
    _run();
  }

  /// A finger has taken it, and moves it to [place]; it catches up with it.
  void hold(double place, {bool still = false}) {
    final before = _finger;
    if (before == null) _turnTo(still: still);
    _finger = place;
    if (still) {
      _jump(place);
    } else if (before != place) {
      _send(
        place,
        front: FlumaelSprings.dockFinger,
        back: FlumaelSprings.dockFront,
      );
    }
    _run();
  }

  /// Let go: it goes to [place], and stays there if that is chosen meanwhile.
  void drop(int place, {bool still = false}) {
    _turnTo(still: still);
    _finger = null;
    _dropped = place == _selected ? null : place;
    still ? _jump(place.toDouble()) : _send(place.toDouble());
    _run();
    _droppedAt = _now;
  }

  /// Let go faster than this, in pixels a second, it is thrown.
  static const double _throw = 600;

  /// Where it goes let go at [held], one of [count] places: thrown, on to the
  /// next one, else to the nearest.
  static int landing(double held, double speed, int count) =>
      (held + (speed.abs() < _throw ? 0 : speed.sign * 0.45)).round().clamp(
        0,
        count - 1,
      );

  /// The dock it was held in is gone.
  void letGo() {
    if (!_gone && _finger != null) drop(_selected ?? 0);
  }

  bool _gone = false;

  void _jump(double place) {
    _first.jump(place);
    _last.jump(place);
  }

  void _send(
    double place, {
    SpringDescription front = FlumaelSprings.dockFront,
    SpringDescription back = FlumaelSprings.dockBack,
  }) {
    final ahead = place >= _middle;
    _first.go(place, ahead ? back : front, _now);
    _last.go(place, ahead ? front : back, _now);
  }

  void _run() {
    if (_ticker.isActive) return;
    // A ticker counts from its start, and so do the springs.
    for (final s in [_first, _last, _open, _turn]) {
      s.restart(_now);
    }
    _now = 0;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    _now = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    if (_fade == 1) {
      _left = null;
      _fadeSince = null;
    }
    if (_dropped != null && _now - _droppedAt > _patience) {
      // Nobody chose it: back to where one is.
      _dropped = null;
      if (_selected case final place?) {
        _turnTo(still: false);
        _send(place.toDouble());
      }
    }
    final arrived =
        _finger == null &&
        _dropped == null &&
        _fadeSince == null &&
        _first.arrived(_now) &&
        _last.arrived(_now) &&
        _open.arrived(_now) &&
        _turn.arrived(_now);
    if (arrived) _ticker.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    _ticker.dispose();
    super.dispose();
  }

  /// Where everything is now, in a dock laid out by [laid]: the places it goes
  /// over make room for it, and the others do not move.
  DockFrame _frame(DockLayout laid) {
    final open = _open.at(_now).clamp(0.0, 1.0);
    final count = laid(null, 0).length;
    final most = math.max(0, count - 1);
    double mix(double a, double b, double t) => a + (b - a) * t;
    (int, int, double) between(double place) {
      final at = place.clamp(0.0, most.toDouble());
      final k = at.floor();
      return (k, math.min(most, k + 1), at - k);
    }

    if (count == 0) return const DockFrame._([], 0, 0, 0, 0, 1, null, null);
    final (a, b, t) = between(_middle);
    final from = laid(a, open);
    final to = a == b ? from : laid(b, open);
    double edge(double place, {required bool end}) {
      final (a, b, t) = between(place);
      double of(int k) {
        final room = laid(k, open)[k];
        return end ? room.start + room.width : room.start;
      }

      return a == b ? of(a) : mix(of(a), of(b), t);
    }

    final start = edge(_first.at(_now), end: false);
    final end = edge(_last.at(_now), end: true);
    // As it comes and goes it is smaller too.
    final size = 0.55 + 0.45 * open;
    final half = (end - start) / 2 * size;
    final middle = (start + end) / 2;
    return DockFrame._(
      [
        for (var i = 0; i < count; i++)
          (
            start: mix(from[i].start, to[i].start, t),
            width: mix(from[i].width, to[i].width, t),
          ),
      ],
      open,
      middle - half,
      half * 2,
      size,
      (open * 1.6).clamp(0.0, 1.0),
      _left,
      _fade == 1 ? null : _fade,
    );
  }
}

/// A dock at one moment.
@immutable
class DockFrame {
  /// Where each place is.
  final List<DockRoom> places;

  /// How far the pill is open: nothing where no place is chosen.
  final double open;

  /// The pill, along the dock, and what it is of its thickness.
  final double start;
  final double length;
  final double size;
  final double alpha;

  /// The place it fades from under reduce motion, and how far it has.
  final int? left;
  final double? fade;

  const DockFrame._(
    this.places,
    this.open,
    this.start,
    this.length,
    this.size,
    this.alpha,
    this.left,
    this.fade,
  );
}

/// One edge of the pill, or how far it is open.
class _Spring {
  _Spring(this._to);

  double _to;
  Simulation? _run;
  SpringDescription _spring = FlumaelSprings.dockFront;
  double _since = 0;

  double at(double now) => _run?.x(now - _since) ?? _to;

  bool arrived(double now) => _run?.isDone(now - _since) ?? true;

  void jump(double to) {
    _to = to;
    _run = null;
  }

  void go(double to, SpringDescription spring, double now) {
    final from = at(now);
    final velocity = _run?.dx(now - _since) ?? 0;
    _to = to;
    _since = now;
    _spring = spring;
    _run = ArrivingSpring(
      spring,
      from: from,
      to: to,
      velocity: velocity,
      still: 0.002,
    );
  }

  /// The same way, told in other places.
  void renumber(double Function(double place) to, double now) {
    if (_run == null || arrived(now)) return jump(to(_to));
    // Among places that are now one it stands still.
    const near = 0.01;
    final was = at(now);
    final slope = (to(was + near) - to(was - near)) / (2 * near);
    final velocity = _run!.dx(now - _since) * slope;
    final from = to(was);
    _to = to(_to);
    _since = now;
    _run = ArrivingSpring(
      _spring,
      from: from,
      to: _to,
      velocity: velocity,
      still: 0.002,
    );
  }

  /// [now] is about to be zero again.
  void restart(double now) => _since -= now;
}

/// The places of a dock and the pill that slides under them. The pill can be
/// taken with a finger or the mouse and let go on another place, which is then
/// [onDrag]'s to open; pressing a place does the same.
class DockTrack extends StatefulWidget {
  final Axis axis;

  /// Which place is chosen; null where none is. Not read with a [ride] of the
  /// caller's.
  final int? selected;

  /// The caller's own ride, for docks that show the same pill.
  final DockRide? ride;
  final DockLayout laid;

  /// How thick the pill is, in the middle of a dock [across] wide.
  final double thickness;
  final double across;
  final Color color;

  /// Null where the pill is not to be taken.
  final ValueChanged<int>? onDrag;
  final Widget Function(BuildContext context, DockTrackState track) builder;

  const DockTrack({
    super.key,
    this.axis = Axis.horizontal,
    this.selected,
    this.ride,
    required this.laid,
    required this.thickness,
    required this.across,
    required this.color,
    this.onDrag,
    required this.builder,
  });

  @override
  State<DockTrack> createState() => DockTrackState();
}

class DockTrackState extends State<DockTrack>
    with SingleTickerProviderStateMixin {
  DockRide? _own;
  DockRide get _ride =>
      widget.ride ??
      (_own ??= DockRide(vsync: this, selected: widget.selected));

  /// Where it all is, as last built.
  late DockFrame frame;

  bool get _still => FlumaelMotion.reduced(context);
  bool get _upright => widget.axis == Axis.vertical;

  @override
  void didUpdateWidget(DockTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ride == null) _ride.choose(widget.selected, still: _still);
    if (widget.onDrag == null && _drag != null) _cancel();
  }

  @override
  void dispose() {
    // Its bar goes while it holds a pill that others show too.
    if ((_drag, widget.ride) case (_?, final ride?)) {
      // The others cannot build while the tree is being put away.
      WidgetsBinding.instance.addPostFrameCallback((_) => ride.letGo());
    }
    _own?.dispose();
    super.dispose();
  }

  // ── Dragging ──────────────────────────────────────────────────────────

  /// Where the finger is, in places, and the place it would let it go on.
  double? _drag;
  int _over = 0;

  /// From a place's middle to the next one's, with the pill open on it.
  double get _step {
    final last = widget.laid(null, 0).length - 1;
    double middle(int k) {
      final room = widget.laid(k, 1)[k];
      return room.start + room.width / 2;
    }

    return last < 1 ? double.infinity : (middle(last) - middle(0)) / last;
  }

  bool get _mirrored =>
      !_upright && Directionality.of(context) == TextDirection.rtl;

  /// Along the dock, from its start.
  double _along(Offset at) {
    if (_upright) return at.dy;
    final width = (context.findRenderObject()! as RenderBox).size.width;
    return _mirrored ? width - at.dx : at.dx;
  }

  bool _takes(Offset at) {
    if (widget.onDrag == null || _ride.selected == null || frame.open < 1) {
      return false;
    }
    final along = _along(at);
    return along >= frame.start && along <= frame.start + frame.length;
  }

  void _take(DragStartDetails _) {
    final place = _ride.selected;
    if (place == null) return;
    _over = place;
    setState(() => _drag = place.toDouble());
    _ride.hold(_drag!, still: _still);
  }

  void _move(DragUpdateDetails d) {
    final from = _drag;
    if (from == null) return;
    final by = d.primaryDelta! * (_mirrored ? -1 : 1) / _step;
    // Counted where the finger is, also past the ends.
    final to = _drag = from + by;
    final held = to.clamp(0.0, frame.places.length - 1.0);
    _ride.hold(held, still: _still);
    final over = held.round();
    if (over == _over) return;
    _over = over;
    if (over != _ride.selected) HapticFeedback.lightImpact();
  }

  void _end(DragEndDetails d) {
    final from = _drag;
    if (from == null) return;
    final held = from.clamp(0.0, frame.places.length - 1.0);
    final speed = (d.primaryVelocity ?? 0) * (_mirrored ? -1 : 1);
    final to = DockRide.landing(held, speed, frame.places.length);
    final chosen = _ride.selected;
    _letGo(to);
    setState(() {});
    if (to != chosen) widget.onDrag?.call(to);
  }

  void _cancel() {
    if (_drag == null) return;
    _letGo(_ride.selected ?? 0);
    if (mounted) setState(() {});
  }

  void _letGo(int place) {
    _drag = null;
    _ride.drop(place, still: _still);
  }

  // ── Drawing ───────────────────────────────────────────────────────────

  /// The pill, or what it leaves and comes to under reduce motion. [by] draws
  /// it in to [toStart] and [toLength] and lets it go.
  List<Widget> pill({double by = 0, double toStart = 0, double toLength = 0}) {
    if (frame.places.isEmpty) return const [];
    double to(double from, double end) => from + (end - from) * by;
    final gone = (1 - by * 2.5).clamp(0.0, 1.0);
    final fade = frame.fade;
    return [
      if (frame.left case final left? when left < frame.places.length)
        _fill(
          frame.places[left].start,
          frame.places[left].width,
          math.min(widget.thickness, frame.places[left].width),
          (1 - (fade ?? 1)) * gone,
        ),
      if (frame.open > 0.01)
        _fill(
          to(frame.start, toStart),
          to(frame.length, toLength),
          widget.thickness * frame.size,
          frame.alpha * (fade ?? 1) * gone,
        ),
    ];
  }

  int? get _chosen => _ride.selected;

  Widget _fill(double start, double length, double thick, double alpha) => at(
    start,
    length,
    thick,
    IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: widget.color.withValues(alpha: widget.color.a * alpha),
          borderRadius: BorderRadius.circular(math.min(length, thick) / 2),
        ),
      ),
    ),
  );

  /// [child] along the dock, in its middle.
  Widget at(
    double start,
    double length,
    double thick,
    Widget child, {
    Key? key,
  }) => _upright
      ? Positioned(
          key: key,
          top: start,
          height: length,
          left: (widget.across - thick) / 2,
          width: thick,
          child: child,
        )
      : PositionedDirectional(
          key: key,
          start: start,
          width: length,
          top: (widget.across - thick) / 2,
          height: thick,
          child: child,
        );

  /// The place [i], in the room it has now. While the dock draws in [by] so
  /// far the chosen one goes to [toStart] and [toLength]. What it holds goes
  /// [reach] from its middle, a glyph's unless it has words too.
  Widget place(
    int i,
    Widget child, {
    Key? key,
    double by = 0,
    double toStart = 0,
    double toLength = 0,
    double reach = DockCover._reach,
  }) {
    final room = frame.places[i];
    final start = room.start + (toStart - room.start) * by;
    final length = room.width + (toLength - room.width) * by;
    return at(
      key: key,
      start,
      length,
      math.min(widget.thickness, length),
      _felt(i, by, DockCover._(cover: _coverOf(i, by, reach), child: child)),
    );
  }

  /// The place [i] is felt as far as the next one, and to the dock's edge:
  /// what is between two of them is of the nearer.
  Widget _felt(int i, double by, Widget child) {
    final places = frame.places;
    final next = i == 0 ? 1 : i;
    final between = by > 0 || places.length < 2
        ? 0.0
        : (places[next].start - places[next - 1].start - places[next - 1].width)
              .clamp(0.0, double.infinity);
    final edge = (widget.across - widget.thickness) / 2;
    final along = between / 2;
    return TouchRoom(
      above: _upright ? along : edge,
      under: _upright ? along : edge,
      beside: _upright ? edge : along,
      child: child,
    );
  }

  /// What of the place [i] the pill is under.
  RRect? _coverOf(int i, double by, double reach) {
    if (by > 0) return by < 0.2 && i == _chosen ? DockCover._whole : null;
    final fade = frame.fade;
    if (fade != null) {
      return i == (fade < 0.5 ? frame.left : _chosen) ? DockCover._whole : null;
    }
    if (frame.alpha < 0.5) return null;
    final room = frame.places[i];
    final middle = room.start + room.width / 2;
    final (from, to) = (
      frame.start - middle,
      frame.start + frame.length - middle,
    );
    if (to <= -reach || from >= reach) return null;
    if (from <= -reach && to >= reach) return DockCover._whole;
    final half = widget.thickness * frame.size / 2;
    final (a, b) = _mirrored ? (-to, -from) : (from, to);
    return RRect.fromRectAndRadius(
      _upright
          ? Rect.fromLTRB(-half, a, half, b)
          : Rect.fromLTRB(a, -half, b, half),
      Radius.circular(half),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      // Told before the drag, for which it would be a finger that lets go.
      onPointerCancel: (_) => _cancel(),
      child: RawGestureDetector(
        excludeFromSemantics: true,
        gestures: {
          if (_upright)
            DockUprightDrag:
                GestureRecognizerFactoryWithHandlers<DockUprightDrag>(
                  () => DockUprightDrag(_takes),
                  _handle,
                )
          else
            _LyingDrag: GestureRecognizerFactoryWithHandlers<_LyingDrag>(
              () => _LyingDrag(_takes),
              _handle,
            ),
        },
        child: ListenableBuilder(
          listenable: _ride,
          builder: (context, _) {
            frame = _ride._frame(widget.laid);
            return widget.builder(context, this);
          },
        ),
      ),
    );
  }

  void _handle(DragGestureRecognizer drag) => drag
    ..dragStartBehavior = DragStartBehavior.down
    ..onStart = _take
    ..onUpdate = _move
    ..onEnd = _end
    ..onCancel = _cancel;
}

/// Not the trackpad: two fingers on it scroll what is under them.
const Set<PointerDeviceKind> _takers = {
  PointerDeviceKind.touch,
  PointerDeviceKind.mouse,
  PointerDeviceKind.stylus,
  PointerDeviceKind.invertedStylus,
  PointerDeviceKind.unknown,
};

/// A drag that starts on the pill: anywhere else it is whose is under it, such
/// as the list's that the dock is in.
class _LyingDrag extends HorizontalDragGestureRecognizer {
  final bool Function(Offset at) takes;

  _LyingDrag(this.takes) : super(supportedDevices: _takers);

  @override
  bool isPointerAllowed(PointerEvent event) =>
      takes(event.localPosition) && super.isPointerAllowed(event);
}

/// The same up and down, for `DockLines` too.
class DockUprightDrag extends VerticalDragGestureRecognizer {
  final bool Function(Offset at) takes;

  DockUprightDrag(this.takes) : super(supportedDevices: _takers);

  @override
  bool isPointerAllowed(PointerEvent event) =>
      takes(event.localPosition) && super.isPointerAllowed(event);
}

/// How much of what a place holds the pill is under.
enum DockUnder { none, part, whole }

/// Tells what a place holds how much of it the pill is under.
class DockCover extends InheritedWidget {
  final DockUnder under;

  /// What of it the pill is over, or all the rest, where it is a part.
  final CustomClipper<Path> Function({required bool inside})? clip;

  /// The pill, in a dock that is laid out at every step of it.
  final RRect? _cover;

  const DockCover({
    super.key,
    required this.under,
    this.clip,
    required super.child,
  }) : _cover = null;

  DockCover._({required RRect? cover, required super.child})
    : _cover = cover,
      under = cover == null
          ? DockUnder.none
          : identical(cover, _whole)
          ? DockUnder.whole
          : DockUnder.part,
      clip = cover == null
          ? null
          : (({required bool inside}) => _CoverClip(cover, inside: inside));

  static final RRect _whole = RRect.fromLTRBR(
    -_reach,
    -_reach,
    _reach,
    _reach,
    Radius.zero,
  );

  /// How far from its middle a glyph goes, with the mark at its corner.
  static const double _reach = 20;

  /// Whether what is at [context] is on a dock with a pill, and has no fill of
  /// its own.
  static bool inside(BuildContext context) =>
      context.getInheritedWidgetOfExactType<DockCover>() != null;

  /// How much of the place at [context] the pill is under.
  static DockUnder underOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DockCover>()!.under;

  @override
  bool updateShouldNotify(DockCover old) =>
      old.under != under || old._cover != _cover;
}

/// What a place holds in two inks: [on] where the pill is under it, [off] where
/// not. Drawn twice only while the edge of the pill is over it.
class DockGlyph extends StatelessWidget {
  final Color on;
  final Color off;

  /// It has its words too, and is as large as the place; else it stands in the
  /// middle.
  final bool words;
  final Widget Function(Color ink) glyph;

  const DockGlyph({
    super.key,
    required this.on,
    required this.off,
    this.words = false,
    required this.glyph,
  });

  @override
  Widget build(BuildContext context) {
    final cover = context.dependOnInheritedWidgetOfExactType<DockCover>()!;
    final parted = cover.under == DockUnder.part;
    Widget drawn(Color ink) => words ? glyph(ink) : Center(child: glyph(ink));
    return Stack(
      fit: words ? StackFit.passthrough : StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        ClipPath(
          clipBehavior: parted ? Clip.antiAlias : Clip.none,
          clipper: parted ? cover.clip!(inside: false) : null,
          child: drawn(cover.under == DockUnder.whole ? on : off),
        ),
        if (parted)
          Positioned.fill(
            // The same once more: said already.
            child: ExcludeSemantics(
              child: ClipPath(
                clipper: cover.clip!(inside: true),
                child: drawn(on),
              ),
            ),
          ),
      ],
    );
  }
}

class _CoverClip extends CustomClipper<Path> {
  final RRect cover;
  final bool inside;

  const _CoverClip(this.cover, {required this.inside});

  @override
  Path getClip(Size size) =>
      dockCut(cover.shift(size.center(Offset.zero)), size, inside: inside);

  @override
  bool shouldReclip(_CoverClip old) =>
      old.cover != cover || old.inside != inside;
}

/// What of a place as large as [size] the [pill] is over, or all the rest.
Path dockCut(RRect pill, Size size, {required bool inside}) {
  final path = Path()..addRRect(pill);
  if (inside) return path;
  return path
    ..fillType = PathFillType.evenOdd
    ..addRect((Offset.zero & size).inflate(DockCover._reach * 10));
}
