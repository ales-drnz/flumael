import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/views/home/for_you/stage_section.dart';
import 'package:flumael/views/home/shortcuts_section.dart';
import 'package:material_ui/material_ui.dart';

/// The day's mixes and what to go back to side by side, of one height, in the
/// order the user has them: a wide page would make a low strip of the one and
/// long, empty tiles of the other.
class StageAndShortcuts extends StatelessWidget {
  final bool stageFirst;

  const StageAndShortcuts({super.key, required this.stageFirst});

  /// The width of a page that has room for both.
  static const double from = 1040;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final inset = PageInset.of(context);
      const edge = StageMetrics.edge;
      // A tile is no longer than its name needs.
      final column = (c.maxWidth / 3).clamp(320.0, 440.0);
      final stage = c.maxWidth - column;
      final height = StageMetrics.of(
        context,
        stage - 2 * edge,
        beside: true,
      ).height;
      final parts = [
        SizedBox(width: stage, child: const StageSection(beside: true)),
        SizedBox(
          width: column,
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              start: stageFirst ? inset - edge : inset,
              end: stageFirst ? inset : inset - edge,
            ),
            child: ShortcutsSection(beside: height),
          ),
        ),
      ];
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: stageFirst ? parts : parts.reversed.toList(),
      );
    },
  );
}
