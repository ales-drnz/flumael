import 'package:flumael/shared/widgets/icons/flumael_logo_paths.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Flumael's icon as this platform shows it, drawn: on a rounded square on
/// iOS and macOS, on a circle elsewhere; a dark note on white, a white one on
/// slate in the dark theme. The shapes are `tool/app_icon/make.py`'s, the same
/// the platforms' icons are made of.
class FlumaelLogo extends StatelessWidget {
  final double size;

  /// The picture on Discord, on a square of its own.
  final bool _onDiscord;

  const FlumaelLogo({super.key, required this.size}) : _onDiscord = false;
  const FlumaelLogo.onDiscord({super.key, required this.size})
    : _onDiscord = true;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _LogoPainter(
          look: t.isDark ? flumaelIconDark : flumaelIconLight,
          corner: switch (defaultTargetPlatform) {
            // That of a cover as wide, beside which it stands in the settings.
            _ when _onDiscord => artworkBorderRadius(size) / size,
            TargetPlatform.iOS || TargetPlatform.macOS => 0.225,
            _ => 0.5,
          },
        ),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  final ({Color ground, Color note, Color ring}) look;

  /// The corners' radius, of the side: 0.5 is a circle.
  final double corner;

  const _LogoPainter({required this.look, required this.corner});

  static final Path _ring = _parse(logoRing);
  static final Path _note = _parse(logoNote);

  /// The paths use absolute M, C, L and Z only.
  static Path _parse(String d) {
    final path = Path();
    for (final m in RegExp('([MCLZ])([^MCLZ]*)').allMatches(d)) {
      final n = [
        for (final s in m[2]!.trim().split(RegExp('[ ,]+')))
          if (s.isNotEmpty) double.parse(s),
      ];
      switch (m[1]) {
        case 'M':
          path.moveTo(n[0], n[1]);
        case 'L':
          path.lineTo(n[0], n[1]);
        case 'C':
          for (var i = 0; i < n.length; i += 6) {
            path.cubicTo(
              n[i],
              n[i + 1],
              n[i + 2],
              n[i + 3],
              n[i + 4],
              n[i + 5],
            );
          }
        case 'Z':
          path.close();
      }
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width * corner),
    );
    canvas.drawRRect(shape, Paint()..color = look.ground);
    final scale = size.width / 1024 * logoScale;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale)
      ..translate(-logoCentre.dx, -logoCentre.dy)
      ..drawPath(_ring, Paint()..color = look.ring)
      ..drawPath(_note, Paint()..color = look.note);
  }

  @override
  bool shouldRepaint(_LogoPainter old) =>
      old.look != look || old.corner != corner;
}
