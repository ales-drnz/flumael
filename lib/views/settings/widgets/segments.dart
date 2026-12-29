import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The place of a segment in a long list cut in groups by what its rows
/// are, where counting each group first would be a walk of the list.
RowPlace segmentPlace({required bool first, required bool last}) =>
    switch ((first, last)) {
      (true, true) => RowPlace.only,
      (true, false) => RowPlace.first,
      (false, true) => RowPlace.last,
      (false, false) => RowPlace.middle,
    };

/// A short list in segments whose rows are dragged into another order, by
/// the [ReorderableDragStartListener] each [rowBuilder] puts in its row.
class ReorderSegments extends StatelessWidget {
  final int count;
  final Key Function(int index) keyOf;
  final IndexedWidgetBuilder rowBuilder;

  /// The indices are the ones of the list before the move.
  final void Function(int from, int to) onReorder;

  const ReorderSegments({
    super.key,
    required this.count,
    required this.keyOf,
    required this.rowBuilder,
    required this.onReorder,
  });

  @override
  Widget build(BuildContext context) => ReorderableListView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    buildDefaultDragHandles: false,
    itemCount: count,
    // The index is the one after the removal; the callers want the one
    // before it.
    onReorderItem: (from, to) => onReorder(from, to > from ? to + 1 : to),
    // Held, a row is a piece of its own: round, and in the chosen colour.
    proxyDecorator: (_, i, _) => Material(
      type: MaterialType.transparency,
      child: _row(context, i, held: true),
    ),
    itemBuilder: (context, i) =>
        KeyedSubtree(key: keyOf(i), child: _row(context, i)),
  );

  Widget _row(BuildContext context, int i, {bool held = false}) {
    final place = RowPlace.of(i, count);
    return Padding(
      padding: EdgeInsets.only(
        bottom: place.isLast ? 0 : FlumaelTokens.segmentGap,
      ),
      child: HoverRow(
        place: place,
        // The small drawing in it, 48 tall, has 12 above and below.
        minHeight: 72,
        selected: held ? true : null,
        child: FillLevel(
          surface: FillSurface.segment,
          child: Builder(builder: (context) => rowBuilder(context, i)),
        ),
      ),
    );
  }
}
