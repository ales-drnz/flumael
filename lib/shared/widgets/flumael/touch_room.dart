import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Takes the touches that fall just over and under [child], and [beside] it, as
/// if they were on its edge: a control 40 tall is felt from 48. Nothing is drawn or laid out
/// for it. The room must be there: what holds it has to be that much larger.
class TouchRoom extends SingleChildRenderObjectWidget {
  final double above;
  final double under;
  final double beside;

  const TouchRoom({
    super.key,
    this.above = 4,
    this.under = 4,
    this.beside = 0,
    required Widget super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTouchRoom(above, under, beside);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderTouchRoom)
    ..above = above
    ..under = under
    ..beside = beside;
}

class _RenderTouchRoom extends RenderProxyBox {
  double above;
  double under;
  double beside;

  _RenderTouchRoom(this.above, this.under, this.beside);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (size.isEmpty || size.contains(position)) {
      return super.hitTest(result, position: position);
    }
    if (position.dx < -beside ||
        position.dx >= size.width + beside ||
        position.dy < -above ||
        position.dy >= size.height + under) {
      return false;
    }
    final edge = Offset(
      position.dx.clamp(0, size.width - 0.01),
      position.dy.clamp(0, size.height - 0.01),
    );
    return _asIfAt(result, this, position, edge, super.hitTest);
  }
}

/// A row whose whole end, [room] wide, is of the [RowEnd] in it: who misses
/// the ⋯ by little must not press the row. It is felt there, not drawn there.
class RowEndRoom extends SingleChildRenderObjectWidget {
  static const double room = 48;

  const RowEndRoom({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRowEndRoom(Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderRowEndRoom).direction = Directionality.of(
    context,
  );
}

/// The control that has the end of its [RowEndRoom].
class RowEnd extends SingleChildRenderObjectWidget {
  const RowEnd({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderRowEnd();
}

class _RenderRowEndRoom extends RenderProxyBox {
  TextDirection direction;
  _RenderRowEnd? end;

  _RenderRowEndRoom(this.direction);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final end = this.end;
    final from = direction == TextDirection.ltr
        ? size.width - position.dx
        : position.dx;
    if (end == null ||
        !size.contains(position) ||
        from > RowEndRoom.room ||
        end.size.isEmpty ||
        _reaches(end, position)) {
      return super.hitTest(result, position: position);
    }
    // First the control, or the row under it would have the tap; the row
    // still knows that the pointer is on it.
    final middle = end.size.center(Offset.zero);
    _asIfAt(
      result,
      end,
      position,
      middle,
      (result, {required position}) => end.hitTest(result, position: position),
    );
    super.hitTest(result, position: position);
    return true;
  }

  /// Whether it is on the control as it is.
  bool _reaches(_RenderRowEnd end, Offset position) {
    final probe = BoxHitTestResult();
    super.hitTest(probe, position: position);
    return probe.path.any((e) => e.target == end);
  }
}

class _RenderRowEnd extends RenderProxyBox {
  _RenderRowEndRoom? _room;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (RenderObject? up = parent; up != null; up = up.parent) {
      if (up is _RenderRowEndRoom) {
        _room = up..end = this;
        break;
      }
    }
  }

  @override
  void detach() {
    if (_room?.end == this) _room!.end = null;
    _room = null;
    super.detach();
  }

  /// On all of it, or a finger between its glyph and its edge would not
  /// reach it.
  @override
  bool hitTestSelf(Offset position) => true;
}

/// Tests [box] at [at] for a pointer at [position], and keeps its events
/// there: what is measured inside follows the pointer from that point.
bool _asIfAt(
  BoxHitTestResult result,
  RenderBox box,
  Offset position,
  Offset at,
  bool Function(BoxHitTestResult result, {required Offset position}) test,
) => result.addWithRawTransform(
  transform: Matrix4.translationValues(
    at.dx - position.dx,
    at.dy - position.dy,
    0,
  ),
  position: position,
  hitTest: (result, _) => test(result, position: at),
);
