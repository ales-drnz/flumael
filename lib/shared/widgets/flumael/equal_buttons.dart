import 'dart:math' as math;

import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Buttons that stand together, all as wide as the widest: side by side at
/// the end of the line (or, with [start], at its beginning, or in its
/// [middle]), and one over the other, as wide as the line, where that does not
/// fit. Stacked at the end of the line the last one, which is the answer, is on
/// top; else the first.
class EqualButtons extends MultiChildRenderObjectWidget {
  final bool start;
  final bool middle;

  /// Off, they share the line and their words are cut instead.
  final bool stacks;

  const EqualButtons({
    super.key,
    this.start = false,
    this.middle = false,
    this.stacks = true,
    required super.children,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEqualButtons(start, middle, stacks);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderEqualButtons)
    ..start = start
    ..middle = middle
    ..stacks = stacks;
}

class _Slot extends ContainerBoxParentData<RenderBox> {}

class _RenderEqualButtons extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Slot>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Slot> {
  static const double _gap = FlumaelTokens.inlineGap;

  bool _start;

  bool _middle;

  bool _stacks;

  _RenderEqualButtons(this._start, this._middle, this._stacks);

  set middle(bool value) {
    if (value == _middle) return;
    _middle = value;
    markNeedsLayout();
  }

  set stacks(bool value) {
    if (value == _stacks) return;
    _stacks = value;
    markNeedsLayout();
  }

  set start(bool value) {
    if (value == _start) return;
    _start = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Slot) child.parentData = _Slot();
  }

  double get _widest => getChildrenAsList().fold(
    0,
    (w, c) => math.max(w, c.getMaxIntrinsicWidth(double.infinity)),
  );

  double _line(double each) => childCount * each + (childCount - 1) * _gap;

  /// The size of it all, each child's place told to [put].
  Size _arrange(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) measure, [
    void Function(RenderBox child, Offset at)? put,
  ]) {
    final children = getChildrenAsList();
    if (children.isEmpty) return constraints.smallest;
    final room = constraints.maxWidth;
    final share = (room - (childCount - 1) * _gap) / childCount;
    final each = _stacks ? _widest : math.min(_widest, share);
    final line = _line(each);
    if (!_stacks || line <= room) {
      final width = room.isFinite ? room : line;
      final sizes = [
        for (final c in children)
          measure(c, BoxConstraints(minWidth: each, maxWidth: each)),
      ];
      final height = sizes.fold(0.0, (h, s) => math.max(h, s.height));
      var x = _start
          ? 0.0
          : _middle
          ? (width - line) / 2
          : width - line;
      for (final (i, c) in children.indexed) {
        put?.call(c, Offset(x, (height - sizes[i].height) / 2));
        x += each + _gap;
      }
      return constraints.constrain(Size(width, height));
    }
    var y = 0.0;
    for (final c in _start || _middle ? children : children.reversed) {
      if (y > 0) y += _gap;
      final size = measure(c, BoxConstraints(minWidth: room, maxWidth: room));
      put?.call(c, Offset(0, y));
      y += size.height;
    }
    return constraints.constrain(Size(room, y));
  }

  @override
  void performLayout() {
    size = _arrange(
      constraints,
      (child, c) => (child..layout(c, parentUsesSize: true)).size,
      (child, at) => (child.parentData! as _Slot).offset = at,
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _arrange(constraints, (child, c) => child.getDryLayout(c));

  @override
  double computeMinIntrinsicWidth(double height) => _widest;

  @override
  double computeMaxIntrinsicWidth(double height) => _line(_widest);

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
