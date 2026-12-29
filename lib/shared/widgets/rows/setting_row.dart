import 'dart:math' as math;

import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/shared/widgets/flumael/on_edge.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/rows/list_segments.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

export 'package:flumael/shared/widgets/rows/list_segments.dart';

/// One line of a page of settings: what it is and what it does on the left,
/// its control on the right.
///
/// A [control] stands at the end of the words wherever there is room for both
/// and goes under them where there is not: a [OneLineControl] says how much
/// it takes, any other is asked from [stackBelow]. With an
/// [onTap] the whole row is the control: a page to open ([chevron]), with
/// the current [value] before it.
class SettingRow extends StatelessWidget implements SegmentRow {
  final String title;
  final String? description;
  final Widget? leading;
  final Widget? control;

  /// The [control] is short: it stays beside the words however narrow.
  final bool short;

  /// What takes the place of [control] under the words: a choice too long
  /// for one line on a phone.
  final Widget? stacked;

  final String? value;
  final VoidCallback? onTap;
  final bool chevron;

  const SettingRow({
    super.key,
    this.short = false,
    required this.title,
    this.description,
    this.leading,
    this.control,
    this.stacked,
    this.value,
    this.onTap,
    this.chevron = true,
  });

  static const double stackBelow = 528;

  /// The least room the words keep beside a [OneLineControl].
  static const double _words = 200;

  /// The [control], its words on the row's edge.
  Widget _onEdge({bool start = false}) => switch (control) {
    FlumaelButton(:final style) => OnEdge.button(
      style: style,
      start: start,
      // The buttons of rows one over the other are as wide as each other.
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 120),
        child: control!,
      ),
    ),
    _ => control!,
  };

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final words = SettingWords(
      title: title,
      description: description,
      leading: leading,
    );
    Widget head(List<Widget> end) => Row(
      children: [
        Expanded(child: words),
        ...end,
      ],
    );

    final Widget body;
    if (control != null) {
      body = LayoutBuilder(
        builder: (context, c) {
          final control = this.control;
          final room = control is OneLineControl
              ? c.maxWidth -
                    FlumaelTokens.itemGap -
                    MediaQuery.textScalerOf(context).scale(_words)
              : c.maxWidth * 0.62;
          final under = control is OneLineControl
              ? control.lineWidth(context) > room
              : !short && c.maxWidth < stackBelow;
          return under
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 4),
                    head(const []),
                    const SizedBox(height: FlumaelTokens.controlGap),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: stacked ?? _onEdge(start: true),
                    ),
                    // As far from the bottom as from the side.
                    const SizedBox(height: 4),
                  ],
                )
              : head([
                  const SizedBox(width: FlumaelTokens.itemGap),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: room),
                    child: _onEdge(),
                  ),
                ]);
        },
      );
    } else {
      final chevronMark = [
        if (onTap != null && chevron) ...[
          const SizedBox(width: 6),
          Icon(AppIcons.chevron_right, size: 22, color: t.inkMuted),
        ],
      ];
      Widget under() => Row(
        children: [
          Expanded(
            child: SettingWords(
              title: title,
              description: description,
              value: value,
              leading: leading,
            ),
          ),
          ...chevronMark,
        ],
      );
      Widget line(double half) => head([
        if (value != null) ...[
          const SizedBox(width: FlumaelTokens.controlGap),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: half),
            child: Text(
              value!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: FlumaelTokens.meta(color: t.inkMuted),
            ),
          ),
        ],
        ...chevronMark,
      ]);
      // The value is as wide as it needs, up to half the row; under the words
      // where it would leave them too little.
      body = value == null
          ? line(0)
          : LayoutBuilder(
              builder: (context, c) {
                final scaler = MediaQuery.textScalerOf(context);
                final painter = TextPainter(
                  text: TextSpan(text: value, style: FlumaelTokens.meta()),
                  textDirection: Directionality.of(context),
                  textScaler: scaler,
                  maxLines: 1,
                )..layout();
                final width = math.min(painter.width, c.maxWidth / 2);
                painter.dispose();
                final mark = onTap != null && chevron ? 28.0 : 0.0;
                final left =
                    c.maxWidth - width - FlumaelTokens.controlGap - mark;
                return left >= scaler.scale(_words)
                    ? line(c.maxWidth / 2)
                    : under();
              },
            );
    }
    return HoverRow(
      onTap: onTap,
      minHeight: 72,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: body,
    );
  }
}

/// A [SettingRow] that is on or off.
class SwitchRow extends StatelessWidget implements SegmentRow {
  final String title;
  final String? description;
  final Widget? leading;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const SwitchRow({
    super.key,
    required this.title,
    this.description,
    this.leading,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => HoverRow(
    // The switch, or the mark that opens the row, is as far from the top as
    // from the side.
    minHeight: leading == null ? 64 : 72,
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: ExcludeSemantics(
            // The switch says the title itself; the description is read on.
            excluding: description == null,
            child: SettingWords(
              title: title,
              description: description,
              leading: leading,
              enabled: onChanged != null,
            ),
          ),
        ),
        const SizedBox(width: FlumaelTokens.itemGap),
        FlumaelSwitch(value: value, onChanged: onChanged, semanticLabel: title),
      ],
    ),
  );
}

/// The words of a row, for one that brings its own end.
class SettingWords extends StatelessWidget {
  final String title;
  final String? description;
  final Widget? leading;

  /// What is chosen, when it has no room at the end of the row.
  final String? value;
  final bool enabled;

  const SettingWords({
    super.key,
    required this.title,
    this.description,
    this.leading,
    this.value,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Row(
      children: [
        if (leading != null) ...[
          // As faint as the words beside it.
          enabled ? leading! : Opacity(opacity: 0.38, child: leading),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: FlumaelTokens.titleM(
                  color: enabled ? t.ink : t.inkDisabled,
                ),
              ),
              if (description != null) ...[
                const SizedBox(height: 2),
                Text(
                  description!,
                  style: FlumaelTokens.meta(
                    color: enabled ? t.inkMuted : t.inkDisabled,
                    height: 1.35,
                  ),
                ),
              ],
              if (value != null) ...[
                const SizedBox(height: 4),
                Text(
                  value!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FlumaelTokens.meta(
                    color: enabled ? t.ink : t.inkDisabled,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One of several, chosen by its row: the chosen one ends on a check.
class ChoiceRow extends StatelessWidget implements SegmentRow {
  final String title;
  final String? description;
  final Widget? leading;
  final bool selected;
  final VoidCallback? onTap;

  const ChoiceRow({
    super.key,
    required this.title,
    this.description,
    this.leading,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      child: HoverRow(
        onTap: onTap,
        selected: selected,
        // A mark is as far from the top as from the side.
        minHeight: leading == null ? FlumaelTokens.rowMin : 72,
        child: Row(
          children: [
            Expanded(
              child: SettingWords(
                title: title,
                description: description,
                leading: leading,
                enabled: onTap != null,
              ),
            ),
            const SizedBox(width: FlumaelTokens.controlGap),
            Icon(
              AppIcons.check,
              size: 22,
              color: !selected
                  ? Colors.transparent
                  : onTap == null
                  ? t.inkDisabled
                  : t.ink,
            ),
          ],
        ),
      ),
    );
  }
}

/// A fact: its name on the left, what it is on the right, as wide as it
/// needs up to half the row.
class FactRow extends StatelessWidget {
  final String name;
  final String value;

  const FactRow(this.name, this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: LayoutBuilder(
          builder: (context, c) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(name, style: FlumaelTokens.meta(color: t.inkMuted)),
              ),
              const SizedBox(width: FlumaelTokens.controlGap),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: c.maxWidth * 0.6),
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: FlumaelTokens.figures(
                    color: t.ink,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A quiet explanation: why something is not shown, what an option does.
class NoteBox extends StatelessWidget {
  final String text;
  final IconData icon;
  final bool danger;

  const NoteBox(
    this.text, {
    super.key,
    this.icon = AppIcons.info,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final color = danger ? t.danger : t.inkMuted;
    return Container(
      padding: const EdgeInsets.all(FlumaelTokens.boxPad),
      decoration: BoxDecoration(
        color: FillLevel.control(context),
        borderRadius: BorderRadius.circular(FlumaelShape.l),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: FlumaelTokens.controlGap),
          Expanded(
            child: Text(text, style: FlumaelTokens.body(color: color)),
          ),
        ],
      ),
    );
  }
}
