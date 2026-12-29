import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Two fields of a form side by side where the row has room for both, one
/// under the other where it has not. The fields keep what is typed in them
/// when the window crosses the threshold.
class FieldPair extends StatefulWidget {
  final Widget first;
  final Widget second;

  const FieldPair({super.key, required this.first, required this.second});

  /// The narrowest a field is beside another, at the normal text size.
  static const double minFieldWidth = 280;

  static bool fits(BuildContext context, double width) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);
    return width >= 2 * minFieldWidth * scale + FlumaelTokens.itemGap;
  }

  @override
  State<FieldPair> createState() => _FieldPairState();
}

class _FieldPairState extends State<FieldPair> {
  final _first = GlobalKey();
  final _second = GlobalKey();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final first = KeyedSubtree(key: _first, child: widget.first);
      final second = KeyedSubtree(key: _second, child: widget.second);
      if (FieldPair.fits(context, c.maxWidth)) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: FlumaelTokens.itemGap),
            Expanded(child: second),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          first,
          const SizedBox(height: FlumaelTokens.itemGap),
          second,
        ],
      );
    },
  );
}
