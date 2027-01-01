import 'package:material_ui/material_ui.dart';

/// Material's decoration of a field whose box is drawn round it: the field is
/// as tall as the box ([height]), and begins at its edge, so a press anywhere
/// in it is a press on the field, not on its line of words alone.
InputDecoration boxedField(
  BuildContext context, {
  required TextStyle style,
  required double height,
  String? hint,
  Color? hintColor,

  /// From the box's edge to the words, or to [leading].
  double start = 0,

  /// The glyph before the words, as wide as it is with its gap.
  Widget? leading,
}) {
  final line =
      MediaQuery.textScalerOf(context).scale(style.fontSize!) *
      (style.height ?? 1.2);
  final air = ((height - line) / 2).clamp(0.0, height);
  return InputDecoration(
    border: InputBorder.none,
    isDense: true,
    visualDensity: VisualDensity.standard,
    contentPadding: EdgeInsetsDirectional.only(
      start: leading == null ? start : 0,
      top: air,
      bottom: air,
    ),
    prefixIcon: leading == null
        ? null
        : Padding(
            padding: EdgeInsetsDirectional.only(start: start),
            child: leading,
          ),
    prefixIconConstraints: const BoxConstraints(),
    hintText: hint,
    hintStyle: hint == null ? null : style.copyWith(color: hintColor),
    hintMaxLines: 1,
  );
}
