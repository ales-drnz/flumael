import 'package:flumael/theme/flumael_motion.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A part of a page whose height changes with its content: it opens and
/// closes its space, and what is under it moves along.
///
/// What closes stays until its space is gone, cut by the lower edge as it
/// rises, and out of reach: fading, it takes no pointer, no focus and is not
/// read. Opened again on the way, it goes on from where it is. What stands
/// beside it and turns with it, an arrow, takes [time].
///
/// The app's one [AnimatedSize], for a content that stays and changes size.
/// With reduced motion there is none: a zero duration would restart the
/// animation inside its own layout, which throws.
class HeightFollow extends StatefulWidget {
  /// Null is no height at all.
  final Widget? child;

  const HeightFollow({super.key, required this.child});

  /// How long the space takes to open, or to close.
  static Duration time(BuildContext context, {required bool open}) =>
      FlumaelMotion.move(
        context,
        open ? FlumaelMotion.swapIn : FlumaelMotion.swapOut,
      );

  @override
  State<HeightFollow> createState() => _HeightFollowState();
}

class _HeightFollowState extends State<HeightFollow>
    with SingleTickerProviderStateMixin {
  static const _shut = AlwaysStoppedAnimation(0.0);
  static const _open = AlwaysStoppedAnimation(1.0);

  /// Made by the first change: most parts of a page never have one.
  AnimationController? _run;
  late Animation<double> _height = widget.child == null ? _shut : _open;
  late Animation<double> _opacity = _height;

  /// The child, or the last one while its space closes.
  late Widget? _content = widget.child;

  @override
  void didUpdateWidget(HeightFollow old) {
    super.didUpdateWidget(old);
    final open = widget.child != null;
    if (open) _content = widget.child;
    if (open == (old.child != null)) return;
    FlumaelMotion.reduced(context) ? _settle() : _turn(open);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (FlumaelMotion.reduced(context)) _settle();
  }

  /// Where it is going, at once.
  void _settle() {
    _run?.stop();
    _height = _opacity = widget.child == null ? _shut : _open;
    _content = widget.child;
  }

  void _turn(bool open) {
    final run = _run ??= AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status.isCompleted && widget.child == null) {
          setState(() => _content = null);
        }
      });
    final (height, opacity) = (_height.value, _opacity.value);
    final to = open ? 1.0 : 0.0;
    run.duration = open ? FlumaelMotion.swapIn : FlumaelMotion.swapOut;
    _height = Tween(
      begin: height,
      end: to,
    ).chain(CurveTween(curve: FlumaelMotion.curve)).animate(run);
    _opacity = Tween(begin: opacity, end: to)
        .chain(
          CurveTween(
            curve: open
                // What is still in sight comes back without waiting.
                ? Interval(
                    opacity > 0 ? 0 : 1 / 3,
                    1,
                    curve: FlumaelMotion.fadeCurve,
                  )
                : Interval(
                    0,
                    FlumaelMotion.micro.inMilliseconds /
                        FlumaelMotion.swapOut.inMilliseconds,
                    curve: FlumaelMotion.fadeCurve,
                  ),
          ),
        )
        .animate(run);
    run.forward(from: 0);
  }

  @override
  void dispose() {
    _run?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final leaving = widget.child == null;
    final content = _content;
    return _Fold(
      height: _height,
      opacity: _opacity,
      child: content == null
          ? null
          : IgnorePointer(
              ignoring: leaving,
              child: ExcludeFocus(
                excluding: leaving,
                child: ExcludeSemantics(
                  excluding: leaving,
                  child: FlumaelMotion.reduced(context)
                      ? content
                      : AnimatedSize(
                          duration: FlumaelMotion.swapIn,
                          curve: FlumaelMotion.curve,
                          alignment: Alignment.topCenter,
                          child: content,
                        ),
                ),
              ),
            ),
    );
  }
}

/// Its child from the top, as much of its height as [height] says, at
/// [opacity]. A step lays out and paints, and builds nothing.
class _Fold extends SingleChildRenderObjectWidget {
  final Animation<double> height;
  final Animation<double> opacity;

  const _Fold({required this.height, required this.opacity, super.child});

  @override
  _RenderFold createRenderObject(BuildContext context) =>
      _RenderFold(height, opacity);

  @override
  void updateRenderObject(BuildContext context, _RenderFold renderObject) =>
      renderObject.follow(height, opacity);
}

class _RenderFold extends RenderProxyBox {
  _RenderFold(this._height, this._opacity)
    : _share = _height.value,
      _shown = _opacity.value;

  Animation<double> _height;
  Animation<double> _opacity;

  /// Both as last heard.
  double _share;
  double _shown;

  final _fade = LayerHandle<OpacityLayer>();
  final _clip = LayerHandle<ClipRectLayer>();

  void follow(Animation<double> height, Animation<double> opacity) {
    if (height == _height && opacity == _opacity) return;
    if (attached) _height.removeListener(_step);
    _height = height;
    _opacity = opacity;
    if (attached) _height.addListener(_step);
    _step();
  }

  /// One controller moves both, so the height alone is listened to.
  void _step() {
    if (_height.value != _share) {
      _share = _height.value;
      markNeedsLayout();
    }
    if (_opacity.value != _shown) {
      final composited = alwaysNeedsCompositing;
      _shown = _opacity.value;
      if (alwaysNeedsCompositing != composited) {
        markNeedsCompositingBitsUpdate();
      }
      markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _height.addListener(_step);
    _step();
  }

  @override
  void detach() {
    _height.removeListener(_step);
    super.detach();
  }

  @override
  void dispose() {
    _fade.layer = null;
    _clip.layer = null;
    super.dispose();
  }

  Size _sizeFor(BoxConstraints constraints, Size? child) =>
      constraints.constrain(
        child == null
            ? Size(constraints.hasBoundedWidth ? constraints.maxWidth : 0, 0)
            : Size(child.width, child.height * _share),
      );

  @override
  void performLayout() {
    child?.layout(constraints, parentUsesSize: true);
    size = _sizeFor(constraints, child?.size);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _sizeFor(constraints, child?.getDryLayout(constraints));

  @override
  double computeMinIntrinsicHeight(double width) =>
      super.computeMinIntrinsicHeight(width) * _share;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      super.computeMaxIntrinsicHeight(width) * _share;

  @override
  bool get alwaysNeedsCompositing => child != null && _shown > 0 && _shown < 1;

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _share < 1 ? Offset.zero & size : null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null || _shown == 0 || size.isEmpty) {
      _fade.layer = null;
      _clip.layer = null;
      return;
    }
    if (_shown < 1) {
      _fade.layer = context.pushOpacity(
        offset,
        (_shown * 255).round(),
        _paintCut,
        oldLayer: _fade.layer,
      );
    } else {
      _fade.layer = null;
      _paintCut(context, offset);
    }
  }

  /// The child, cut by the lower edge.
  void _paintCut(PaintingContext context, Offset offset) {
    if (_share < 1) {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        super.paint,
        oldLayer: _clip.layer,
      );
    } else {
      _clip.layer = null;
      super.paint(context, offset);
    }
  }
}
