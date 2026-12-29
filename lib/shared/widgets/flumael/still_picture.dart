import 'package:flutter/rendering.dart';

/// Draws on a layer of its own, which can be shown for a moment more once what
/// drew it is gone: nothing is built, laid out or read again for it, and it
/// can be neither pressed nor read out.
mixin StillPicture on RenderObject {
  @override
  bool get isRepaintBoundary => true;

  /// What the last frame shows of it; null where it is not on screen.
  OffsetLayer? get picture => switch (layer) {
    final OffsetLayer layer when layer.attached => layer,
    _ => null,
  };
}

extension PictureInWindow on OffsetLayer {
  /// Where the last frame had it, and what of it could be seen where something
  /// that scrolls cut it. Asked of the layers: what drew them may be out of the
  /// tree already.
  ({Offset place, Rect? seen}) get placeInWindow {
    final above = <ContainerLayer>[];
    // But the root, which only counts the pixels of the screen.
    for (var at = parent; at?.parent != null; at = at.parent) {
      above.add(at!);
    }
    final to = Matrix4.identity();
    Rect? seen;
    for (final (i, layer) in above.reversed.indexed) {
      if (layer case ClipRectLayer(:final clipRect?)) {
        final cut = MatrixUtils.transformRect(to, clipRect);
        seen = seen?.intersect(cut) ?? cut;
      }
      layer.applyTransform(
        i + 1 < above.length ? above[above.length - 2 - i] : this,
        to,
      );
    }
    return (place: MatrixUtils.transformPoint(to, offset), seen: seen);
  }
}
