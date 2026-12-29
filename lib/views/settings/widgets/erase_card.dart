import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/list_segments.dart';
import 'package:flumael/shared/widgets/rows/slice_grid.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Something of the user's that can be erased: how much of it there is, in four
/// figures, and the button that asks. Under it, in the same shape, what else
/// can be done with it.
class EraseCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String hint;

  /// Each figure over its word. Null while it is being read: its place is
  /// there already.
  final List<(String?, String)> figures;
  final String action;
  final FlumaelButtonStyle style;
  final VoidCallback onErase;
  final List<Widget> rows;

  const EraseCard({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    required this.figures,
    required this.action,
    this.style = FlumaelButtonStyle.soft,
    required this.onErase,
    this.rows = const [],
  }) : assert(figures.length == 4, 'a row of four or two of two');

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return RowGroup(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: FlumaelTokens.rowInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: FlumaelTokens.rowInset,
            children: [
              MergeSemantics(
                child: Row(
                  spacing: FlumaelTokens.controlGap,
                  children: [
                    IconMark(icon),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: FlumaelTokens.titleM(color: t.ink),
                          ),
                          Text(
                            hint,
                            style: FlumaelTokens.meta(color: t.inkMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SliceGrid(
                columns: const [4, 2],
                least: 105,
                radius: FlumaelShape.pane - FlumaelTokens.rowInset,
                children: [
                  for (final (figure, word) in figures)
                    SliceFigure(figure, word),
                ],
              ),
              FlumaelButton(
                label: action,
                style: style,
                expand: true,
                shrinks: true,
                onTap: onErase,
              ),
            ],
          ),
        ),
        ...rows,
      ],
    );
  }
}
