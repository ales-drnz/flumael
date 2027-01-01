import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/glyph_swap.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Material's button sizes: S beside text, M in sheets and rows, L the one
/// action of a page, XL a screen that is one action.
enum ControlSize {
  s(FlumaelTokens.controlS, 12, 20, 4, FlumaelShape.s, FlumaelShape.m),
  m(FlumaelTokens.controlM, 16, 20, 8, FlumaelShape.s, FlumaelShape.m),
  l(FlumaelTokens.controlXL, 24, 24, 8, FlumaelShape.m, FlumaelShape.l),
  xl(96, 48, 32, 12, FlumaelShape.l, FlumaelShape.xl);

  final double height;
  final double padding;
  final double iconSize;
  final double gap;

  /// The corners while held, and while on.
  final double pressed;
  final double squared;

  const ControlSize(
    this.height,
    this.padding,
    this.iconSize,
    this.gap,
    this.pressed,
    this.squared,
  );

  ControlShape get pressedShape => ControlShape.rounded(pressed);
  ControlShape get onShape => ControlShape.rounded(squared);

  /// The size an icon button of [height] behaves like.
  static ControlSize near(double height) => switch (height) {
    < 40 => s,
    < 56 => m,
    < 64 => l,
    _ => xl,
  };

  TextStyle label(Color color) => switch (this) {
    ControlSize.s || ControlSize.m => FlumaelTokens.labelM(color: color),
    ControlSize.l => FlumaelTokens.labelL(color: color),
    ControlSize.xl => FlumaelTokens.text(
      24,
      color: color,
      weight: FontWeight.w600,
      height: 32 / 24,
    ),
  };
}

/// [primary] is the one action of a page, a sheet or a card, filled;
/// [soft] (Material's tonal) the other answer to the same question, or a
/// card's own action; [outlined] a quiet one that must still look like a
/// button; [plain] everything beside it, a word (and a glyph) with no fill;
/// [danger] a [plain] one that destroys, [dangerSoft] the one of
/// a card, which asks first, [dangerFilled] the one that confirms it.
enum FlumaelButtonStyle {
  primary,
  soft,
  outlined,
  plain,
  danger,
  dangerSoft,
  dangerFilled;

  bool get filled =>
      this == primary ||
      this == soft ||
      this == dangerSoft ||
      this == dangerFilled;
}

/// The app's button: a pill whose corners tighten while held.
///
/// Disabled (no [onTap]) is grey. [loading] swaps the glyph for a spinner
/// (without a glyph the spinner stands over the label), keeps the width, and
/// ignores taps and keys while staying focusable.
class FlumaelButton extends StatelessWidget {
  final IconData? icon;
  final String label;

  /// Another word it can have: the button is as wide as the widest of the
  /// two, and nothing moves when they change places.
  final String? otherLabel;
  final VoidCallback? onTap;
  final FlumaelButtonStyle style;
  final ControlSize size;
  final bool loading;

  /// As wide as its parent allows.
  final bool expand;

  /// Its word gets smaller where it does not fit, instead of being cut: one
  /// that must be read whole, such as what is erased.
  final bool shrinks;

  /// Takes the keyboard when it appears — the safe action of a sheet.
  final bool autofocus;

  const FlumaelButton({
    super.key,
    this.icon,
    required this.label,
    this.otherLabel,
    required this.onTap,
    this.style = FlumaelButtonStyle.primary,
    this.size = ControlSize.m,
    this.loading = false,
    this.expand = false,
    this.shrinks = false,
    this.autofocus = false,
  });

  /// How wide a filled one with this [label] is.
  static double widthOf(
    BuildContext context,
    String label, {
    bool icon = false,
    ControlSize size = ControlSize.m,
  }) =>
      TitleText.widthOf(
        context,
        label,
        size.label(Colors.transparent),
      ).ceilToDouble() +
      2 * size.padding +
      (icon ? size.iconSize + size.gap : 0);

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final enabled = onTap != null;
    final (Color bg, Color fg) = !enabled
        ? (style.filled ? t.disabledFill : Colors.transparent, t.inkDisabled)
        : switch (style) {
            FlumaelButtonStyle.primary => (t.primary, t.onPrimary),
            FlumaelButtonStyle.soft => (
              t.secondaryContainer,
              t.onSecondaryContainer,
            ),
            FlumaelButtonStyle.outlined => (
              Colors.transparent,
              t.onSurfaceVariant,
            ),
            FlumaelButtonStyle.plain => (Colors.transparent, t.ink),
            FlumaelButtonStyle.danger => (Colors.transparent, t.error),
            FlumaelButtonStyle.dangerSoft => (
              t.errorContainer,
              t.onErrorContainer,
            ),
            FlumaelButtonStyle.dangerFilled => (
              FlumaelTokens.dangerFill,
              FlumaelTokens.onDangerFill,
            ),
          };
    Widget text = ControlInk(
      color: fg,
      builder: (context, ink) => Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        // The shorter of two words, with nothing before it.
        textAlign: icon == null ? TextAlign.center : null,
        style: size.label(ink),
      ),
    );
    if (otherLabel case final other?) {
      text = ConstrainedBox(
        constraints: BoxConstraints(minWidth: _widest(context, other)),
        child: text,
      );
    }
    if (shrinks) text = FittedBox(fit: BoxFit.scaleDown, child: text);
    if (loading && icon == null) {
      text = Stack(
        alignment: Alignment.center,
        children: [
          Visibility.maintain(visible: false, child: text),
          Positioned.fill(
            child: ControlSpinner(size: size.iconSize, color: fg),
          ),
        ],
      );
    }
    final bare =
        style == FlumaelButtonStyle.plain || style == FlumaelButtonStyle.danger;
    return Pressable(
      onTap: onTap,
      loading: loading,
      autofocus: autofocus,
      semanticLabel: loading
          ? '$label, ${AppLocalizations.of(context).commonLoading}'
          : null,
      shape: const ControlShape.pill(),
      pressedShape: size.pressedShape,
      fill: bg,
      side: style == FlumaelButtonStyle.outlined
          ? BorderSide(color: enabled ? t.outlineVariant : t.disabledFill)
          : BorderSide.none,
      overlayColor: fg,
      child: Container(
        // A short word would make an oval of it.
        constraints: BoxConstraints(
          minHeight: size.height,
          minWidth: bare ? 0 : size.height * 2,
        ),
        width: expand ? double.infinity : null,
        padding: EdgeInsets.symmetric(
          horizontal: bare ? FlumaelTokens.controlGap : size.padding,
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              SizedBox.square(
                dimension: size.iconSize,
                child: loading
                    ? ControlSpinner(size: size.iconSize, color: fg)
                    : ControlInk(
                        color: fg,
                        builder: (context, ink) =>
                            GlyphSwap(icon!, size: size.iconSize, color: ink),
                      ),
              ),
              SizedBox(width: size.gap),
            ],
            Flexible(child: text),
          ],
        ),
      ),
    );
  }

  /// The room of the widest of its two words.
  double _widest(BuildContext context, String other) {
    final style = DefaultTextStyle.of(
      context,
    ).style.merge(size.label(Colors.transparent));
    final painter = TextPainter(
      text: TextSpan(text: '$label\n$other', style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}

/// How wide an icon button is: as tall as it is, a circle, or [fill], a long
/// one as wide as its place. Never a little more or less than its height,
/// which reads as an oval.
enum IconButtonWidth { square, fill }

/// The app's icon button: a round one that tightens while held.
///
/// With no [style] it is a bare glyph; [filled] is the short way to
/// [FlumaelButtonStyle.primary] (a play button).
///
/// [tooltip] is its announcement; never pass it as a label too. A [toggled]
/// button is squared and filled while on (a heart fills its glyph instead:
/// pass the filled icon and leave [toggledFill] false).
class FlumaelIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;

  /// Written after the glyph, for one that is as wide as its place
  /// ([IconButtonWidth.fill]); [tooltip] is still what it is called.
  final String? word;
  final double size;
  final double? iconSize;
  final bool filled;
  final FlumaelButtonStyle? style;
  final IconButtonWidth width;
  final bool? toggled;
  final bool toggledFill;
  final bool loading;

  /// A circle whatever it is doing: the phone's floating play button.
  final bool round;

  /// Its corners at rest, where it is neither a circle nor a toggle: the
  /// player's play button, squared while it plays.
  final double? corner;

  /// The glyph in another colour: [FlumaelTokens.danger], or a stronger ink.
  final Color? color;

  const FlumaelIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
    this.word,
    this.size = FlumaelTokens.controlM,
    this.iconSize,
    this.filled = false,
    this.style,
    this.width = IconButtonWidth.square,
    this.toggled,
    this.toggledFill = true,
    this.loading = false,
    this.round = false,
    this.corner,
    this.color,
  });

  static double glyphFor(double size) => switch (size) {
    <= 36 => 20,
    <= 56 => 24,
    <= 72 => 28,
    _ => 32,
  };

  /// The width of a button [size] tall.
  static double widthFor(double size, IconButtonWidth width) {
    if (width == IconButtonWidth.square) return size;
    return double.infinity;
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final enabled = onTap != null;
    final style = this.style ?? (filled ? FlumaelButtonStyle.primary : null);
    final on = toggled == true && toggledFill;
    final has = style?.filled ?? false;
    final (Color bg, Color fg) = !enabled
        ? (has ? t.disabledFill : Colors.transparent, t.inkDisabled)
        : on
        ? (t.primary, t.onPrimary)
        : switch (style) {
            FlumaelButtonStyle.primary => (t.primary, t.onPrimary),
            FlumaelButtonStyle.soft => (
              t.secondaryContainer,
              color ?? t.onSecondaryContainer,
            ),
            FlumaelButtonStyle.dangerSoft => (
              t.errorContainer,
              t.onErrorContainer,
            ),
            FlumaelButtonStyle.dangerFilled => (
              FlumaelTokens.dangerFill,
              FlumaelTokens.onDangerFill,
            ),
            FlumaelButtonStyle.danger => (Colors.transparent, t.error),
            _ => (Colors.transparent, color ?? t.onSurfaceVariant),
          };
    final metrics = ControlSize.near(size);
    final glyph =
        iconSize ?? (word == null ? glyphFor(size) : metrics.iconSize);
    final Widget box = SizedBox(
      width: widthFor(size, width),
      height: size,
      child: Center(
        child: loading
            ? ControlSpinner(size: glyph, color: fg)
            : ControlInk(
                color: fg,
                builder: (context, ink) {
                  final mark = GlyphSwap(icon, size: glyph, color: ink);
                  if (word == null) return mark;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: metrics.gap,
                    children: [
                      mark,
                      ExcludeSemantics(
                        child: Text(
                          word!,
                          maxLines: 1,
                          style: metrics.label(ink),
                        ),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
    return Pressable(
      onTap: onTap,
      loading: loading,
      toggled: toggled,
      shape: round
          ? const ControlShape.pill()
          : corner != null
          ? ControlShape.rounded(corner!)
          : on
          ? metrics.onShape
          : const ControlShape.pill(),
      pressedShape: round ? const ControlShape.pill() : metrics.pressedShape,
      fill: bg,
      side: style == FlumaelButtonStyle.outlined && !on
          ? BorderSide(color: enabled ? t.outlineVariant : t.disabledFill)
          : BorderSide.none,
      overlayColor: fg,
      child: tooltip == null ? box : Tooltip(message: tooltip!, child: box),
    );
  }
}

/// The loading glyph of a control: a thin ring in the content colour, a
/// little smaller than the icon it replaces. Still under reduce motion.
class ControlSpinner extends StatelessWidget {
  final double size;
  final Color color;

  const ControlSpinner({super.key, required this.size, required this.color});

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox.square(
      dimension: size - 2,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: color,
        value: FlumaelMotion.reduced(context) ? 0.7 : null,
      ),
    ),
  );
}
