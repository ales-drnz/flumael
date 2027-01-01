import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flumael/shared/widgets/flumael/bent_way.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/image/cover_source.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The cover a page was opened from, as it was pressed. It is the cover of an
/// item, not a place: where the list moves it, it is found again ([_follow]).
class CoverStart {
  Element _element;
  final CommonImage image;

  /// The page it is on.
  final ModalRoute<dynamic>? route;
  final NavigatorState? navigator;

  /// The list it was pressed in.
  final BuildContext? _list;

  CoverStart._(this._element, this.image)
    : route = ModalRoute.of(_element),
      navigator = Navigator.maybeOf(_element),
      _list = _element.findAncestorStateOfType<ScrollableState>()?.context;

  /// The cover in sight that [matches] says is the one, in what [context]
  /// holds: what was pressed. Else the one it stands beside ([CoverBeside]).
  /// Null where there is none, as behind a name.
  static CoverStart? find(
    BuildContext context,
    bool Function(CommonImage image) matches,
  ) {
    CoverStart? found;
    void visit(Element element) {
      if (found != null) return;
      final widget = element.widget;
      if (widget is CommonImage) {
        if (!matches(widget)) return;
        final start = CoverStart._(element, widget);
        if (start.inSight) found = start;
      } else {
        element.visitChildElements(visit);
      }
    }

    context.visitChildElements(visit);
    if (found == null) {
      context.visitAncestorElements((element) {
        if (element.widget is! CoverBeside) return true;
        element.visitChildElements(visit);
        return false;
      });
    }
    return found;
  }

  /// Whether it can be seen where it is.
  bool get inSight => CoverJourney._sees(navigator, source);

  /// Whether it stands in a [T].
  bool isIn<T extends Widget>() =>
      _element.findAncestorWidgetOfExactType<T>() != null;

  /// How large it is drawn where it stands in a [CoverFrame], larger than any
  /// other: it starts just as sharp.
  double? get _framed =>
      _element.mounted &&
          _element.findAncestorWidgetOfExactType<CoverFrame>() != null
      ? image.width
      : null;

  bool _isIt(Widget widget) =>
      widget is CommonImage &&
      widget.artwork == image.artwork &&
      widget.placeholderIcon == image.placeholderIcon;

  /// Null once the place holds another cover, or none.
  RenderCoverSource? get source =>
      _isLive(_element) && _isIt(_element.widget) ? _coverOf(_element) : null;

  /// What was taken out of the tree in this frame may not be asked anything.
  static bool _isLive(BuildContext? context) =>
      context is Element &&
      context.mounted &&
      (context.renderObject?.attached ?? false);

  static RenderCoverSource? _coverOf(Element element) {
    final box =
        element.findAncestorRenderObjectOfType<RenderCoverFrame>() ??
        element.findRenderObject();
    return box is RenderCoverSource ? box : null;
  }

  /// Finds it where its list has it now, the nearest to [near] of those in
  /// sight. False where there is none.
  bool _follow(Rect? near) {
    final list = _list ?? route?.subtreeContext;
    if (list == null || !_isLive(list)) return false;
    Element? found;
    var least = double.infinity;
    void visit(Element element) {
      if (element.widget is! CommonImage) {
        element.visitChildElements(visit);
        return;
      }
      if (!_isIt(element.widget)) return;
      final cover = _coverOf(element);
      if (!CoverJourney._sees(navigator, cover)) return;
      final far = near == null
          ? 0.0
          : (cover!.place!.center - near.center).distance;
      if (far >= least) return;
      least = far;
      found = element;
    }

    list.visitChildElements(visit);
    if (found == null) return false;
    _element = found!;
    return true;
  }
}

/// What opens the page of a cover from beside it, as the docked player's menu:
/// that cover goes with the page.
class CoverBeside extends StatelessWidget {
  final Widget child;

  const CoverBeside({super.key, required this.child});

  @override
  Widget build(BuildContext context) => child;
}

/// The opening of a page from a cover: the cover goes from where it was
/// pressed to its place in the page's header, the header's colour comes behind
/// it and the words with it, and the sheet rises. Closed, all of it goes back.
///
/// A cover that is not on a page, as one of the sidebar's, stays where it is
/// and a copy of it goes, over the whole window ([outside]).
///
/// One cut by a frame ([CoverFrame]) goes with it: the frame draws in to the
/// place in the header, the cover fills it all the way, and what was written
/// over it fades.
///
/// Where its list moves it meanwhile the cover goes to its new place, bending
/// on the way ([BentWay]). Where it is no more in sight the page leaves alone
/// ([alone]), and a cover already on its way fades.
///
/// The page's parts read it from [CoverJourneyScope]. The route owns it and
/// says when the page leaves ([leave]).
class CoverJourney {
  CoverJourney(
    this.start,
    this._controller, {
    required this.navigator,
    required this.tracking,
    required this.alone,
    this.under = false,
  }) : _curved = CurvedAnimation(
         parent: _controller,
         curve: const _Settle(),
         reverseCurve: const _Settle().flipped,
       ) {
    progress = _Progress(this);
    words = progress.drive(_between(0.3, 0.75));
    head = progress.drive(_between(0, 0.4));
    _controller.addListener(_step);
  }

  static const Duration openDuration = Duration(milliseconds: 460);
  static const Duration closeDuration = Duration(milliseconds: 360);

  final CoverStart start;

  /// The one the page is on.
  final NavigatorState navigator;
  final AnimationController _controller;
  final CurvedAnimation _curved;

  /// Whether a finger moves the page: it is followed as it goes.
  final bool Function() tracking;

  /// Says that the page, already leaving, goes without its cover after all.
  final VoidCallback alone;

  /// The cover is in what the page comes over, which is not a page.
  final bool under;

  /// 0 on the page before, 1 at rest.
  late final Animation<double> progress;

  /// The opacity of the header's words, and of its colour.
  late final Animation<double> words;
  late final Animation<double> head;

  RenderCoverSource? _source;
  RenderCoverSource? _landing;

  /// The colours round its place in the header.
  FlumaelTokens? _there;
  Rect? _from;
  double _corner = 0;
  Alignment _part = Alignment.center;
  bool _on = true;

  final BentWay _way = BentWay();

  /// Whether the page is going.
  bool _back = false;

  /// The page before is laid out only as this one starts to go: until then
  /// nobody knows where its list has the cover.
  bool _unsure = false;

  /// How far it was as its place went; null while it has one.
  double? _gone;
  Duration? _looked;
  bool _disposed = false;

  /// The one that is not painted in its place.
  RenderCoverSource? _away;
  late final bool Function(RenderCoverSource) _standIn = _standsFor;

  /// Whether the cover starts from out of the page's own navigator.
  bool get outside => !under && start.navigator != navigator;

  /// Whether the page moves by the cover, and not by itself.
  bool get carries => _on && _landing != null;

  /// Whether the cover is between its two places.
  bool get flying => carries && progress.value > 0 && progress.value < 1;

  static Animatable<double> _between(double from, double to) =>
      Animatable.fromCallback(
        (v) => ((v - from) / (to - from)).clamp(0.0, 1.0),
      );

  void _step() {
    // The page came without its cover: it arrives as any other. At the very
    // first step it is not built yet.
    if (_landing == null && _controller.value > 0) _on = false;
    _source ??= start.source;
    _hide();
    if (_unsure) _settleSoon();
  }

  void _hide() {
    if (_disposed) return;
    final away = flying && !outside ? _source : null;
    if (_away != away) _away?.hidden = false;
    _away = away?..hidden = true;
    _landing?.hidden = flying;
    if (away != null) {
      RenderCoverSource.standIn = _standIn;
    } else {
      _standNoMore();
    }
  }

  void _standNoMore() {
    if (identical(RenderCoverSource.standIn, _standIn)) {
      RenderCoverSource.standIn = null;
    }
  }

  bool _standsFor(RenderCoverSource cover) {
    if (cover == _landing) return cover.hidden;
    _look();
    return cover == _source ? flying : cover != _away && cover.hidden;
  }

  /// Sees, once a frame and when all is laid out, whether the cover is still
  /// where it was.
  void _look() {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    if (_looked == now || _unsure || _gone != null) return;
    _looked = now;
    final before = _source;
    _source = start.source;
    if (_source == null || _back && !start.inSight) {
      _source = start._follow(_from) ? start.source : null;
      if (_source == null) _gone = progress.value;
    }
    if (_source != before) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _hide());
    }
  }

  /// The page is about to go. Without both of its places in sight the cover
  /// stays, and the page leaves as any other: false.
  bool leave() {
    _back = true;
    _gone = null;
    // Called back on its way, it turns round.
    if (!_controller.isCompleted) return carries;
    final laidOut = outside || under;
    _on =
        _sees(navigator, _landing) &&
        (start.route?.isActive ?? false) &&
        (!laidOut || start.inSight || start._follow(_from));
    _source = start.source;
    _unsure = _on && !laidOut;
    if (_unsure) _settleSoon();
    return _on;
  }

  void _settleSoon() =>
      SchedulerBinding.instance.addPostFrameCallback((_) => _settle());

  /// The page before is laid out: whether the cover has where to go.
  void _settle() {
    // A finger that has not moved yet has shown nothing.
    if (_disposed || !_unsure || _controller.isCompleted) return;
    _unsure = false;
    if (start.inSight || start._follow(_from)) {
      _source = start.source;
      _hide();
      return;
    }
    _on = false;
    _hide();
    alone();
  }

  /// Whether the middle of [cover] is in [navigator]'s room, and not scrolled
  /// out of what holds it.
  static bool _sees(NavigatorState? navigator, RenderCoverSource? cover) {
    final place = cover?.place;
    if (place == null || navigator == null || !navigator.mounted) return false;
    bool holds(RenderObject? box) =>
        box is RenderBox &&
        box.attached &&
        box.hasSize &&
        MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        ).contains(place.center);
    if (!holds(navigator.context.findRenderObject())) return false;
    for (
      RenderObject? view = RenderAbstractViewport.maybeOf(cover);
      view != null;
      view = RenderAbstractViewport.maybeOf(view.parent)
    ) {
      if (!holds(view)) return false;
    }
    return true;
  }

  /// Where the cover is now, in the window, its corners, and which part of it
  /// is seen where it is cut.
  ({Rect rect, double corner, Alignment part, double opacity})? _now() {
    if (!flying) return null;
    _look();
    if (_source case final source?) {
      if (source.place case final place?) {
        _from = place;
        _corner = _cornerOf(place);
      }
      if (source is RenderCoverFrame) {
        _corner = source.corner;
        _part = source.alignment;
      }
    }
    final from = _from;
    final to = _landing?.place;
    if (from == null || to == null) return null;
    final v = progress.value;
    return (
      rect: _way.at(
        Rect.lerp(from, to, v)!,
        end: from,
        left: _back ? v : 1 - v,
        back: _back,
      ),
      corner: lerpDouble(_corner, _cornerOf(to), v)!,
      part: Alignment.lerp(_part, Alignment.center, v)!,
      opacity: switch (_gone) {
        final gone? when _back && gone > 0 => (v / gone).clamp(0.0, 1.0),
        _ => 1,
      },
    );
  }

  /// What was written over the cover, on its way out.
  OffsetLayer? get _over => switch (_source) {
    final RenderCoverFrame frame when !outside && head.value < 1 => frame.over,
    _ => null,
  };

  double _cornerOf(Rect rect) => start.image.shape == BoxShape.circle
      ? rect.shortestSide / 2
      : artworkBorderRadius(rect.width);

  void dispose() {
    _disposed = true;
    _controller.removeListener(_step);
    _away?.hidden = false;
    _standNoMore();
    _curved.dispose();
  }
}

/// A surface coming to rest: fast from the first frame, and slower to its end.
class _Settle extends Curve {
  const _Settle();

  static const double _speed = 7;

  @override
  double transformInternal(double t) =>
      (1 - (1 + _speed * t) * math.exp(-_speed * t)) /
      (1 - (1 + _speed) * math.exp(-_speed));
}

class _Progress extends Animation<double>
    with AnimationWithParentMixin<double> {
  _Progress(this.journey);

  final CoverJourney journey;

  @override
  Animation<double> get parent => journey._controller;

  @override
  double get value => !journey._on
      ? 1
      : journey.tracking()
      ? journey._controller.value
      : journey._curved.value;
}

/// Gives the page of a [CoverJourney] its journey; null for a part of it where
/// no cover lands.
class CoverJourneyScope extends InheritedWidget {
  final CoverJourney? journey;

  const CoverJourneyScope({
    super.key,
    required this.journey,
    required super.child,
  });

  static CoverJourney? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CoverJourneyScope>()?.journey;

  @override
  bool updateShouldNotify(CoverJourneyScope old) => old.journey != journey;
}

/// The cover of a page's header, where a [CoverJourney] ends.
class CoverLanding extends SingleChildRenderObjectWidget {
  const CoverLanding({super.key, required super.child});

  @override
  RenderCoverSource createRenderObject(BuildContext context) {
    final journey = CoverJourneyScope.maybeOf(context);
    journey?._there = FlumaelTokens.of(context);
    return _RenderLanding(journey);
  }
}

class _RenderLanding extends RenderCoverSource {
  _RenderLanding(this.journey);

  final CoverJourney? journey;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    final journey = this.journey;
    if (journey == null) return;
    journey._landing = this;
    hidden = journey.flying;
  }

  @override
  void detach() {
    if (journey?._landing == this) journey!._landing = null;
    super.detach();
  }
}

/// The cover on its way, over the page.
class TravellingCover extends StatelessWidget {
  final CoverJourney journey;

  const TravellingCover({super.key, required this.journey});

  /// How large it is made, whatever its size on the way.
  static const double _side = 320;

  @override
  Widget build(BuildContext context) {
    final image = journey.start.image;
    final framed = journey.start._framed;
    final side = framed ?? _side;
    final cover = CommonImage(
      artwork: image.artwork,
      placeholderIcon: image.placeholderIcon,
      width: side,
      height: side,
      borderRadius: 0,
      disableFade: true,
      sharp: framed != null && image.sharp,
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: _Travel(
          journey: journey,
          side: side,
          child: image.artwork == null ? _turning(cover) : cover,
        ),
      ),
    );
  }

  /// A glyph takes the colours of the header on its way there.
  Widget _turning(Widget cover) {
    final to = journey.progress;
    return Stack(
      children: [
        FadeTransition(opacity: ReverseAnimation(to), child: cover),
        FadeTransition(
          opacity: to,
          child: AnimatedBuilder(
            animation: to,
            builder: (context, cover) => TokenScope(
              tokens: journey._there ?? FlumaelTokens.of(context),
              child: cover!,
            ),
            child: cover,
          ),
        ),
      ],
    );
  }
}

class _Travel extends SingleChildRenderObjectWidget {
  final CoverJourney journey;

  /// How large the cover is made.
  final double side;

  const _Travel({required this.journey, required this.side, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTravel(journey, side);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderTravel).side = side;
}

class _RenderTravel extends RenderProxyBox {
  _RenderTravel(this.journey, this._side);

  final CoverJourney journey;

  double _side;
  set side(double value) {
    if (value == _side) return;
    _side = value;
    markNeedsLayout();
  }

  final LayerHandle<ClipRRectLayer> _shape = LayerHandle();
  final LayerHandle<TransformLayer> _place = LayerHandle();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    journey.progress.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    journey.progress.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _shape.layer = null;
    _place.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    child?.layout(BoxConstraints.tight(Size.square(_side)));
    size = constraints.biggest;
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final now = journey._now();
    if (now == null || child == null) return;
    if (now.opacity < 1) {
      context.pushOpacity(
        offset,
        (255 * now.opacity).round(),
        (context, offset) => _draw(context, offset, now),
      );
    } else {
      _draw(context, offset, now);
    }
  }

  void _draw(
    PaintingContext context,
    Offset offset,
    ({Rect rect, double corner, Alignment part, double opacity}) now,
  ) {
    final (rect: place, :corner, :part, opacity: _) = now;
    final rect = place.shift(-localToGlobal(Offset.zero));
    // The whole of the picture's shorter side, its longer one cut.
    final side = rect.longestSide;
    final scale = side / _side;
    final cut = part.alongOffset(rect.size - Size.square(side) as Offset);
    _shape.layer = context.pushClipRRect(
      true,
      offset + rect.topLeft,
      Offset.zero & rect.size,
      RRect.fromRectAndRadius(Offset.zero & rect.size, Radius.circular(corner)),
      (context, offset) {
        _place.layer = context.pushTransform(
          true,
          offset,
          Matrix4.translationValues(cut.dx, cut.dy, 0)
            ..scaleByDouble(scale, scale, 1, 1),
          (context, offset) => context.paintChild(child!, offset),
          oldLayer: _place.layer,
        );
        if (journey._over case final over?) {
          context.pushOpacity(
            offset,
            (255 * (1 - journey.head.value)).round(),
            (context, offset) {
              over.offset = offset;
              context.addLayer(over);
            },
          );
        }
      },
      oldLayer: _shape.layer,
    );
  }
}

/// Where a page's sheet starts under its header, and how far below its place
/// it is on the way.
class SheetRise {
  final CoverJourney journey;

  /// The whole header, down to [inset] past the sheet's top, and the page.
  final GlobalKey header;
  final GlobalKey page;
  final double inset;

  const SheetRise({
    required this.journey,
    required this.header,
    required this.page,
    required this.inset,
  });

  /// Null at rest.
  ({double top, double drop})? get now {
    if (!journey._on || journey.progress.value >= 1) return null;
    final header = this.header.currentContext?.findRenderObject();
    final page = this.page.currentContext?.findRenderObject();
    if (header is! RenderBox || page is! RenderBox) return null;
    if (!header.hasSize || !page.hasSize) return null;
    final top =
        header.localToGlobal(Offset(0, header.size.height)).dy -
        page.localToGlobal(Offset.zero).dy -
        inset;
    return (
      top: top,
      drop: math.max(0, page.size.height - top) * (1 - journey.progress.value),
    );
  }
}

/// A sliver of the sheet, which rises with it. Only painted elsewhere: the
/// page is laid out once.
class SliverRise extends SingleChildRenderObjectWidget {
  final SheetRise rise;

  const SliverRise({super.key, required this.rise, required Widget sliver})
    : super(child: sliver);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverRise(rise);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderSliverRise).rise = rise;
}

class _RenderSliverRise extends RenderProxySliver {
  _RenderSliverRise(this.rise);

  /// Of one journey for good: only its measures change.
  SheetRise rise;

  Animation<double> get _progress => rise.journey.progress;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _progress.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _progress.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset + Offset(0, rise.now?.drop ?? 0));

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    transform.translateByDouble(0, rise.now?.drop ?? 0, 0, 1);
    super.applyPaintTransform(child, transform);
  }
}

/// The ground of a page on its way: the header's colour over the page before,
/// and the sheet rising on it. At rest it is the page's own.
class RisingGround extends CustomPainter {
  final SheetRise rise;
  final Color head;
  final Color sheet;
  final double corner;

  RisingGround({
    required this.rise,
    required this.head,
    required this.sheet,
    required this.corner,
  }) : super(repaint: rise.journey.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final page = Offset.zero & size;
    final now = rise.now;
    if (now == null) {
      canvas.drawRect(page, Paint()..color = sheet);
      return;
    }
    canvas
      ..drawRect(
        page,
        Paint()..color = head.withValues(alpha: rise.journey.head.value),
      )
      ..clipRect(page)
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(
            0,
            now.top + now.drop,
            size.width,
            math.max(size.height, now.top + now.drop) + corner,
          ),
          topLeft: Radius.circular(corner),
          topRight: Radius.circular(corner),
        ),
        Paint()..color = sheet,
      );
  }

  @override
  bool shouldRepaint(RisingGround old) =>
      old.head != head ||
      old.sheet != sheet ||
      old.corner != corner ||
      old.rise.inset != rise.inset;
}
