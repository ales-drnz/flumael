import 'package:flumael/shared/widgets/flumael/dock_ride.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A dock whose places have their names, one under the other (`DockLine`): the
/// sidebar's sections. The pill is every dock's (`DockRide`), but the lines are
/// laid out by [child], each as high and as far in as it is, and some come and
/// go with the part of it that folds.
///
/// The pill is drawn where the lines are: a step of it paints, and builds only
/// the line whose ink changes. In a part that is folding a line is no lower
/// than the edge that cuts it, so the pill comes out with it and goes back in.
class DockLines extends StatefulWidget {
  /// Every line there can be, from the first; those not in [child] are passed
  /// over.
  final List<Object> order;

  /// The chosen one; null where none is.
  final Object? selected;

  /// The pill was let go on another line: what pressing that does.
  final ValueChanged<Object> onDrag;
  final Color color;
  final Widget child;

  const DockLines({
    super.key,
    required this.order,
    required this.selected,
    required this.onDrag,
    required this.color,
    required this.child,
  });

  @override
  State<DockLines> createState() => DockLinesState();
}

/// Where a line is, and where the pill on it is.
typedef _Seat = ({Rect line, Rect pill});

class DockLinesState extends State<DockLines>
    with SingleTickerProviderStateMixin {
  late final DockRide _ride = DockRide(vsync: this)
    ..onTurn = () => _from = _last;

  final _lines = <Object, _DockLineState>{};

  /// The lines there are, as last laid out, and where. Read again only after a
  /// layout.
  List<Object>? _ids;
  List<_Seat>? _seats;

  /// The pill as last drawn, and as it was when it was sent elsewhere: its
  /// sides turn from there.
  Rect _last = Rect.zero;
  Rect _from = Rect.zero;

  final _area = GlobalKey();
  RenderBox? get _box => _area.currentContext?.findRenderObject() as RenderBox?;

  bool _still = false;

  @override
  void initState() {
    super.initState();
    _ride.addListener(_look);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = FlumaelMotion.reduced(context);
  }

  @override
  void dispose() {
    _ride.dispose();
    super.dispose();
  }

  // ── Where the lines are ───────────────────────────────────────────────

  /// The lines are laid out, and those that came or went are known.
  void _laid() {
    _seats = null;
    final before = _ids;
    final ids = _ids = [
      for (final id in widget.order)
        if (_lines.containsKey(id)) id,
    ];
    int? at(Object? id) => switch (ids.indexOf(id ?? ids)) {
      -1 => null,
      final i => i,
    };
    if (before == null) {
      _ride.put(at(widget.selected));
    } else {
      if (!listEquals(before, ids)) {
        // One that went is the line before it that stayed.
        double now(int k) {
          for (var i = k.clamp(0, before.length - 1); i >= 0; i--) {
            if (at(before[i]) case final i?) return i.toDouble();
          }
          return 0;
        }

        _ride.renumber((place) {
          final k = place.floor();
          final from = now(k);
          return from + (now(k + 1) - from) * (place - k);
        });
      }
      _ride.choose(at(widget.selected), still: _still);
    }
    // What a line holds is built, which cannot be done now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _look();
    });
  }

  List<_Seat> get _places =>
      _seats ??= [for (final id in _ids!) _seat(_lines[id]!)];

  _Seat _seat(_DockLineState line) {
    final area = _box!;
    RenderObject node = line.context.findRenderObject()!;
    var rect = Offset.zero & (node as RenderBox).size;
    var pill = rect;
    while (node != area) {
      final parent = node.parent!;
      if (parent.describeApproximatePaintClip(node) case final cut?
          when pill.bottom > cut.bottom) {
        pill = pill.translate(0, cut.bottom - pill.bottom);
      }
      final way = Matrix4.identity();
      parent.applyPaintTransform(node, way);
      rect = MatrixUtils.transformRect(way, rect);
      pill = MatrixUtils.transformRect(way, pill);
      node = parent;
    }
    return (line: rect, pill: pill);
  }

  /// Between two lines, the pill of [place].
  Rect _at(double place) {
    final seats = _places;
    final at = place.clamp(0.0, seats.length - 1.0);
    final k = at.floor();
    if (at == k) return seats[k].pill;
    return Rect.lerp(seats[k].pill, seats[k + 1].pill, at - k)!;
  }

  // ── The pill ──────────────────────────────────────────────────────────

  /// Where it is, at its whole size; null where there is none.
  Rect? get _pill {
    if (_ids?.isEmpty ?? true) return null;
    final now = _ride.now;
    if (now.open < 0.01) return null;
    final to = _at(now.goal);
    return Rect.fromLTRB(
      _from.left + (to.left - _from.left) * now.turned,
      _at(now.first).top,
      _from.right + (to.right - _from.right) * now.turned,
      _at(now.last).bottom,
    );
  }

  /// As it is drawn: it comes and goes on its line, smaller and paler.
  ({RRect shape, double alpha})? get _drawn {
    final pill = _pill;
    if (pill == null) return null;
    final open = _ride.now.open;
    final size = 0.55 + 0.45 * open;
    return (
      shape: _round(
        Rect.fromCenter(
          center: pill.center,
          width: pill.width * size,
          height: pill.height * size,
        ),
      ),
      alpha: (open * 1.6).clamp(0.0, 1.0),
    );
  }

  static RRect _round(Rect rect) =>
      RRect.fromRectAndRadius(rect, Radius.circular(rect.shortestSide / 2));

  /// The pill, for the tests.
  @visibleForTesting
  Rect? get pill => _drawn?.shape.outerRect;

  void _paint(Canvas canvas, Offset offset) {
    void fill(RRect shape, double alpha) => canvas.drawRRect(
      shape.shift(offset),
      Paint()..color = widget.color.withValues(alpha: widget.color.a * alpha),
    );
    _last = _pill ?? _last;
    final now = _ride.now;
    if (now.left case final left? when left < _places.length) {
      fill(_round(_places[left].pill), 1 - now.fade);
    }
    if (_drawn case final drawn?) fill(drawn.shape, drawn.alpha * now.fade);
  }

  /// Tells each line how much of it the pill is under.
  void _look() {
    if (_ids == null || _box == null) return;
    final now = _ride.now;
    final drawn = _drawn;
    final chosen = _ride.selected;
    for (final (i, id) in _ids!.indexed) {
      _lines[id]?._be(
        now.fade < 1
            ? i == (now.fade < 0.5 ? now.left : chosen)
                  ? DockUnder.whole
                  : DockUnder.none
            : drawn == null || drawn.alpha < 0.5
            ? DockUnder.none
            : _under(drawn.shape.outerRect, _places[i].line),
      );
    }
  }

  /// How near the edges of a line what it holds comes.
  static const double _clear = 9;

  static DockUnder _under(Rect pill, Rect line) {
    final held = line.deflate(_clear);
    if (!pill.overlaps(held)) return DockUnder.none;
    return pill.left <= held.left &&
            pill.right >= held.right &&
            pill.top <= held.top &&
            pill.bottom >= held.bottom
        ? DockUnder.whole
        : DockUnder.part;
  }

  // ── Dragging ──────────────────────────────────────────────────────────

  /// Where the finger holds the pill's middle, down the dock.
  double? _drag;
  int _over = 0;

  bool _takes(Offset at) =>
      _ride.selected != null &&
      _ride.now.open == 1 &&
      (_pill?.contains(at) ?? false);

  void _take(DragStartDetails _) {
    final place = _ride.selected;
    if (place == null) return;
    _over = place;
    _drag = _places[place].pill.center.dy;
    _ride.hold(place.toDouble(), still: _still);
  }

  /// The place the finger is on, or between which two.
  double get _held {
    final y = _drag!;
    final middles = [for (final seat in _places) seat.pill.center.dy];
    if (y <= middles.first) return 0;
    for (var k = 1; k < middles.length; k++) {
      final (from, to) = (middles[k - 1], middles[k]);
      if (y < to) return k - 1 + (y - from) / (to - from);
    }
    return middles.length - 1.0;
  }

  void _move(DragUpdateDetails d) {
    if (_drag == null) return;
    // Counted where the finger is, also past the ends.
    _drag = _drag! + d.primaryDelta!;
    final held = _held;
    _ride.hold(held, still: _still);
    final over = held.round();
    if (over == _over) return;
    _over = over;
    if (over != _ride.selected) HapticFeedback.lightImpact();
  }

  void _end(DragEndDetails d) {
    if (_drag == null) return;
    final to = DockRide.landing(_held, d.primaryVelocity ?? 0, _places.length);
    final chosen = _ride.selected;
    _drag = null;
    _ride.drop(to, still: _still);
    if (to != chosen) widget.onDrag(_ids![to]);
  }

  void _cancel() {
    if (_drag == null) return;
    _drag = null;
    _ride.drop(_ride.selected ?? 0, still: _still);
  }

  @override
  Widget build(BuildContext context) => Listener(
    // Told before the drag, for which it would be a finger that lets go.
    onPointerCancel: (_) => _cancel(),
    child: RawGestureDetector(
      excludeFromSemantics: true,
      gestures: {
        DockUprightDrag: GestureRecognizerFactoryWithHandlers<DockUprightDrag>(
          () => DockUprightDrag(_takes),
          (drag) => drag
            ..dragStartBehavior = DragStartBehavior.down
            ..onStart = _take
            ..onUpdate = _move
            ..onEnd = _end
            ..onCancel = _cancel,
        ),
      },
      child: RepaintBoundary(
        child: _Area(
          key: _area,
          lines: this,
          selected: widget.selected,
          color: widget.color,
          child: _LinesScope(lines: this, child: widget.child),
        ),
      ),
    ),
  );
}

/// What the lines stand on: it draws the pill under them.
class _Area extends SingleChildRenderObjectWidget {
  final DockLinesState lines;
  final Object? selected;
  final Color color;

  const _Area({
    super.key,
    required this.lines,
    required this.selected,
    required this.color,
    super.child,
  });

  @override
  _RenderArea createRenderObject(BuildContext context) =>
      _RenderArea(lines, selected, color);

  @override
  void updateRenderObject(BuildContext context, _RenderArea renderObject) =>
      renderObject.follow(selected, color);
}

class _RenderArea extends RenderProxyBox {
  _RenderArea(this._lines, this._selected, this._color);

  final DockLinesState _lines;
  Object? _selected;
  Color _color;

  void follow(Object? selected, Color color) {
    if (selected != _selected) {
      _selected = selected;
      // A line may come with the choice of it: it is known once laid out.
      markNeedsLayout();
    }
    if (color != _color) {
      _color = color;
      markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _lines._ride.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _lines._ride.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    _lines._laid();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _lines._paint(context.canvas, offset);
    super.paint(context, offset);
  }
}

class _LinesScope extends InheritedWidget {
  final DockLinesState lines;

  const _LinesScope({required this.lines, required super.child});

  @override
  bool updateShouldNotify(_LinesScope old) => old.lines != lines;
}

/// One line of a `DockLines`, as large as its pill: round a `DockPlace`.
class DockLine extends StatefulWidget {
  final Object id;
  final Widget child;

  const DockLine({super.key, required this.id, required this.child});

  @override
  State<DockLine> createState() => _DockLineState();
}

class _DockLineState extends State<DockLine> {
  late DockLinesState _dock;
  DockUnder _under = DockUnder.none;

  void _be(DockUnder under) {
    if (under != _under) setState(() => _under = under);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dock = context.dependOnInheritedWidgetOfExactType<_LinesScope>()!.lines;
    _dock._lines[widget.id] = this;
  }

  // While what folds is still being put away the dock is laid out without it.
  @override
  void deactivate() {
    if (_dock._lines[widget.id] == this) _dock._lines.remove(widget.id);
    super.deactivate();
  }

  @override
  void didUpdateWidget(DockLine old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id) return;
    if (_dock._lines[old.id] == this) _dock._lines.remove(old.id);
    _dock._lines[widget.id] = this;
  }

  @override
  Widget build(BuildContext context) => DockCover(
    under: _under,
    clip: ({required inside}) => _LineClip(this, inside: inside),
    child: widget.child,
  );
}

/// What of a line the pill is over, read as it is painted.
class _LineClip extends CustomClipper<Path> {
  final _DockLineState line;
  final bool inside;

  _LineClip(this.line, {required this.inside})
    : super(reclip: line._dock._ride);

  @override
  Path getClip(Size size) {
    final dock = line._dock;
    final i = dock._ids?.indexOf(line.widget.id) ?? -1;
    final pill = i < 0 ? null : dock._drawn?.shape;
    return dockCut(
      pill?.shift(-dock._places[i].line.topLeft) ?? RRect.zero,
      size,
      inside: inside,
    );
  }

  @override
  bool shouldReclip(_LineClip old) => old.line != line || old.inside != inside;
}
