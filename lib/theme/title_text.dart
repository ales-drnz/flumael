import 'dart:math' as math;

import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The levels of a title.
enum TitleRole {
  /// What a page is about: an album, an artist, a server.
  entity(57, 28, FontWeight.w700, 1.1),

  /// A page's name, and the names of its sections (`SectionTabs`).
  page(45, 36, FontWeight.w700, 1.16),

  /// A sheet's title, the playing track, an empty page.
  headline(24, 24, FontWeight.w600, 32 / 24),

  /// A section of a page.
  section(22, 22, FontWeight.w600, 28 / 22),

  /// A group inside a section, a figure in a list.
  group(16, 16, FontWeight.w600, 24 / 16);

  final double wide;
  final double narrow;
  final FontWeight weight;
  final double height;
  const TitleRole(this.wide, this.narrow, this.weight, this.height);

  double sizeFor(BuildContext context) => context.isWide ? wide : narrow;

  TextStyle style(BuildContext context, {Color? color, double? size}) =>
      FlumaelTokens.text(
        size ?? sizeFor(context),
        color: color ?? FlumaelTokens.of(context).ink,
        weight: weight,
        height: height,
      );

  /// Large titles follow the text size only so far: 64 pt at 2× is a word
  /// per line.
  TextScaler scalerOf(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return switch (this) {
      page => scaler.clamp(maxScaleFactor: 1.15),
      entity || headline || section => scaler.clamp(maxScaleFactor: 1.3),
      group => scaler,
    };
  }
}

/// A title at one of the [TitleRole]s.
class TitleText extends StatelessWidget {
  final String text;
  final TitleRole role;
  final Color? color;
  final int? maxLines;
  final TextAlign? textAlign;

  /// Smaller where a word would not fit on its line: a name is never broken
  /// inside a word. It asks how wide it may be, so never in an intrinsic
  /// layout.
  final bool wholeWords;

  const TitleText(
    this.text, {
    super.key,
    required this.role,
    this.color,
    this.maxLines,
    this.textAlign,
    this.wholeWords = false,
  });

  /// How wide [text] is on one line, or its widest line.
  static double widthOf(
    BuildContext context,
    String text,
    TextStyle style, {
    TextScaler? scaler,
  }) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: scaler ?? MediaQuery.textScalerOf(context),
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// How much of its size leaves the longest word of [text] whole in [width].
  static double partOf(
    BuildContext context,
    String text, {
    required double width,
    required TextStyle Function(double part) styleOf,
    TextScaler? scaler,
  }) {
    // Each word on a line of its own: the widest is the painter's width.
    final words = text.trim().split(RegExp(r'\s+')).join('\n');
    var part = 1.0;
    // Measured again at each size: the letters' spacing follows it too.
    while (part > 0.4) {
      final widest = widthOf(context, words, styleOf(part), scaler: scaler);
      if (widest <= width) break;
      part *= math.min(0.98, width / widest);
    }
    return math.max(part, 0.4);
  }

  @override
  Widget build(BuildContext context) => wholeWords
      ? LayoutBuilder(
          builder: (context, c) => _text(
            context,
            partOf(
              context,
              text,
              width: c.maxWidth,
              scaler: role.scalerOf(context),
              styleOf: (part) =>
                  role.style(context, size: role.sizeFor(context) * part),
            ),
          ),
        )
      : _text(context, 1);

  Widget _text(BuildContext context, double part) => Text(
    text,
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    textAlign: textAlign,
    textScaler: role.scalerOf(context),
    style: role.style(
      context,
      color: color,
      size: role.sizeFor(context) * part,
    ),
  );
}
