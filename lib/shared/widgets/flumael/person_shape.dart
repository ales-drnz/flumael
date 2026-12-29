import 'package:flumael/theme/flumael_spring.dart';
import 'package:material_ui/material_ui.dart';

/// A person's picture: a circle, and a petal while they are [listening] now.
/// The petal says only that; nothing else in the app has its shape.
///
/// [rim] is a border in the colour of what it stands on, for a person over a
/// cover or over another person.
class PersonShape extends StatelessWidget {
  final bool listening;
  final double size;
  final Color? rim;
  final double rimWidth;
  final Widget child;

  const PersonShape({
    super.key,
    required this.listening,
    required this.size,
    this.rim,
    this.rimWidth = 4,
    required this.child,
  });

  static final _circle = MaterialShapeBorder(shape: MaterialShapes.circle);
  static final _petal = MaterialShapeBorder(shape: MaterialShapes.cookie9Sided);

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: SpringTo.number(
      value: listening ? 1 : 0,
      spring: FlumaelSprings.spatial,
      builder: (context, v, child) => CustomPaint(
        painter: rim == null ? null : _RimPainter(rim!, rimWidth, v),
        child: ClipPath(clipper: _PetalClip(v), child: child),
      ),
      child: child,
    ),
  );

  /// The outline in [rect], [v] of the way from a circle to a petal.
  static Path outline(Rect rect, double v) =>
      ShapeBorder.lerp(_circle, _petal, v.clamp(0.0, 1.0))!.getOuterPath(rect);
}

class _PetalClip extends CustomClipper<Path> {
  final double v;

  const _PetalClip(this.v);

  @override
  Path getClip(Size size) => PersonShape.outline(Offset.zero & size, v);

  @override
  bool shouldReclip(_PetalClip old) => old.v != v;
}

class _RimPainter extends CustomPainter {
  final Color color;
  final double width;
  final double v;

  const _RimPainter(this.color, this.width, this.v);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    PersonShape.outline((Offset.zero & size).inflate(width), v),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.color != color || old.width != width || old.v != v;
}
