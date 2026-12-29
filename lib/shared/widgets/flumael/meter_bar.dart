import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A thin bar that is part full: a download on its way, room taken. Its
/// figures are always written beside it, so a screen reader skips it.
class MeterBar extends StatelessWidget {
  /// The parts from the start, as shares of the whole.
  final List<(double share, Color color)> parts;

  const MeterBar({super.key, required this.parts});

  static const double height = 4;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, c) => ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: Container(
          height: height,
          color: FlumaelTokens.of(context).secondaryContainer,
          child: Row(
            children: [
              for (final (share, color) in parts)
                Container(width: c.maxWidth * share.clamp(0, 1), color: color),
            ],
          ),
        ),
      ),
    ),
  );
}
