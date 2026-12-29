import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:material_ui/material_ui.dart';

/// One of several values: joined buttons where they fit on a line, rows with a
/// tick where they do not. Chips are for what narrows a list.
class SingleChoice<T> extends StatelessWidget implements OneLineControl {
  final List<(T, String)> options;
  final T? selected;
  final ValueChanged<T>? onSelected;

  const SingleChoice({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  FlumaelSegmented<T> get _line => FlumaelSegmented<T>(
    segments: options,
    selected: selected,
    onSelected: onSelected,
  );

  @override
  double lineWidth(BuildContext context) => _line.lineWidth(context);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => lineWidth(context) <= c.maxWidth
        ? _line
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (value, label) in options)
                ChoiceRow(
                  key: ValueKey(value),
                  title: label,
                  selected: value == selected,
                  onTap: onSelected == null ? null : () => onSelected!(value),
                ),
            ],
          ),
  );
}
