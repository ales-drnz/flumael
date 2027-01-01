import 'package:flumael/shared/widgets/flumael/button_groups.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One of several values, or a value to switch on and off ([toggle]): an
/// outlined box, filled and round when chosen.
class FlumaelChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  /// Announces itself as a toggle rather than as one of a group.
  final bool toggle;

  const FlumaelChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
    this.toggle = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final enabled = onTap != null;
    final fg = !enabled
        ? t.inkDisabled
        : selected
        ? t.onSecondaryContainer
        : t.onSurfaceVariant;
    return Pressable(
      onTap: onTap,
      toggled: toggle ? selected : null,
      selected: toggle ? null : selected,
      overlayColor: fg,
      shape: ControlShape.rounded(
        selected ? FlumaelTokens.controlS / 2 : FlumaelShape.m,
      ),
      pressedShape: const ControlShape.rounded(FlumaelShape.s),
      fill: !selected
          ? Colors.transparent
          : enabled
          ? t.secondaryContainer
          : t.disabledFill,
      side: selected
          ? BorderSide.none
          : BorderSide(color: enabled ? t.outlineVariant : t.disabledFill),
      child: Container(
        constraints: const BoxConstraints(minHeight: FlumaelTokens.controlS),
        padding: EdgeInsetsDirectional.only(
          start: icon == null ? 16 : 8,
          end: 16,
          top: 4,
          bottom: 4,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                // A second line only where large text leaves no room.
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: FlumaelTokens.labelM(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small controls on one line that scrolls sideways, on the page's line. It is
/// as tall as a button, so that a finger has more than what is drawn.
class ChipLine extends StatelessWidget {
  final List<Widget> children;

  const ChipLine({super.key, required this.children});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: FlumaelTokens.controlM),
      child: Row(spacing: FlumaelTokens.inlineGap, children: children),
    ),
  );
}

/// A control that knows how wide it is on one line: a row puts it beside its
/// words where that fits, and under them where it does not.
abstract interface class OneLineControl implements Widget {
  double lineWidth(BuildContext context);
}

/// How wide [labels] are one after the other, each with [padding] at both
/// sides and [gap] between two.
double _lineOf(
  BuildContext context,
  Iterable<String> labels, {
  required double padding,
  required double gap,
}) {
  final style = DefaultTextStyle.of(
    context,
  ).style.merge(FlumaelTokens.labelM(color: Colors.transparent));
  var width = -gap;
  for (final label in labels) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    width += painter.width.ceilToDouble() + 2 * padding + gap;
    painter.dispose();
  }
  return width;
}

/// A choice along a few words: a [ConnectedButtonGroup] of them.
class FlumaelSegmented<T> extends StatelessWidget implements OneLineControl {
  final List<(T, String)> segments;
  final T? selected;
  final ValueChanged<T>? onSelected;

  /// Over the whole width, shared equally.
  final bool expand;

  const FlumaelSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelected,
    this.expand = false,
  });

  @override
  double lineWidth(BuildContext context) => _lineOf(
    context,
    segments.map((s) => s.$2),
    padding: ControlSize.m.padding,
    gap: FlumaelTokens.segmentGap,
  );

  @override
  Widget build(BuildContext context) => ConnectedButtonGroup<T>(
    items: [for (final (value, label) in segments) GroupItem(value, label)],
    selected: selected,
    onSelected: onSelected,
    expand: expand,
  );
}
