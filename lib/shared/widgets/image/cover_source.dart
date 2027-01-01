import 'package:flumael/shared/widgets/flumael/still_picture.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A cover that another one can stand for: while [RenderCoverSource.hidden] it
/// keeps its place and is not painted.
class CoverSource extends SingleChildRenderObjectWidget {
  const CoverSource({super.key, required super.child});

  @override
  RenderCoverSource createRenderObject(BuildContext context) =>
      RenderCoverSource();
}

class RenderCoverSource extends RenderProxyBox {
  /// Who stands for covers now, asked as each is painted: a list that changed
  /// in this very frame has another one in the place of the one that is away.
  static bool Function(RenderCoverSource cover)? standIn;

  bool _hidden = false;
  bool get hidden => _hidden;
  set hidden(bool value) {
    if (value == _hidden || !attached) return;
    _hidden = value;
    markNeedsPaint();
  }

  /// Off its page it is no longer stood for.
  @override
  void detach() {
    _hidden = false;
    super.detach();
  }

  /// Where it stands in the window, once laid out.
  Rect? get place => attached && hasSize
      ? MatrixUtils.transformRect(getTransformTo(null), Offset.zero & size)
      : null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!(standIn?.call(this) ?? _hidden)) super.paint(context, offset);
  }
}

/// A cover cut by a frame, with something written over it ([CoverOver]): what
/// stands for it takes the frame's place, and all of the frame gives way.
class CoverFrame extends SingleChildRenderObjectWidget {
  /// Which part of the cover the frame shows.
  final Alignment alignment;
  final double corner;

  const CoverFrame({
    super.key,
    required this.alignment,
    required this.corner,
    required super.child,
  });

  @override
  RenderCoverFrame createRenderObject(BuildContext context) =>
      RenderCoverFrame(alignment, corner);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCoverFrame renderObject,
  ) => renderObject
    ..alignment = alignment
    ..corner = corner;
}

class RenderCoverFrame extends RenderCoverSource {
  RenderCoverFrame(this.alignment, this.corner);

  Alignment alignment;
  double corner;
  _RenderCoverOver? _over;

  /// What is over the cover, as it was last drawn: who shows it while the
  /// frame is hidden takes it, and the frame takes it back.
  OffsetLayer? get over => _over?.drawn;
}

/// What stands over the cover of a [CoverFrame], all of it.
class CoverOver extends SingleChildRenderObjectWidget {
  const CoverOver({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCoverOver();
}

class _RenderCoverOver extends RenderProxyBox with StillPicture {
  OffsetLayer? get drawn => layer as OffsetLayer?;

  RenderCoverFrame? _frame;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    RenderObject? at = parent;
    while (at != null && at is! RenderCoverFrame) {
      at = at.parent;
    }
    _frame = (at as RenderCoverFrame?)?.._over = this;
  }

  @override
  void detach() {
    if (_frame?._over == this) _frame!._over = null;
    _frame = null;
    super.detach();
  }
}
