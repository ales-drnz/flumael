import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

enum SliverBeneathSlot { beneath, child }

/// [child], with [beneath] painted under it as far as it goes: two slivers in
/// one place, while one takes the other's.
class SliverBeneath
    extends
        SlottedMultiChildRenderObjectWidget<SliverBeneathSlot, RenderSliver> {
  final Widget? beneath;
  final Widget child;

  const SliverBeneath({super.key, this.beneath, required this.child});

  @override
  Iterable<SliverBeneathSlot> get slots => SliverBeneathSlot.values;

  @override
  Widget? childForSlot(SliverBeneathSlot slot) => switch (slot) {
    SliverBeneathSlot.beneath => beneath,
    SliverBeneathSlot.child => child,
  };

  @override
  RenderSliverBeneath createRenderObject(BuildContext context) =>
      RenderSliverBeneath();
}

class RenderSliverBeneath extends RenderSliver
    with SlottedContainerRenderObjectMixin<SliverBeneathSlot, RenderSliver> {
  RenderSliver? get _beneath => childForSlot(SliverBeneathSlot.beneath);
  RenderSliver get _child => childForSlot(SliverBeneathSlot.child)!;

  @override
  void performLayout() {
    _child.layout(constraints, parentUsesSize: true);
    geometry = _child.geometry;
    _beneath?.layout(constraints, parentUsesSize: true);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!geometry!.visible) return;
    if (_beneath case final beneath? when beneath.geometry!.visible) {
      final paintExtent = geometry!.paintExtent;
      context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & Size(constraints.crossAxisExtent, paintExtent),
        (context, offset) => context.paintChild(beneath, offset),
      );
    }
    context.paintChild(_child, offset);
  }

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) => _child.hitTest(
    result,
    mainAxisPosition: mainAxisPosition,
    crossAxisPosition: crossAxisPosition,
  );

  @override
  double childMainAxisPosition(RenderObject child) => 0;

  @override
  double childScrollOffset(RenderObject child) => 0;

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {}

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) =>
      visitor(_child);
}
