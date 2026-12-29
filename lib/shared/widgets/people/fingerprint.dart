import 'dart:math' as math;

import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/theme/person_colors.dart';
import 'package:material_ui/material_ui.dart';

/// The symbols with whose they are above and what to do with them
/// under.
class FingerprintNote extends StatelessWidget {
  final String title;
  final List<int> publicKey;
  final String help;

  const FingerprintNote({
    super.key,
    required this.title,
    required this.publicKey,
    required this.help,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TitleText(title, role: TitleRole.group),
        const SizedBox(height: FlumaelTokens.controlGap),
        FingerprintSymbols(
          publicKey: publicKey,
          size: 48,
          gap: FlumaelTokens.controlGap,
        ),
        const SizedBox(height: FlumaelTokens.controlGap),
        Text(help, style: FlumaelTokens.meta(color: t.inkMuted, height: 1.35)),
      ],
    );
  }
}

/// The symbols of a device's fingerprint ([roomFingerprint]), four to a line,
/// the same wherever they are compared.
class FingerprintSymbols extends StatelessWidget {
  final List<int> publicKey;
  final double size;

  /// The gap between the symbols: the row is as wide as them, wherever it
  /// stands (a stretching column included).
  final double gap;

  const FingerprintSymbols({
    super.key,
    required this.publicKey,
    required this.size,
    this.gap = FlumaelTokens.inlineGap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final symbols = roomFingerprint(publicKey);
    String name(FingerprintSymbol s) => l10n.fingerprintSymbol(
      _colorName(l10n, s.color),
      _shapeName(l10n, s.shape),
    );
    Widget line(List<FingerprintSymbol> symbols) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: gap,
      children: [
        for (final s in symbols)
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: personColor(s.color),
              borderRadius: BorderRadius.circular(size * 0.28),
            ),
            child: CustomPaint(painter: _ShapePainter(s.shape)),
          ),
      ],
    );
    return Semantics(
      label: symbols.map(name).join(', '),
      child: ExcludeSemantics(
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: 1,
          heightFactor: 1,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: gap,
            children: [
              for (var i = 0; i < symbols.length; i += 4)
                line(symbols.sublist(i, i + 4)),
            ],
          ),
        ),
      ),
    );
  }

  static String _shapeName(AppLocalizations l10n, FingerprintShape s) =>
      switch (s) {
        FingerprintShape.triangle => l10n.roomShapeTriangle,
        FingerprintShape.circle => l10n.roomShapeCircle,
        FingerprintShape.wave => l10n.roomShapeWave,
        FingerprintShape.star => l10n.roomShapeStar,
        FingerprintShape.square => l10n.roomShapeSquare,
        FingerprintShape.diamond => l10n.roomShapeDiamond,
        FingerprintShape.plus => l10n.roomShapePlus,
        FingerprintShape.moon => l10n.roomShapeMoon,
      };

  static String _colorName(AppLocalizations l10n, int c) => switch (c % 5) {
    0 => l10n.roomColorYellow,
    1 => l10n.roomColorGreen,
    2 => l10n.roomColorPurple,
    3 => l10n.roomColorPink,
    _ => l10n.roomColorBlue,
  };
}

class _ShapePainter extends CustomPainter {
  final FingerprintShape shape;
  _ShapePainter(this.shape);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final r = s * 0.27;
    final p = Paint()
      ..color = onPerson
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2, s * 0.06)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final path = Path();
    switch (shape) {
      case FingerprintShape.triangle:
        path
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r * 1.05, c.dy + r * 0.8)
          ..lineTo(c.dx - r * 1.05, c.dy + r * 0.8)
          ..close();
      case FingerprintShape.circle:
        path.addOval(Rect.fromCircle(center: c, radius: r));
      case FingerprintShape.wave:
        path.moveTo(c.dx - r * 1.2, c.dy);
        path.cubicTo(
          c.dx - r * 0.6,
          c.dy - r * 1.1,
          c.dx - r * 0.1,
          c.dy - r * 1.1,
          c.dx,
          c.dy,
        );
        path.cubicTo(
          c.dx + r * 0.1,
          c.dy + r * 1.1,
          c.dx + r * 0.6,
          c.dy + r * 1.1,
          c.dx + r * 1.2,
          c.dy,
        );
      case FingerprintShape.star:
        for (var i = 0; i < 10; i++) {
          final a = -math.pi / 2 + i * math.pi / 5;
          final rr = i.isEven ? r * 1.1 : r * 0.48;
          final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
          i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
        }
        path.close();
      case FingerprintShape.square:
        path.addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCircle(center: c, radius: r * 0.85),
            Radius.circular(r * 0.2),
          ),
        );
      case FingerprintShape.diamond:
        path
          ..moveTo(c.dx, c.dy - r * 1.1)
          ..lineTo(c.dx + r * 0.85, c.dy)
          ..lineTo(c.dx, c.dy + r * 1.1)
          ..lineTo(c.dx - r * 0.85, c.dy)
          ..close();
      case FingerprintShape.plus:
        path
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx, c.dy + r)
          ..moveTo(c.dx - r, c.dy)
          ..lineTo(c.dx + r, c.dy);
      case FingerprintShape.moon:
        final outer = Path()..addOval(Rect.fromCircle(center: c, radius: r));
        final inner = Path()
          ..addOval(
            Rect.fromCircle(center: c + Offset(r * 0.55, -r * 0.3), radius: r),
          );
        path.addPath(
          Path.combine(PathOperation.difference, outer, inner),
          Offset.zero,
        );
    }
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_ShapePainter old) => old.shape != shape;
}
