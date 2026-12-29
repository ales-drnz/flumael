import 'package:flutter/widgets.dart';

/// Fills [shape]. Impeller cuts a notch in each side of one whose corners are
/// not alike when a corner is taller than half of it, as at the ends of a list
/// with low rows: those are drawn as a path of its own arcs.
void drawRounded(Canvas canvas, RRect shape, Paint paint) {
  final corners = [
    shape.tlRadius,
    shape.trRadius,
    shape.brRadius,
    shape.blRadius,
  ];
  final alike = corners.every((c) => c == corners.first);
  final half = shape.outerRect.shortestSide / 2;
  if (alike || corners.every((c) => c.x <= half && c.y <= half)) {
    canvas.drawRRect(shape, paint);
    return;
  }
  final r = shape.outerRect;
  final [tl, tr, br, bl] = corners;
  canvas.drawPath(
    Path()
      ..moveTo(r.left, r.top + tl.y)
      ..arcToPoint(Offset(r.left + tl.x, r.top), radius: tl)
      ..lineTo(r.right - tr.x, r.top)
      ..arcToPoint(Offset(r.right, r.top + tr.y), radius: tr)
      ..lineTo(r.right, r.bottom - br.y)
      ..arcToPoint(Offset(r.right - br.x, r.bottom), radius: br)
      ..lineTo(r.left + bl.x, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - bl.y), radius: bl)
      ..close(),
    paint,
  );
}

/// A rounded rectangle filled by [drawRounded].
class RoundedBorder extends RoundedRectangleBorder {
  const RoundedBorder({super.side, super.borderRadius});

  @override
  bool get preferPaintInterior => true;

  @override
  void paintInterior(
    Canvas canvas,
    Rect rect,
    Paint paint, {
    TextDirection? textDirection,
  }) => drawRounded(
    canvas,
    borderRadius.resolve(textDirection).toRRect(rect).scaleRadii(),
    paint,
  );

  @override
  RoundedBorder copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
  }) => RoundedBorder(
    side: side ?? this.side,
    borderRadius: borderRadius ?? this.borderRadius,
  );
}
