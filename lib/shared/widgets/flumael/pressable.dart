import 'dart:math' as math;

import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_rounded.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Brings a control that has just taken the keyboard's focus into the
/// middle of its scroll view, with what is around it.
void revealFocused(BuildContext context) {
  if (Scrollable.maybeOf(context) == null) return;
  Scrollable.ensureVisible(
    context,
    alignment: 0.5,
    duration: FlumaelMotion.move(context, FlumaelMotion.swapIn),
    curve: FlumaelMotion.curve,
  );
}

/// The shape of a control: its fill, its state overlay and the ring of the
/// keyboard's focus follow it, and it can change into another.
@immutable
class ControlShape {
  /// Every corner alike; null with no [corners] = a pill (or a circle, when
  /// square).
  final double? radius;

  /// Each corner its own: a button in a group, a segment of a list.
  final BorderRadius? corners;

  const ControlShape.pill() : radius = null, corners = null;
  const ControlShape.rounded(double this.radius) : corners = null;
  const ControlShape.corners(BorderRadius this.corners) : radius = null;

  RRect rrect(Rect rect) =>
      corners?.toRRect(rect).scaleRadii() ??
      RRect.fromRectAndRadius(
        rect,
        Radius.circular(radius ?? rect.shortestSide / 2),
      ).scaleRadii();

  /// The shape as a decoration's.
  ShapeBorder get border => corners == null && radius == null
      ? const StadiumBorder()
      : RoundedBorder(borderRadius: corners ?? BorderRadius.circular(radius!));

  @override
  bool operator ==(Object other) =>
      other is ControlShape &&
      other.radius == radius &&
      other.corners == corners;

  @override
  int get hashCode => Object.hash(radius, corners);
}

/// What a control is doing right now, for [Pressable.builder].
@immutable
class ControlStates {
  final bool hovered;
  final bool pressed;

  /// Keyboard focus, and only keyboard focus: a click or a tap never
  /// shows it (the highlight mode is traditional).
  final bool focused;

  const ControlStates({
    this.hovered = false,
    this.pressed = false,
    this.focused = false,
  });
}

/// A [Pressable] was pressed, or let go: what stands around it may make
/// room (`ReactiveButtonGroup`).
class PressNotification extends Notification {
  final bool down;

  const PressNotification(this.down);
}

/// The one interactive primitive: everything clickable in the app goes
/// through it, so every control behaves the same way.
///
///  * **Press**: its corners tighten to [pressedShape] and spring back; what
///    has no [fill] to tighten shrinks a little ([pressedScale]). Never a
///    ripple, and nothing moves under reduce motion.
///  * **Shape**: a new [shape] (a button that is now on) is reached by the
///    same spring. Shapes are only painted: nothing is laid out again.
///  * **Keyboard**: focusable, Enter and Space activate it (with the same
///    press); a ring around it, 2 pt away, follows [shape] while it has
///    keyboard focus.
///  * **Pointer**: the click cursor, and — when [overlayColor] is given —
///    an overlay painted over the child in [shape], fading in and out under
///    the pointer and at once for a press.
///  * **Touch**: the hit area is at least [minHitSize] (48 on phones and
///    tablets, 40 with a mouse) around the centre, without changing the
///    layout.
///  * **Semantics**: one node, a button. Without [semanticLabel] the
///    child's text is the label and a control nested inside (a card's
///    Play, a row's Join) stays a node of its own. With it the label
///    replaces the **whole** subtree — see [semanticLabel] before passing
///    one to anything that holds a control or more than a name.
///  * **Disabled** (no [onTap]) is not focusable and has no cursor.
///    **Loading** stays focusable but ignores taps and keys.
class Pressable extends StatefulWidget {
  final Widget? child;

  /// Builds the child from the control's states (hover, press, focus),
  /// for controls whose fill or content changes with them.
  final Widget Function(BuildContext context, ControlStates states)? builder;

  final VoidCallback? onTap;

  /// Replaces everything under the control as its announcement: the
  /// child's text **and every control nested in it** leave the semantics
  /// tree. For a control whose content says nothing (an icon, a swatch) or
  /// would be read twice ("Save, Save").
  ///
  /// Never for a card or row that holds a button, a slider or a field, or
  /// whose other lines carry information: leave it null and the visible
  /// text merges into this node by itself, while the nested controls stay
  /// nodes of their own (`test/helpers/hidden_controls.dart` finds the
  /// pattern).
  final String? semanticLabel;

  /// Semantics: a toggle's state, or the chosen option of a group.
  final bool? toggled;
  final bool? selected;

  final bool loading;

  /// How far the child shrinks while held ([FlumaelTokens.pressMedium] /
  /// [FlumaelTokens.pressLarge]). By default
  /// nothing with a [pressedShape] does.
  final double? pressedScale;

  /// The control's outline, for its [fill], the overlay and the focus ring.
  final ControlShape? shape;

  /// [shape] while held; null = it stays.
  final ControlShape? pressedShape;

  /// Painted behind the child in [shape], fading to a new colour. A control
  /// that gives its fill here, not in a decoration, changes shape.
  final Color? fill;

  /// The [fill] is there only while the control is on: as it comes it opens
  /// from the middle, with a bounce. It goes in its place, fading: drawn in it
  /// would leave the ink on it with nothing under.
  final bool opens;

  /// The line along the inside of [shape].
  final BorderSide side;

  /// How far the fill, the overlay and the ring reach outside the content,
  /// which stays on the page's line.
  final EdgeInsets outset;

  /// The overlay's colour (the control's content colour); null paints no
  /// overlay.
  final Color? overlayColor;

  final FocusNode? focusNode;
  final bool autofocus;

  const Pressable({
    super.key,
    this.child,
    this.builder,
    this.onTap,
    this.semanticLabel,
    this.toggled,
    this.selected,
    this.loading = false,
    this.pressedScale,
    this.shape,
    this.pressedShape,
    this.fill,
    this.opens = false,
    this.side = BorderSide.none,
    this.outset = EdgeInsets.zero,
    this.overlayColor,
    this.focusNode,
    this.autofocus = false,
  }) : assert(child != null || builder != null);

  /// The minimum hit area for [platform]: 48 where the finger is the
  /// pointer, 40 where a mouse is.
  static double minHitSize(TargetPlatform platform) => switch (platform) {
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => 48,
    _ => 40,
  };

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> with TickerProviderStateMixin {
  static const _defaultShape = ControlShape.rounded(FlumaelShape.s);

  bool _down = false;

  /// Off the tree, or on its way off it: a gesture cancelled then is no
  /// longer this control's to show.
  bool _gone = false;
  bool _hover = false;
  bool _focus = false;

  /// The hover overlay coming and going; made the first time the pointer
  /// comes over the control.
  AnimationController? _hoverFade;

  /// The shape on its way to another, and the fill; each made by its first
  /// change, so a row nobody touches has none.
  AnimationController? _morph;
  AnimationController? _tint;

  /// How far a fill that [Pressable.opens] is open; none while it never was.
  AnimationController? _open;
  late final _ShapeRun _shapes = _ShapeRun(_target);
  Color? _fillFrom;

  /// The colours it was last built with: a fill that changes with them is not
  /// the control's own change ([didUpdateWidget]).
  FlumaelTokens? _tokens;

  /// Counts the control's own changes of fill, for [ControlInk].
  int _turn = 0;

  ControlShape get _target {
    final rest = widget.shape ?? _defaultShape;
    return _down && _live ? widget.pressedShape ?? rest : rest;
  }

  void _reshape() {
    final target = _target;
    if (target == _shapes.to) return;
    if (FlumaelMotion.reduced(context)) {
      _morph?.stop();
      _shapes.jump(target);
      return;
    }
    _shapes.turn(target);
    (_morph ??= _shapes.run = AnimationController.unbounded(
      vsync: this,
    )).animateWith(ArrivingSpring(FlumaelSprings.fast));
  }

  bool get _enabled => widget.onTap != null;
  bool get _live => _enabled && !widget.loading;

  void _fadeHover() {
    if (_hover && _live && widget.overlayColor != null) {
      (_hoverFade ??= AnimationController(
        vsync: this,
        duration: FlumaelMotion.micro,
      )).forward();
    } else {
      _hoverFade?.reverse();
    }
  }

  @override
  void didUpdateWidget(Pressable old) {
    super.didUpdateWidget(old);
    _fadeHover();
    _reshape();
    // One still on its way out only comes back.
    if (widget.opens &&
        old.fill == null &&
        widget.fill != null &&
        !(_tint?.isAnimating ?? false)) {
      _openFill();
    }
    // Where the colours round it are turning (another track's, the album's),
    // the fill follows them step by step: a fade of its own for each would
    // leave it behind the rest.
    if (old.fill != widget.fill && _tokens == FlumaelTokens.of(context)) {
      _turn++;
      _fillFrom = _fillNow(old.fill);
      (_tint ??= AnimationController(
        vsync: this,
        duration: FlumaelMotion.micro,
      )).forward(from: 0);
    }
  }

  void _openFill() {
    if (FlumaelMotion.reduced(context)) {
      _open?.value = 1;
      return;
    }
    (_open ??= AnimationController.unbounded(
      vsync: this,
    )).animateWith(ArrivingSpring(FlumaelSprings.bounce));
  }

  /// None for a fill that is not seen: half way from a transparent black the
  /// other colour would be a dark grey.
  static Color? _unseen(Color? fill) => fill?.a == 0 ? null : fill;

  Color? _fillNow(Color? to) {
    final tint = _tint;
    return tint == null || !tint.isAnimating
        ? to
        : Color.lerp(_unseen(_fillFrom), _unseen(to), tint.value);
  }

  @override
  void activate() {
    super.activate();
    _gone = false;
  }

  @override
  void deactivate() {
    _gone = true;
    super.deactivate();
  }

  @override
  void dispose() {
    _hoverFade?.dispose();
    _morph?.dispose();
    _tint?.dispose();
    _open?.dispose();
    super.dispose();
  }

  void _setDown(bool v) {
    if (_down == v) return;
    if (_gone) {
      _down = v;
      return;
    }
    setState(() => _down = v);
    _reshape();
    PressNotification(v).dispatch(context);
  }

  void _activate() {
    if (!_live) return;
    // The same answer a finger gets, so a key press is visible too.
    _setDown(true);
    Future<void>.delayed(FlumaelMotion.keyPress, () {
      if (mounted) _setDown(false);
    });
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final t = _tokens = FlumaelTokens.of(context);
    final reduce = FlumaelMotion.reduced(context);
    final states = ControlStates(
      hovered: _hover && _live,
      pressed: _down && _live,
      focused: _focus,
    );
    Widget content = widget.builder?.call(context, states) ?? widget.child!;

    final overlay = widget.overlayColor;
    content = CustomPaint(
      painter: widget.fill == null && _tint == null && widget.side.width == 0
          ? null
          : _FillPainter(
              shapes: _shapes,
              fill: () => _fillNow(widget.fill),
              open: _open,
              side: widget.side,
              outset: widget.outset,
              repaint: Listenable.merge([_morph, _tint, _open]),
            ),
      foregroundPainter: _StatePainter(
        shapes: _shapes,
        pressed: states.pressed
            ? overlay?.withValues(alpha: FlumaelTokens.pressAlpha)
            : null,
        hovered: overlay?.withValues(alpha: FlumaelTokens.hoverAlpha),
        hover: _hoverFade,
        ring: _focus ? t.secondary : null,
        outset: widget.outset,
        repaint: Listenable.merge([_hoverFade, _morph]),
      ),
      child: _TintScope(turn: _turn, tint: _tint, child: content),
    );

    final scale =
        widget.pressedScale ??
        (widget.pressedShape == null ? FlumaelTokens.pressMedium : 1);
    if (scale != 1) {
      content = AnimatedScale(
        scale: states.pressed && !reduce ? scale : 1,
        duration: _down ? FlumaelMotion.press : FlumaelMotion.release,
        curve: FlumaelMotion.fadeCurve,
        child: content,
      );
    }

    final label = widget.semanticLabel;
    final more = ControlActions._of(context);
    // What is nested inside has none of them.
    if (more != null) content = ControlActions._none(child: content);
    // Outermost, so no box around it refuses a touch that lands outside
    // the control but inside its minimum target.
    return MinHitArea(
      minSize: Pressable.minHitSize(Theme.of(context).platform),
      // One node: the control's text and state merge into it; a control
      // nested inside (a tile's reset button) stays a node of its own.
      child: Semantics(
        container: true,
        button: true,
        enabled: _enabled,
        toggled: widget.toggled,
        selected: widget.selected,
        label: label,
        excludeSemantics: label != null,
        onTap: _live ? widget.onTap : null,
        customSemanticsActions: more,
        child: FocusableActionDetector(
          enabled: _enabled,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          mouseCursor: _live
              ? SystemMouseCursors.click
              : (_enabled ? SystemMouseCursors.basic : MouseCursor.defer),
          onShowHoverHighlight: (v) {
            if (_hover == v) return;
            setState(() => _hover = v);
            _fadeHover();
          },
          onShowFocusHighlight: (v) {
            if (_focus != v) setState(() => _focus = v);
            if (v) revealFocused(context);
          },
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                _activate();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapDown: _live ? (_) => _setDown(true) : null,
            onTapCancel: () => _setDown(false),
            onTapUp: _live ? (_) => _setDown(false) : null,
            onTap: _live ? widget.onTap : null,
            child: content,
          ),
        ),
      ),
    );
  }
}

/// What else the control in [child] does, for a screen reader: on the
/// control's own node, where a node round it would be a stop with no words.
class ControlActions extends InheritedWidget {
  final Map<CustomSemanticsAction, VoidCallback>? actions;

  const ControlActions({
    super.key,
    required Map<CustomSemanticsAction, VoidCallback> this.actions,
    required super.child,
  });

  const ControlActions._none({required super.child}) : actions = null;

  /// Those of every one round the control: a menu's are inside a row's moves.
  static Map<CustomSemanticsAction, VoidCallback>? _of(BuildContext context) {
    Map<CustomSemanticsAction, VoidCallback>? all;
    var at = context.getElementForInheritedWidgetOfExactType<ControlActions>();
    while (at != null) {
      final scope = context.dependOnInheritedElement(at) as ControlActions;
      final actions = scope.actions;
      if (actions == null) break;
      all = {...actions, ...?all};
      InheritedElement? over;
      at.visitAncestorElements((parent) {
        over = parent.getElementForInheritedWidgetOfExactType<ControlActions>();
        return false;
      });
      at = over;
    }
    return all;
  }

  @override
  bool updateShouldNotify(ControlActions old) =>
      !mapEquals(actions, old.actions);
}

/// Tells a control's words and glyph about its fill's fade.
class _TintScope extends InheritedWidget {
  final int turn;
  final Animation<double>? tint;

  const _TintScope({
    required this.turn,
    required this.tint,
    required super.child,
  });

  @override
  bool updateShouldNotify(_TintScope old) => old.turn != turn;
}

/// The ink on a [Pressable]'s fill. As the fill fades to another colour the
/// ink turns with it, half way: at once it would be, for a moment, the colour
/// of the fill still under it, and the word would go.
class ControlInk extends StatefulWidget {
  final Color color;
  final Widget Function(BuildContext context, Color ink) builder;

  const ControlInk({super.key, required this.color, required this.builder});

  @override
  State<ControlInk> createState() => _ControlInkState();
}

class _ControlInkState extends State<ControlInk> {
  int _turn = 0;
  late Color _from = widget.color;

  @override
  void didUpdateWidget(ControlInk old) {
    super.didUpdateWidget(old);
    final turn = context.dependOnInheritedWidgetOfExactType<_TintScope>()?.turn;
    if (turn != null && turn != _turn) {
      _turn = turn;
      _from = old.color;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_TintScope>();
    // One structure with a fade and without: what is under the ink, a cover
    // for one, is not to be made again by the first of them.
    final tint = scope?.tint ?? kAlwaysCompleteAnimation;
    return AnimatedBuilder(
      animation: tint,
      builder: (context, _) =>
          widget.builder(context, tint.value < 0.5 ? _from : widget.color),
    );
  }
}

/// A control's shape and where it is coming from. Read at paint time, so a
/// change of shape rebuilds nothing.
class _ShapeRun {
  _ShapeRun(this.to) : _from = [to];

  ControlShape to;
  AnimationController? run;

  /// The shape left behind; or, turned round halfway, the two it was
  /// between and how far.
  List<ControlShape> _from;
  double _between = 0;

  bool get _moving => run?.isAnimating ?? false;

  void jump(ControlShape target) {
    to = target;
    _from = [target];
  }

  void turn(ControlShape target) {
    if (_moving) {
      _from = [_from.first, to];
      _between = run!.value.clamp(0, 1);
    } else {
      _from = [to];
    }
    to = target;
  }

  RRect rrect(Rect rect) {
    final end = to.rrect(rect);
    if (!_moving) return end;
    var start = _from.first.rrect(rect);
    if (_from.length > 1) start = _mix(start, _from.last.rrect(rect), _between);
    return _mix(start, end, run!.value);
  }

  /// `RRect.lerp`, with no corner under zero where the spring passes its
  /// end.
  static RRect _mix(RRect a, RRect b, double t) {
    Radius c(Radius x, Radius y) =>
        Radius.circular(math.max(0, x.x + (y.x - x.x) * t));
    return RRect.fromRectAndCorners(
      b.outerRect,
      topLeft: c(a.tlRadius, b.tlRadius),
      topRight: c(a.trRadius, b.trRadius),
      bottomLeft: c(a.blRadius, b.blRadius),
      bottomRight: c(a.brRadius, b.brRadius),
    ).scaleRadii();
  }
}

/// What a fill takes of [rect] while it is [open] so far: it starts from six
/// tenths of its length, never shorter than it is thick, and a circle from six
/// tenths of its size. Past its end it reaches a few pixels at each side, less
/// than a dock leaves round its places.
@visibleForTesting
Rect opened(Rect rect, double open) {
  const start = 0.6;
  const reach = 12.0;
  if (open == 1) return rect;
  double part(double from, double to) {
    if (open < 1) return from + (to - from) * math.max(0, open);
    return to + reach * (1 - math.exp((1 - open) * (to - from) / reach));
  }

  final (long, thick) = (rect.longestSide, rect.shortestSide);
  if (long - thick < 1) {
    return Rect.fromCenter(
      center: rect.center,
      width: part(rect.width * start, rect.width),
      height: part(rect.height * start, rect.height),
    );
  }
  final length = part(math.max(thick, long * start), long);
  return Rect.fromCenter(
    center: rect.center,
    width: rect.width > rect.height ? length : rect.width,
    height: rect.width > rect.height ? rect.height : length,
  );
}

/// Paints the control's fill and its border.
class _FillPainter extends CustomPainter {
  final _ShapeRun shapes;
  final ValueGetter<Color?> fill;
  final Animation<double>? open;
  final BorderSide side;
  final EdgeInsets outset;

  const _FillPainter({
    required this.shapes,
    required this.fill,
    required this.open,
    required this.side,
    required this.outset,
    super.repaint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = shapes.rrect(
      opened(outset.inflateRect(Offset.zero & size), open?.value ?? 1),
    );
    final color = fill();
    if (color != null && color.a > 0) {
      drawRounded(canvas, rrect, Paint()..color = color);
    }
    if (side.style != BorderStyle.none && side.width > 0) {
      canvas.drawRRect(rrect.deflate(side.width / 2), side.toPaint());
    }
  }

  // The shapes change under the painter: a rebuild of the control paints it
  // again.
  @override
  bool shouldRepaint(_FillPainter old) => true;
}

/// Paints the hover/pressed overlay over the child and the focus ring
/// around it, both in the control's shape.
class _StatePainter extends CustomPainter {
  final _ShapeRun shapes;

  /// The overlay while held, null otherwise.
  final Color? pressed;

  /// The overlay under the pointer, as far in as [hover] is.
  final Color? hovered;
  final Animation<double>? hover;
  final Color? ring;
  final EdgeInsets outset;

  const _StatePainter({
    required this.shapes,
    this.pressed,
    this.hovered,
    this.hover,
    this.ring,
    required this.outset,
    super.repaint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = outset.inflateRect(Offset.zero & size);
    final h = hovered;
    final o =
        pressed ??
        h?.withValues(
          alpha: h.a * FlumaelMotion.curve.transform(hover?.value ?? 0),
        );
    if (o != null && o.a > 0) {
      drawRounded(canvas, shapes.rrect(rect), Paint()..color = o);
    }
    final r = ring;
    if (r != null) {
      const inset =
          FlumaelTokens.focusRingGap + FlumaelTokens.focusRingWidth / 2;
      canvas.drawRRect(
        shapes.rrect(rect).inflate(inset),
        Paint()
          ..color = r
          ..style = PaintingStyle.stroke
          ..strokeWidth = FlumaelTokens.focusRingWidth,
      );
    }
  }

  @override
  bool shouldRepaint(_StatePainter old) => true;
}

/// Accepts hits in at least a [minSize] square around its centre, without
/// changing its size: a 32 pt chip still takes a 48 pt finger. Where two
/// such areas overlap, the one painted later wins, as with any stack.
class MinHitArea extends SingleChildRenderObjectWidget {
  final double minSize;

  const MinHitArea({super.key, required this.minSize, super.child});

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderMinHit(minSize);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderMinHit).minSize = minSize;
}

class _RenderMinHit extends RenderProxyBox {
  double minSize;

  _RenderMinHit(this.minSize);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (super.hitTest(result, position: position)) return true;
    final area = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: math.max(size.width, minSize),
      height: math.max(size.height, minSize),
    );
    if (!area.contains(position)) return false;
    // Hand the child the nearest point inside it. A box does not contain its
    // own right and bottom edges, so those stop a hair short of them.
    final inside = Offset(
      position.dx.clamp(0.0, math.max(0.0, size.width - 0.01)),
      position.dy.clamp(0.0, math.max(0.0, size.height - 0.01)),
    );
    return child?.hitTest(result, position: inside) ?? false;
  }
}
