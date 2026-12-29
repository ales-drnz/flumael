import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A section's title, with what stands at its end: a quiet [note],
/// and a small button that opens the rest ([action]).
///
/// It brings no space of its own: the page spaces its sections
/// ([FlumaelTokens.sectionGap]) and its content ([FlumaelTokens.titleGap]).
/// A section's line is as tall without its button as with it, so nothing
/// under it moves when the button arrives.
class SectionHeader extends StatelessWidget {
  final String title;

  /// Before the title: its colour in a chart.
  final Widget? mark;
  final String? note;

  /// In the note's place: a link.
  final Widget? trailing;
  final String? action;
  final VoidCallback? onAction;

  /// Before the button: a shelf's arrows.
  final Widget? tools;
  final TitleRole role;

  const SectionHeader(
    this.title, {
    super.key,
    this.mark,
    this.note,
    this.trailing,
    this.action,
    this.onAction,
    this.tools,
    this.role = TitleRole.section,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final style = FlumaelTokens.meta(color: t.inkMuted);
    final button = action != null && onAction != null;
    final line = Row(
      // A note stands on the title's baseline, a button beside its middle.
      crossAxisAlignment: button || tools != null
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          flex: 3,
          child: Semantics(
            header: true,
            child: mark == null
                ? TitleText(title, role: role, maxLines: 2)
                : Row(
                    spacing: FlumaelTokens.inlineGap,
                    children: [
                      mark!,
                      Flexible(
                        child: TitleText(title, role: role, maxLines: 2),
                      ),
                    ],
                  ),
          ),
        ),
        if (note != null) ...[
          const SizedBox(width: FlumaelTokens.controlGap),
          Expanded(
            flex: 2,
            child: Text(note!, textAlign: TextAlign.end, style: style),
          ),
        ],
        if (trailing != null) ...[
          const SizedBox(width: FlumaelTokens.controlGap),
          Expanded(
            flex: 7,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              heightFactor: 1,
              child: trailing,
            ),
          ),
        ],
        if (tools != null) ...[
          const SizedBox(width: FlumaelTokens.controlGap),
          tools!,
        ],
        if (button) ...[
          SizedBox(
            width: tools == null
                ? FlumaelTokens.controlGap
                : FlumaelTokens.inlineGap,
          ),
          FlumaelButton(
            label: action!,
            style: FlumaelButtonStyle.soft,
            size: ControlSize.s,
            onTap: onAction,
          ),
        ],
      ],
    );
    if (role != TitleRole.section) return line;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: ControlSize.s.height),
      child: Align(
        alignment: Alignment.centerLeft,
        heightFactor: 1,
        child: line,
      ),
    );
  }
}
