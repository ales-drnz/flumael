import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Material's own switch, in the colours of the surface it stands on, with a
/// check on its knob while it is on.
///
/// It announces itself as a toggle with its state; a row that owns it
/// (`SwitchRow`) gives it its label.
class FlumaelSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  /// For a switch standing alone; in a row, the row's title is the label.
  final String? semanticLabel;

  const FlumaelSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  /// The track's; its box is as tall as a touch needs.
  static const double width = 52;
  static const double height = 32;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    WidgetStateProperty<Color> pick(Color off, Color on, Color disabled) =>
        WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? disabled
              : s.contains(WidgetState.selected)
              ? on
              : off,
        );
    final touch = Pressable.minHitSize(Theme.of(context).platform) > 40;
    return MergeSemantics(
      child: Semantics(
        label: semanticLabel,
        child: Switch(
          value: value,
          onChanged: onChanged,
          padding: EdgeInsets.zero,
          materialTapTargetSize: touch
              ? MaterialTapTargetSize.padded
              : MaterialTapTargetSize.shrinkWrap,
          thumbColor: pick(t.outline, t.onPrimary, t.inkDisabled),
          trackColor: pick(
            t.surfaceContainerHighest,
            t.primary,
            t.disabledFill,
          ),
          trackOutlineColor: pick(
            t.outline,
            Colors.transparent,
            Colors.transparent,
          ),
          thumbIcon: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? Icon(
                    AppIcons.check,
                    color: s.contains(WidgetState.disabled)
                        ? t.surface
                        : t.primary,
                  )
                : null,
          ),
          onFocusChange: (focused) {
            if (focused &&
                FocusManager.instance.highlightMode ==
                    FocusHighlightMode.traditional) {
              revealFocused(context);
            }
          },
        ),
      ),
    );
  }
}
