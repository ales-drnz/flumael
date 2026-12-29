import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A control at the end (or, with [start], the beginning) of a line, whose
/// word or glyph stands on the line's edge: the room it lights up under the
/// pointer goes outside, by [hang].
///
/// The one place that is worked out. Every hang here is under
/// [FlumaelTokens.rowInset], so in a row that lights up too the control
/// stays inside the row's own fill.
class OnEdge extends StatelessWidget {
  final double hang;
  final bool start;
  final Widget child;

  const OnEdge({super.key, required this.hang, required this.child})
    : start = false;

  /// For a [FlumaelButton] of this [style]: a filled one ends on the edge
  /// itself.
  OnEdge.button({
    super.key,
    FlumaelButtonStyle style = FlumaelButtonStyle.plain,
    this.start = false,
    required this.child,
  }) : hang = switch (style) {
         FlumaelButtonStyle.plain ||
         FlumaelButtonStyle.danger => FlumaelTokens.controlGap,
         _ => 0,
       };

  /// For a [FlumaelIconButton] of this [size].
  OnEdge.glyph({
    super.key,
    double size = FlumaelTokens.controlM,
    double? iconSize,
    this.start = false,
    required this.child,
  }) : hang = (size - (iconSize ?? FlumaelIconButton.glyphFor(size))) / 2;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: Offset(start ? -hang : hang, 0),
    child: child,
  );
}
