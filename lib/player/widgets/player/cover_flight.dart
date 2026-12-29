import 'dart:math' as math;
import 'dart:ui';

import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/player/widgets/player/track_deck.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The playing cover on its way between the docked player and the open one:
/// one picture that goes from one place to the other as the player's field
/// grows, while the two that stand there are not painted.
///
/// It is where the two [CoverSpot]s are, read as it paints: a finger, a
/// folded column, a raised sheet and a paused cover move the ends, and it
/// starts and lands on them to the pixel.
class CoverFlight {
  CoverFlight(this.expansion);

  /// The player's: 0 = docked, 1 = open.
  final Animation<double> expansion;

  /// The open player fades over the window: nothing flies.
  bool off = false;

  /// A phone's cover may start on its way to another track, or from a swipe.
  final DeckSlide slide = DeckSlide();

  static CoverFlight? maybeOf(BuildContext context) =>
      _FlightScope.of(context)?.flight;

  final Map<CoverEnd, RenderBox> _roots = {};
  final Map<CoverEnd, RenderCoverSpot> _spots = {};

  /// Whether the picture is between the two, and they are hidden.
  bool get flying {
    final e = expansion.value;
    return !off &&
        e > 0 &&
        e < 1 &&
        CoverEnd.values.every(
          (end) => _roots[end] != null && (_spots[end]?.hasSize ?? false),
        );
  }

  /// How wide the open cover is for its height.
  double get openShape {
    final spot = _spots[CoverEnd.open];
    return spot == null || !spot.hasSize || spot.size.isEmpty
        ? 1
        : spot.size.aspectRatio;
  }

  /// Where [end]'s cover stands in what holds it, once laid out.
  Rect _rectOf(CoverEnd end) {
    final spot = _spots[end]!;
    return MatrixUtils.transformRect(
      spot.getTransformTo(_roots[end]),
      Offset.zero & spot.size,
    );
  }

  void _changed() {
    for (final spot in _spots.values) {
      spot.check();
    }
  }
}

/// The two ends of the way.
enum CoverEnd { docked, open }

class _FlightScope extends InheritedWidget {
  final CoverFlight flight;
  final CoverEnd end;

  const _FlightScope({
    required this.flight,
    required this.end,
    required super.child,
  });

  static _FlightScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FlightScope>();

  @override
  bool updateShouldNotify(_FlightScope old) =>
      old.flight != flight || old.end != end;
}

/// Holds one of the two players, whose cover [flight] carries.
class CoverFlightEnd extends StatelessWidget {
  final CoverFlight flight;
  final CoverEnd end;
  final Widget child;

  const CoverFlightEnd({
    super.key,
    required this.flight,
    required this.end,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => _FlightScope(
    flight: flight,
    end: end,
    child: _FlightRoot(flight: flight, end: end, child: child),
  );
}

class _FlightRoot extends SingleChildRenderObjectWidget {
  final CoverFlight flight;
  final CoverEnd end;

  const _FlightRoot({required this.flight, required this.end, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlightRoot(flight, end);
}

class _RenderFlightRoot extends RenderProxyBox {
  _RenderFlightRoot(this.flight, this.end);

  final CoverFlight flight;
  final CoverEnd end;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    flight._roots[end] = this;
  }

  @override
  void detach() {
    if (flight._roots[end] == this) flight._roots.remove(end);
    super.detach();
  }
}

/// What stands beside a docked cover. It is gone before the flying one reaches
/// it, and comes back once that has passed.
class CoverGivesWay extends StatelessWidget {
  final Widget child;

  const CoverGivesWay({super.key, required this.child});

  /// How much of the way it takes.
  static const double part = 0.06;

  @override
  Widget build(BuildContext context) {
    final flight = CoverFlight.maybeOf(context);
    if (flight == null) return child;
    return FadeTransition(opacity: flight.expansion.drive(_fade), child: child);
  }

  static final Animatable<double> _fade = Animatable.fromCallback(
    (e) => (1 - e / part).clamp(0.0, 1.0),
  );
}

/// A cover [CoverFlight] starts from or lands on. Anywhere else it is only its
/// child.
class CoverSpot extends SingleChildRenderObjectWidget {
  /// The corners it has now.
  final double radius;

  /// How much of it melts into the field at its foot (a phone's open one).
  final double melt;

  const CoverSpot({
    super.key,
    required this.radius,
    this.melt = 0,
    required super.child,
  });

  @override
  RenderCoverSpot createRenderObject(BuildContext context) {
    final scope = _FlightScope.of(context);
    return RenderCoverSpot(scope?.flight, scope?.end)
      ..radius = radius
      ..melt = melt;
  }

  @override
  void updateRenderObject(BuildContext context, RenderCoverSpot renderObject) {
    renderObject
      ..radius = radius
      ..melt = melt;
  }
}

class RenderCoverSpot extends RenderProxyBox {
  RenderCoverSpot(this.flight, this.end);

  final CoverFlight? flight;
  final CoverEnd? end;
  double radius = 0;
  double melt = 0;

  /// As it was last painted.
  bool _hidden = false;

  void check() {
    if ((flight?.flying ?? false) != _hidden) markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    final flight = this.flight;
    if (flight == null) return;
    flight._spots[end!] = this;
    flight.expansion.addListener(check);
  }

  @override
  void detach() {
    final flight = this.flight;
    if (flight != null) {
      flight.expansion.removeListener(check);
      if (flight._spots[end] == this) flight._spots.remove(end);
      flight._changed();
    }
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    // The other one is hidden from the frame this one is there.
    flight?._changed();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _hidden = flight?.flying ?? false;
    if (!_hidden) super.paint(context, offset);
  }
}

/// The picture on its way, over the docked player and under the open one. It
/// fills the player's field.
class FlyingCover extends StatelessWidget {
  final CoverFlight flight;

  /// The field's two places in the window, its own now, and its corners.
  final Rect docked;
  final Rect field;
  final double corner;

  /// How large the picture is made: at least the larger of the two.
  final double side;

  /// A phone's: tracks go by in it as in the open one.
  final bool slides;

  /// How far ahead of the field the cover is on its way, most half way: a
  /// phone's reaches both edges with it, and leaves no strip beside it. It
  /// gains that only once the names beside it have gone.
  final double lead;

  const FlyingCover({
    super.key,
    required this.flight,
    required this.docked,
    required this.field,
    required this.corner,
    required this.side,
    this.slides = false,
    this.lead = 0,
  });

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: _FlightPaint(
        flight: flight,
        docked: docked,
        field: field,
        corner: corner,
        side: side,
        lead: lead,
        ground: FlumaelTokens.of(context).ground,
        child: slides
            ? TrackDeck(
                swipes: false,
                takes: flight.slide,
                // As far apart as in the open one, which cuts its sides.
                gap: side * (flight.openShape - 1) + 16,
                builder: (context, track, _) =>
                    TrackCover.playing(track: track, size: side, radius: 0),
              )
            : PlayingCover(size: side, radius: 0),
      ),
    ),
  );
}

class _FlightPaint extends SingleChildRenderObjectWidget {
  final CoverFlight flight;
  final Rect docked;
  final Rect field;
  final double corner;
  final double side;
  final double lead;
  final Color ground;

  const _FlightPaint({
    required this.flight,
    required this.docked,
    required this.field,
    required this.corner,
    required this.side,
    required this.lead,
    required this.ground,
    super.child,
  });

  @override
  _RenderFlight createRenderObject(BuildContext context) => _RenderFlight(this);

  @override
  void updateRenderObject(BuildContext context, _RenderFlight renderObject) =>
      renderObject.spec = this;
}

class _RenderFlight extends RenderProxyBox {
  _RenderFlight(this._spec);

  _FlightPaint _spec;
  set spec(_FlightPaint value) {
    final resized = value.side != _spec.side;
    _spec = value;
    resized ? markNeedsLayout() : markNeedsPaint();
  }

  @override
  void performLayout() {
    child?.layout(BoxConstraints.tight(Size.square(_spec.side)));
    size = constraints.biggest;
  }

  @override
  bool get alwaysNeedsCompositing => true;

  final LayerHandle<ClipRRectLayer> _shape = LayerHandle();
  final LayerHandle<TransformLayer> _place = LayerHandle();

  @override
  void dispose() {
    _shape.layer = null;
    _place.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final flight = _spec.flight;
    final child = this.child;
    if (child == null || !flight.flying) return;
    final e = flight.expansion.value;
    final from = flight._spots[CoverEnd.docked]!;
    final to = flight._spots[CoverEnd.open]!;
    final start = flight._rectOf(CoverEnd.docked).shift(_spec.docked.topLeft);
    final end = flight._rectOf(CoverEnd.open);
    // Its place goes with the field, only its size ahead.
    final grown = _spec.lead == 0 ? e : e * e * 1.15 / (e + 0.15);
    final rect =
        (Offset.lerp(start.topLeft, end.topLeft, e)! - _spec.field.topLeft) &
        Size.lerp(
          start.size,
          end.size,
          grown + _spec.lead * grown * (1 - grown),
        )!;
    if (rect.isEmpty) return;
    // Near the field's corner it stays concentric with it.
    final radius = math.max(
      lerpDouble(from.radius, to.radius, e)!,
      _spec.corner - math.max(rect.left, rect.top),
    );
    // The foot melts as the open player's words come.
    final melt = lerpDouble(
      from.melt,
      to.melt,
      ((e - 0.3) / 0.6).clamp(0.0, 1.0),
    )!;
    final shape = RRect.fromRectAndRadius(
      Offset.zero & rect.size,
      Radius.circular(math.max(0, radius)),
    ).scaleRadii();
    // The whole of the picture's shorter side, its longer one cut.
    final side = math.max(rect.width, rect.height);
    final scale = side / _spec.side;
    _shape.layer = context.pushClipRRect(
      true,
      offset + rect.topLeft,
      shape.outerRect,
      shape,
      (context, offset) {
        _place.layer = context.pushTransform(
          true,
          offset,
          Matrix4.translationValues(
            (rect.width - side) / 2,
            (rect.height - side) / 2,
            0,
          )..scaleByDouble(scale, scale, 1, 1),
          (context, offset) => context.paintChild(child, offset),
          oldLayer: _place.layer,
        );
        if (melt > 0) {
          CoverMelt.paint(
            context.canvas,
            offset & rect.size,
            _spec.ground,
            melt,
          );
        }
      },
      oldLayer: _shape.layer,
    );
  }
}

/// A phone's cover melting into the field at its foot.
abstract final class CoverMelt {
  static void paint(Canvas canvas, Rect rect, Color ground, double opacity) {
    Color veil(double alpha) => ground.withValues(alpha: alpha * opacity);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [veil(0), veil(0.16), veil(0.5), veil(0.84), veil(1)],
          stops: stops,
        ).createShader(rect),
    );
  }

  static const List<double> stops = [0.6, 0.7, 0.8, 0.9, 0.99];
}
