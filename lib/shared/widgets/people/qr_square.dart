import 'package:flumael/shared/utils/qr_code.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A text as a QR code, for another phone's camera: dark on light in the dark
/// theme too, or many cameras do not read it.
class QrSquare extends StatelessWidget {
  /// Null while it is not known yet.
  final String? text;

  /// What it is, to a screen reader.
  final String label;

  static const double side = 180;

  /// Light room round it that a camera needs, in the code's own squares.
  static const int _quiet = 4;

  const QrSquare({super.key, required this.text, required this.label});

  @override
  Widget build(BuildContext context) {
    final code = switch (text) {
      final text? => QrCode.of(text),
      null => null,
    };
    return Semantics(
      image: true,
      label: label,
      child: SizedBox.square(
        dimension: side,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: FlumaelTokens.qrLight,
            borderRadius: BorderRadius.circular(FlumaelShape.cover),
          ),
          child: code == null
              ? null
              : CustomPaint(painter: _QrPainter(code, _quiet)),
        ),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  final QrCode code;
  final int quiet;

  _QrPainter(this.code, this.quiet);

  @override
  void paint(Canvas canvas, Size size) {
    final square = size.width / (code.side + quiet * 2);
    final path = Path();
    for (var y = 0; y < code.side; y++) {
      for (var x = 0; x < code.side; x++) {
        if (!code.isDark(x, y)) continue;
        // One shape for the squares side by side: no light line between them.
        var end = x + 1;
        while (end < code.side && code.isDark(end, y)) {
          end++;
        }
        path.addRect(
          Rect.fromLTRB(
            (x + quiet) * square,
            (y + quiet) * square,
            (end + quiet) * square,
            (y + 1 + quiet) * square + 0.2,
          ),
        );
        x = end;
      }
    }
    canvas.drawPath(path, Paint()..color = FlumaelTokens.qrDark);
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.code != code;
}
