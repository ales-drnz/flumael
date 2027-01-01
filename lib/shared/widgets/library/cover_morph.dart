import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/shared/widgets/flumael/bent_way.dart';
import 'package:flumael/shared/widgets/image/artwork_image.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A list that turns from covers to rows and back, or is narrowed or put in
/// another order: the list itself changes at once, and the covers on screen go
/// from their old place to their new one over it. Where few of them are in both
/// it only fades. Only those move: nothing in the list moves by itself, and nothing here
/// ticks but for that third of a second.
class CoverMorph extends StatefulWidget {
  /// The scroll view, with [fade] over the list and [list] as that sliver's
  /// key.
  final Widget Function(
    BuildContext context,
    Animation<double> fade,
    GlobalKey list,
  )
  builder;

  const CoverMorph({super.key, required this.builder});

  @override
  State<CoverMorph> createState() => CoverMorphState();
}

class _Flight {
  final Rect from;
  Rect? to;
  final double fromRadius;
  double toRadius;
  final ArtworkRef? artwork;

  /// The cover it lands on, if the list still has it: it may change again
  /// under the flight.
  final _MorphCoverState? Function() cover;

  final BentWay _way = BentWay();

  /// How much of the way was left as its cover went.
  double? _gone;

  _Flight(this.from, this.fromRadius, this.artwork, this.cover)
    : toRadius = fromRadius;

  /// Where it is with [v] of the way behind, and how much of it is seen.
  (Rect, double) at(double v, RenderBox box) {
    final left = 1 - v;
    // What is over the list may still be opening.
    final place = cover()?.rectIn(box);
    if (place != null) {
      to = place;
      _gone = null;
    } else if (to != null) {
      _gone ??= left;
    }
    final end = to ?? from;
    return (
      _way.at(Rect.lerp(from, end, v)!, end: end, left: left),
      switch (_gone) {
        final gone? when gone > 0 => (left / gone).clamp(0.0, 1.0),
        _ => 1,
      },
    );
  }
}

class CoverMorphState extends State<CoverMorph>
    with SingleTickerProviderStateMixin {
  final GlobalKey _list = GlobalKey();
  final GlobalKey _paper = GlobalKey();

  final Map<String, _MorphCoverState> _covers = {};
  final Map<String, _Flight> _flights = {};

  /// Counts the flights' starts and ends, for the covers to hide under them.
  final ValueNotifier<int> _turn = ValueNotifier(0);

  static const SpringDescription _spring = FlumaelSprings.calm;

  /// The words that go, and the ones that come at the end.
  static const double _out = 0.08;
  static const double _in = 0.15;

  static final ArrivingSpring _path = ArrivingSpring(_spring);
  static final double _arrives = () {
    var t = 0.0;
    while (!_path.isDone(t) && t < 1) {
      t += 0.005;
    }
    return t;
  }();

  /// The last of the words come as the covers have landed.
  static final double _total = _arrives + 0.06;

  /// The one list only fades into the other, where they are: under reduce
  /// motion, or with little in both.
  bool _still = false;

  late final AnimationController _run = AnimationController(
    vsync: this,
    // A fade is what reduce motion asks for, not a cut.
    animationBehavior: AnimationBehavior.preserve,
    value: 1,
  )..addStatusListener(_ended);

  late final Animation<double> _fade = _run.drive(
    Animatable.fromCallback(
      (v) => _still ? v : ((v * _total - _total + _in) / _in).clamp(0, 1),
    ),
  );
  late final Animation<double> _gone = _run.drive(
    Animatable.fromCallback(
      (v) => _still ? 1 - v : (1 - v * _total / _out).clamp(0, 1),
    ),
  );

  ui.Image? _before;
  double _listTop = 0;
  ScrollPosition? _scroll;
  double _at = 0;

  bool _hides(String id) => _flights.containsKey(id);

  /// Takes what is on screen, just before the list changes: to covers
  /// ([toGrid]) or to rows. [ids] are the items in the list's order.
  void take({required bool toGrid, required List<String> ids}) {
    _land();
    final box = context.findRenderObject();
    final sliver = _list.currentContext?.findRenderObject();
    final paper = _paper.currentContext?.findRenderObject();
    if (box is! RenderBox || sliver is! RenderSliver) return;
    // Not seen yet, as on a page still coming: there is nothing to go from.
    if (paper is! _RenderPaper || paper.waits) return;
    final scroll = Scrollable.maybeOf(_list.currentContext!)?.position;
    if (scroll == null) return;
    _still = FlumaelMotion.reduced(context);
    final screen = Offset.zero & box.size;
    final lead = sliver.constraints.precedingScrollExtent;
    _listTop = math.max(0, lead - scroll.pixels);

    ({int index, double top})? first;
    for (final MapEntry(key: id, value: cover) in _covers.entries) {
      final rect = cover.rectIn(box);
      if (rect == null || !rect.overlaps(screen)) continue;
      final index = ids.indexOf(id);
      if (index >= 0 && (first == null || index < first.index)) {
        first = (index: index, top: rect.top);
      }
      if (!_still) {
        _flights[id] = _Flight(
          rect,
          cover.radiusOf(rect),
          cover.artwork,
          () => _covers[id],
        );
      }
    }
    _before = paper.toImageSync(
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    // Read past its start, the list keeps its first item on screen where it
    // is; at its start, the start.
    if (first != null && scroll.pixels > lead) {
      final width = sliver.constraints.crossAxisExtent;
      scroll.correctPixels(
        math.max(
          0,
          lead + _startOf(first.index, width, toGrid) - math.max(0, first.top),
        ),
      );
    }
    _run.value = 0;
    _turn.value++;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _go(scroll));
  }

  double _startOf(int index, double width, bool grid) {
    if (!grid) {
      return index * (TrackRow.coverRowHeight + FlumaelTokens.segmentGap);
    }
    final room = width - 2 * FlumaelTokens.gutter(context);
    final side = CoverMetrics.sideFor(room);
    final row = index ~/ CoverMetrics.columnsFor(room);
    return row *
        (side +
            CoverMetrics.textExtent(MediaQuery.textScalerOf(context)) +
            CoverMetrics.rowGap);
  }

  void _go(ScrollPosition scroll) {
    if (!mounted) return;
    final box = context.findRenderObject()! as RenderBox;
    final screen = Offset.zero & box.size;
    final before = _flights.length;
    final after = _covers.values
        .where((c) => c.rectIn(box)?.overlaps(screen) ?? false)
        .length;
    _flights.removeWhere((id, flight) {
      final cover = _covers[id];
      final rect = cover?.rectIn(box);
      if (rect == null) return true;
      flight
        ..to = rect
        ..toRadius = cover!.radiusOf(rect);
      return false;
    });
    if (_flights.length * 3 < math.min(before, after)) {
      _flights.clear();
      _still = true;
    }
    _turn.value++;
    _at = scroll.pixels;
    _scroll = scroll..addListener(_scrolled);
    setState(() {});
    _run
      ..duration = _still
          ? FlumaelMotion.micro
          : Duration(milliseconds: (_total * 1000).round())
      ..forward(from: 0);
  }

  /// Scrolled away under them: they are where they were going.
  void _scrolled() {
    if (_scroll case final scroll? when (scroll.pixels - _at).abs() > 0.5) {
      _run.value = 1;
    }
  }

  void _ended(AnimationStatus status) {
    if (status == AnimationStatus.completed && _before != null) {
      _land();
      if (mounted) setState(() {});
    }
  }

  void _land() {
    _scroll?.removeListener(_scrolled);
    _scroll = null;
    _before?.dispose();
    _before = null;
    if (_flights.isEmpty) return;
    _flights.clear();
    _turn.value++;
  }

  @override
  void dispose() {
    _land();
    _run.dispose();
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final before = _before;
    return _MorphScope(
      state: this,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _Paper(key: _paper, child: widget.builder(context, _fade, _list)),
          if (before != null)
            IgnorePointer(
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _BeforePainter(
                        image: before,
                        opacity: _gone,
                        top: _listTop,
                        holes: [
                          for (final f in _flights.values)
                            RRect.fromRectAndRadius(
                              f.from,
                              Radius.circular(f.fromRadius),
                            ),
                        ],
                      ),
                    ),
                    Flow(
                      delegate: _FlightDelegate(_run, _path, _total, [
                        ..._flights.values,
                      ], () => this.context.findRenderObject()! as RenderBox),
                      children: [
                        for (final f in _flights.values)
                          _Flyer(_run, f, before),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// What the list is painted on, which knows whether it is as it was painted.
class _Paper extends SingleChildRenderObjectWidget {
  const _Paper({super.key, required super.child});

  @override
  _RenderPaper createRenderObject(BuildContext context) => _RenderPaper();
}

class _RenderPaper extends RenderRepaintBoundary {
  bool waits = true;

  @override
  void markNeedsPaint() {
    waits = true;
    super.markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    waits = false;
  }
}

/// One cover on its way, as large as the larger of its two ends: the size
/// changes by painting alone, and no picture is decoded for a step.
class _Flyer extends StatelessWidget {
  final Animation<double> run;
  final _Flight flight;

  final ui.Image before;

  const _Flyer(this.run, this.flight, this.before);

  static double sideOf(_Flight f) =>
      math.max(f.from.width, (f.to ?? f.from).width);

  @override
  Widget build(BuildContext context) {
    final side = sideOf(flight);
    final artwork = flight.artwork;
    return ClipRRect(
      clipper: _CornerClipper(run, flight, side),
      child: SizedBox.square(
        dimension: side,
        child: CustomPaint(
          // As it was on screen: here at once, whatever the picture takes.
          painter: _CutPainter(
            before,
            flight.from,
            MediaQuery.devicePixelRatioOf(context),
          ),
          child: artwork == null
              ? null
              : ArtworkImage(
                  artwork: artwork,
                  width: side,
                  height: side,
                  borderRadius: 0,
                  disableFade: true,
                ),
        ),
      ),
    );
  }
}

class _CutPainter extends CustomPainter {
  final ui.Image image;
  final Rect rect;
  final double ratio;

  _CutPainter(this.image, this.rect, this.ratio);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
    image,
    Rect.fromLTWH(
      rect.left * ratio,
      rect.top * ratio,
      rect.width * ratio,
      rect.height * ratio,
    ),
    Offset.zero & size,
    Paint()..filterQuality = FilterQuality.medium,
  );

  @override
  bool shouldRepaint(_CutPainter old) => old.image != image || old.rect != rect;
}

class _CornerClipper extends CustomClipper<RRect> {
  final Animation<double> run;
  final _Flight flight;
  final double side;

  _CornerClipper(this.run, this.flight, this.side) : super(reclip: run);

  @override
  RRect getClip(Size size) {
    final to = flight.to ?? flight.from;
    final v = CoverMorphState._path.x(run.value * CoverMorphState._total);
    final width = ui.lerpDouble(flight.from.width, to.width, v)!;
    final radius = ui.lerpDouble(flight.fromRadius, flight.toRadius, v)!;
    return RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius * side / width),
    );
  }

  @override
  bool shouldReclip(_CornerClipper old) =>
      old.flight != flight || old.side != side;
}

class _FlightDelegate extends FlowDelegate {
  final Animation<double> run;
  final ArrivingSpring path;
  final double arrives;
  final List<_Flight> flights;

  /// What the flights are told in.
  final RenderBox Function() box;

  _FlightDelegate(this.run, this.path, this.arrives, this.flights, this.box)
    : super(repaint: run);

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      const BoxConstraints();

  @override
  void paintChildren(FlowPaintingContext context) {
    final v = path.x(run.value * arrives);
    // The first of the list over the others.
    for (var i = context.childCount - 1; i >= 0; i--) {
      final f = flights[i];
      final (rect, opacity) = f.at(v, box());
      final scale = rect.width / _Flyer.sideOf(f);
      context.paintChild(
        i,
        opacity: opacity,
        transform: Matrix4.diagonal3Values(scale, scale, 1)
          ..setTranslationRaw(rect.left, rect.top, 0),
      );
    }
  }

  @override
  bool shouldRepaint(_FlightDelegate old) => old.flights != flights;

  @override
  bool shouldRelayout(_FlightDelegate old) => old.flights != flights;
}

/// The list as it was, without the covers that are on their way.
class _BeforePainter extends CustomPainter {
  final ui.Image image;
  final Animation<double> opacity;
  final double top;
  final List<RRect> holes;

  _BeforePainter({
    required this.image,
    required this.opacity,
    required this.top,
    required this.holes,
  }) : super(repaint: opacity);

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity.value == 0) return;
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Rect.fromLTRB(0, top, size.width, size.height));
    for (final hole in holes) {
      path.addRRect(hole);
    }
    canvas
      ..save()
      ..clipPath(path)
      ..drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Offset.zero & size,
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, opacity.value)
          ..filterQuality = FilterQuality.low,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BeforePainter old) =>
      old.image != image || old.holes != holes || old.top != top;
}

class _MorphScope extends InheritedWidget {
  final CoverMorphState state;

  const _MorphScope({required this.state, required super.child});

  @override
  bool updateShouldNotify(_MorphScope old) => old.state != state;
}

/// The cover of item [id], in a card or a row: what a [CoverMorph] over it
/// moves.
class MorphCover extends StatefulWidget {
  final String id;
  final ArtworkRef? artwork;
  final bool circle;
  final Widget child;

  const MorphCover({
    super.key,
    required this.id,
    required this.artwork,
    required this.circle,
    required this.child,
  });

  @override
  State<MorphCover> createState() => _MorphCoverState();
}

class _MorphCoverState extends State<MorphCover> {
  CoverMorphState? _scope;

  ArtworkRef? get artwork => widget.artwork;

  double radiusOf(Rect rect) =>
      widget.circle ? rect.width / 2 : artworkBorderRadius(rect.width);

  Rect? rectIn(RenderBox box) {
    final own = context.findRenderObject();
    return own is RenderBox && own.attached && own.hasSize
        ? own.localToGlobal(Offset.zero, ancestor: box) & own.size
        : null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _leave(widget.id);
    _scope = context.dependOnInheritedWidgetOfExactType<_MorphScope>()?.state;
    _scope?._covers[widget.id] = this;
  }

  @override
  void didUpdateWidget(MorphCover old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id) return;
    _leave(old.id);
    _scope?._covers[widget.id] = this;
  }

  void _leave(String id) {
    if (identical(_scope?._covers[id], this)) _scope!._covers.remove(id);
  }

  /// Out of the list it is no place to go to, already in this frame. Moved
  /// elsewhere in the tree, it hears of its scope again.
  @override
  void deactivate() {
    _leave(widget.id);
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) {
    final scope = _scope;
    if (scope == null) return widget.child;
    return ValueListenableBuilder(
      valueListenable: scope._turn,
      builder: (context, _, child) =>
          Opacity(opacity: scope._hides(widget.id) ? 0 : 1, child: child),
      child: widget.child,
    );
  }
}
