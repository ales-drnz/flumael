import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// What a row or a page is about, as an icon on a quiet circle.
class IconMark extends StatelessWidget {
  final IconData icon;
  final double size;

  /// How much of the circle the icon's box takes.
  final double part;

  const IconMark(this.icon, {super.key, this.size = 40, this.part = 0.55});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: FillLevel.control(context),
      borderRadius: BorderRadius.circular(size / 2),
    ),
    child: Icon(icon, color: FlumaelTokens.of(context).ink, size: size * part),
  );
}
