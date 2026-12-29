import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A key as it is on the keyboard: its name, or the drawing of a symbol the
/// font has not.
class KeyCap extends StatelessWidget {
  /// Of a drawing it is what a screen reader says.
  final String label;
  final IconData? icon;

  const KeyCap(this.label, {super.key}) : icon = null;
  const KeyCap.icon(IconData this.icon, this.label, {super.key});

  static const double size = 24;
  static const double radius = FlumaelShape.s;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: size, minHeight: size),
      padding: EdgeInsets.symmetric(horizontal: icon == null ? 8 : 4),
      decoration: BoxDecoration(
        color: FillLevel.control(context),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: icon != null
            ? Icon(icon, size: 16, color: t.ink, semanticLabel: label)
            : Text(
                label,
                maxLines: 1,
                style: FlumaelTokens.caption(
                  color: t.ink,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
      ),
    );
  }
}
