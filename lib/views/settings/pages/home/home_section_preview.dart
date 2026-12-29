import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/providers/home_settings_provider.dart';
import 'package:material_ui/material_ui.dart';

/// A section of Home drawn small, by the shape that tells it apart there:
/// the stage, tiles, people, cards.
class HomeSectionPreview extends StatelessWidget {
  final HomeSection section;

  const HomeSectionPreview(this.section, {super.key});

  static const Size size = Size(72, 48);

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return ExcludeSemantics(
      child: Container(
        width: size.width,
        height: size.height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: FillLevel.control(context),
          borderRadius: BorderRadius.circular(FlumaelShape.m),
        ),
        child: CustomPaint(
          painter: _PreviewPainter(section, t.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// Drawn on [HomeSectionPreview.size], 8 from its edges; what scrolls goes
/// past the right one.
class _PreviewPainter extends CustomPainter {
  final HomeSection section;
  final Color ink;

  const _PreviewPainter(this.section, this.ink);

  static const double _pad = 8;

  @override
  void paint(Canvas canvas, Size size) {
    final strong = Paint()..color = ink.withValues(alpha: 0.8);
    final quiet = Paint()..color = ink.withValues(alpha: 0.4);
    void box(double x, double y, double w, double h, double r, [Paint? p]) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          p ?? strong,
        );
    void circle(double x, double y, double side) =>
        box(x, y, side, side, side / 2);
    void line(double x, double y, double w) => box(x, y, w, 3, 1.5, quiet);

    switch (section) {
      // Tiles: a cover and a name, two by two.
      case HomeSection.shortcuts:
        for (final x in [_pad, 38.0]) {
          for (final y in [_pad, 26.0]) {
            box(x, y, 26, 14, 4, quiet);
            box(x + 3, y + 3, 8, 8, 2);
          }
        }
      // People, with their names.
      case HomeSection.friends:
        for (final x in [_pad, 28.0, 48.0]) {
          circle(x, 11, 16);
          line(x + 2, 33, 12);
        }
      // One open, the others strips beside it.
      case HomeSection.forYou:
        box(_pad, _pad, 32, 32, 7, quiet);
        box(21, 12, 15, 24, 4);
        for (final x in [43.0, 51.0, 59.0]) {
          box(x, _pad, 5, 32, 2.5);
        }
      // Someone, and what goes with them.
      case HomeSection.because:
        box(_pad, _pad, 18, 32, 6, quiet);
        circle(12, 12, 10);
        box(29, _pad, 35, 32, 6, quiet);
        box(33, 16, 12, 16, 3);
        box(48, 16, 12, 16, 3);
      // Cards, going past the edge.
      case HomeSection.recentlyAdded:
        for (final x in [_pad, 33.0, 58.0]) {
          box(x, _pad, 22, 32, 6, quiet);
          box(x + 3, 11, 16, 16, 3);
        }
      // Numbered rows, the first the longest.
      case HomeSection.mostPlayed:
        for (final (i, w) in [44.0, 34.0, 24.0].indexed) {
          final y = 9.0 + i * 12;
          box(_pad, y, 6, 6, 2);
          box(20, y, w, 6, 3, quiet);
        }
      // Round covers.
      case HomeSection.artists:
        for (final x in [_pad, 38.0, 68.0]) {
          circle(x, 11, 26);
        }
      // Wide tiles with a cover in their corner.
      case HomeSection.genres:
        for (final x in [_pad, 38.0]) {
          box(x, _pad, 26, 32, 6, quiet);
          line(x + 4, 13, 12);
          box(x + 12, 26, 10, 10, 3);
        }
    }
  }

  @override
  bool shouldRepaint(_PreviewPainter old) =>
      old.section != section || old.ink != ink;
}
