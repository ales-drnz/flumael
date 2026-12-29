import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One strength of an effect: its word and what it sets.
typedef EffectStep = ({String label, bool chosen, VoidCallback set});

/// An effect: what is heard, in plain words, and its switch. While it is on an
/// arrow opens how strong it is, in a few steps; its exact figures are under
/// [byHand], closed until asked for.
class EffectRow extends StatefulWidget {
  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;
  final List<EffectStep> steps;
  final List<Widget> byHand;

  const EffectRow({
    super.key,
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
    this.steps = const [],
    this.byHand = const [],
  });

  @override
  State<EffectRow> createState() => _EffectRowState();
}

class _EffectRowState extends State<EffectRow> {
  bool _open = false;
  bool _byHand = false;

  @override
  Widget build(BuildContext context) {
    final EffectRow(:value, :steps, :byHand) = widget;
    final l10n = AppLocalizations.of(context);
    final chosen = steps.indexWhere((s) => s.chosen);
    final open = _open && value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: SettingWords(
                    title: widget.title,
                    description: widget.description,
                  ),
                ),
                if (value && steps.isNotEmpty) ...[
                  const SizedBox(width: FlumaelTokens.inlineGap),
                  AnimatedRotation(
                    turns: open ? .5 : 0,
                    duration: HeightFollow.time(context, open: open),
                    curve: FlumaelMotion.curve,
                    child: FlumaelIconButton(
                      icon: AppIcons.keyboard_arrow_down,
                      tooltip: open
                          ? l10n.settingsEffectLess(widget.title)
                          : l10n.settingsEffectMore(widget.title),
                      onTap: () => setState(() => _open = !_open),
                    ),
                  ),
                ],
                const SizedBox(width: FlumaelTokens.controlGap),
                FlumaelSwitch(
                  value: value,
                  onChanged: widget.onChanged,
                  semanticLabel: widget.title,
                ),
              ],
            ),
          ),
        ),
        HeightFollow(
          child: !open
              ? null
              : Padding(
                  padding: const EdgeInsets.only(
                    top: 4,
                    bottom: FlumaelTokens.boxPad,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FlumaelSegmented<int>(
                        segments: [
                          for (final (i, s) in steps.indexed) (i, s.label),
                        ],
                        selected: chosen < 0 ? null : chosen,
                        onSelected: (i) => steps[i].set(),
                        expand: true,
                      ),
                      if (byHand.isNotEmpty) ...[
                        const SizedBox(height: FlumaelTokens.inlineGap),
                        _ByHand(
                          label: l10n.settingsEffectByHand,
                          open: _byHand,
                          onTap: () => setState(() => _byHand = !_byHand),
                        ),
                        HeightFollow(
                          child: !_byHand
                              ? null
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: byHand,
                                ),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// Opens an effect's figures, and closes them.
class _ByHand extends StatelessWidget {
  final String label;
  final bool open;
  final VoidCallback onTap;

  const _ByHand({required this.label, required this.open, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Semantics(
      expanded: open,
      child: Pressable(
        onTap: onTap,
        shape: const ControlShape.pill(),
        pressedShape: const ControlShape.rounded(FlumaelShape.s),
        overlayColor: t.ink,
        child: SizedBox(
          height: FlumaelTokens.controlM,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: FlumaelTokens.labelM(color: t.inkMuted)),
              const SizedBox(width: 4),
              AnimatedRotation(
                turns: open ? .5 : 0,
                duration: HeightFollow.time(context, open: open),
                curve: FlumaelMotion.curve,
                child: Icon(AppIcons.expand_more, size: 20, color: t.inkMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
