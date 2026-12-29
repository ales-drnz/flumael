import 'package:flumael/shared/widgets/flumael/still_picture.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A small panel opening over the page (a menu, a popover): it fades in and
/// springs open out of the corner it hangs from, or of the point that opened
/// it. It answers from its first frame. Closed, it is gone at once, and what
/// was asked of it starts: only its picture goes on for a moment, drawing in
/// towards that same point ([_Exit]). Under reduce motion it only fades.
class PanelArrival extends StatefulWidget {
  /// Where it was opened from, in the window: the panel's point nearest to
  /// it stays still, whichever side of it the panel found room on.
  final Offset? from;
  final Widget child;

  const PanelArrival({super.key, this.from, required this.child});

  @override
  State<PanelArrival> createState() => _PanelArrivalState();
}

class _PanelArrivalState extends State<PanelArrival>
    with TickerProviderStateMixin {
  late final AnimationController _arrival = AnimationController(
    vsync: this,
    duration: FlumaelMotion.micro,
  )..forward();
  late final CurvedAnimation _curved = CurvedAnimation(
    parent: _arrival,
    curve: FlumaelMotion.curve,
  );
  late final AnimationController _scale = AnimationController.unbounded(
    vsync: this,
    value: _from,
  )..animateWith(ArrivingSpring(FlumaelSprings.spatial, from: _from));

  static const double _from = 0.8;

  final _Exit _exit = _Exit();

  @override
  void initState() {
    super.initState();
    // It has to be there before the panel goes, over all there is.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _exit.wait(context);
    });
  }

  /// The panel is taken away while the frame is built, and the same frame has
  /// its picture.
  @override
  void deactivate() {
    _exit.go(widget.from);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _exit.stay();
  }

  /// Known once the panel has its place: on its first frame, when nothing of
  /// it shows yet, it is the corner it hangs from.
  Alignment get _still {
    final from = widget.from;
    final box = context.findRenderObject();
    if (from == null || box is! RenderBox || !box.hasSize || box.size.isEmpty) {
      return Alignment.topLeft;
    }
    return _nearest(box.globalToLocal(from), box.size);
  }

  @override
  void dispose() {
    _exit.end();
    _curved.dispose();
    _arrival.dispose();
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Panel(
    exit: _exit,
    child: FadeTransition(
      opacity: _curved,
      alwaysIncludeSemantics: true,
      child: FlumaelMotion.reduced(context)
          ? widget.child
          : AnimatedBuilder(
              animation: _scale,
              builder: (_, child) => Transform.scale(
                scale: _scale.value,
                alignment: _still,
                child: child,
              ),
              child: widget.child,
            ),
    ),
  );
}

/// The point of a panel nearest to [at], which is the one it grows out of.
Alignment _nearest(Offset at, Size size) {
  double along(double v, double length) => (v / length).clamp(0, 1) * 2 - 1;
  return Alignment(along(at.dx, size.width), along(at.dy, size.height));
}

/// How a panel goes: its picture, over the window, for as long as it takes to
/// fade.
class _Exit {
  OverlayEntry? _entry;
  _LeavingState? _leaving;
  _RenderPanel? _panel;

  void wait(BuildContext context) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    overlay.insert(_entry = OverlayEntry(builder: (_) => _Leaving(exit: this)));
  }

  void go(Offset? from) {
    final panel = _panel;
    final picture = panel?.picture;
    if (panel == null || picture == null) return;
    _leaving?._go(picture, picture.placeInWindow, panel.last, from);
  }

  /// It was only moved elsewhere in the tree.
  void stay() => _leaving?._stop();

  /// The panel is gone: so is this, once nothing shows any more.
  void end() {
    if (_leaving?._run.isAnimating ?? false) return;
    _entry
      ?..remove()
      ..dispose();
    _entry = null;
  }
}

class _Panel extends SingleChildRenderObjectWidget {
  final _Exit exit;

  const _Panel({required this.exit, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      exit._panel = _RenderPanel();
}

class _RenderPanel extends RenderProxyBox with StillPicture {
  /// Its size, also once it is out of the tree.
  Size last = Size.zero;

  @override
  void performLayout() {
    super.performLayout();
    last = size;
  }
}

class _Leaving extends StatefulWidget {
  final _Exit exit;

  const _Leaving({required this.exit});

  @override
  State<_Leaving> createState() => _LeavingState();
}

class _LeavingState extends State<_Leaving>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run =
      AnimationController(vsync: this, duration: FlumaelMotion.panelOut)
        ..addStatusListener((status) {
          if (!status.isCompleted) return;
          _stop();
          widget.exit.end();
        });

  final LayerHandle<OffsetLayer> _picture = LayerHandle();
  Offset _place = Offset.zero;
  Rect? _seen;
  Offset _still = Offset.zero;

  @override
  void initState() {
    super.initState();
    widget.exit._leaving = this;
  }

  void _go(
    OffsetLayer picture,
    ({Offset place, Rect? seen}) at,
    Size size,
    Offset? from,
  ) {
    _picture.layer = picture;
    _place = at.place;
    _seen = at.seen;
    _still =
        at.place +
        (from == null || size.isEmpty
                ? Alignment.topLeft
                : _nearest(from - at.place, size))
            .alongSize(size);
    _run.forward(from: 0);
  }

  void _stop() {
    _picture.layer = null;
    _run.stop();
  }

  @override
  void dispose() {
    widget.exit._leaving = null;
    _picture.layer = null;
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _LeavingPicture(state: this, reduced: FlumaelMotion.reduced(context));
}

class _LeavingPicture extends LeafRenderObjectWidget {
  final _LeavingState state;
  final bool reduced;

  const _LeavingPicture({required this.state, required this.reduced});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLeaving(state, reduced);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderLeaving).reduced = reduced;
}

class _RenderLeaving extends RenderBox {
  _RenderLeaving(this.state, this.reduced);

  final _LeavingState state;
  bool reduced;

  /// How small it gets.
  static const double _to = 0.96;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    state._run.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    state._run.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final picture = state._picture.layer;
    if (picture == null) return;
    final t = state._run.value;
    final scale = reduced ? 1.0 : 1 + (_to - 1) * t;
    final still = state._still;
    void draw(PaintingContext context, Offset _) => context.pushOpacity(
      Offset.zero,
      (255 * (1 - t * t)).round(),
      (context, _) => context.pushTransform(
        true,
        Offset.zero,
        Matrix4.translationValues(still.dx, still.dy, 0)
          ..scaleByDouble(scale, scale, 1, 1)
          ..translateByDouble(-still.dx, -still.dy, 0, 1),
        (context, _) {
          picture.offset = state._place;
          context.addLayer(picture);
        },
      ),
    );
    final seen = state._seen;
    seen == null
        ? draw(context, Offset.zero)
        : context.pushClipRect(true, Offset.zero, seen, draw);
  }
}
