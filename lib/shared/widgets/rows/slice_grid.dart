import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A few short things side by side, as one shape in slices: figures
/// ([SliceFigure]), or facts under their marks ([SliceFact]). Each is as tall as
/// the tallest beside it.
class SliceGrid extends StatelessWidget {
  /// How many may stand on a line, from the most to the fewest, each a divisor
  /// of how many there are. The first that has the room is taken, or the last.
  final List<int> columns;

  /// The least width of a slice, at the usual text size.
  final double least;

  /// The same with fewer than the most on a line, where they may be closer.
  final double? tight;

  /// The outer corners, concentric with what it stands in.
  final double radius;
  final List<Widget> children;

  const SliceGrid({
    super.key,
    required this.columns,
    this.least = 0,
    this.tight,
    this.radius = FlumaelShape.pane,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    double slice(int across) =>
        scaler.scale(across == columns.first ? least : tight ?? least);
    // In a card it is one tone nearer than the card.
    final fill = FillLevel.of(context) == FillSurface.segment
        ? FillLevel.control(context)
        : FillLevel.segment(context);
    return FillLevel(
      surface: FillSurface.segment,
      child: LayoutBuilder(
        builder: (context, box) => _lines(
          columns.firstWhere(
            (n) => box.maxWidth >= slice(n) * n,
            orElse: () => columns.last,
          ),
          fill,
        ),
      ),
    );
  }

  Widget _lines(int across, Color fill) {
    assert(children.length % across == 0, 'every line is whole');
    final rows = children.length ~/ across;
    Radius corner(bool outer) =>
        Radius.circular(outer ? radius : FlumaelShape.xs);

    Widget slice(int row, int column) {
      final (top, bottom) = (row == 0, row == rows - 1);
      final (start, end) = (column == 0, column == across - 1);
      return Expanded(
        child: MergeSemantics(
          child: Container(
            padding: const EdgeInsets.all(FlumaelTokens.inlineGap),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadiusDirectional.only(
                topStart: corner(top && start),
                topEnd: corner(top && end),
                bottomStart: corner(bottom && start),
                bottomEnd: corner(bottom && end),
              ),
            ),
            child: children[row * across + column],
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: FlumaelTokens.segmentGap,
      children: [
        for (var row = 0; row < rows; row++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: FlumaelTokens.segmentGap,
              children: [
                for (var column = 0; column < across; column++)
                  slice(row, column),
              ],
            ),
          ),
      ],
    );
  }
}

/// A figure over its word, both smaller rather than cut. Null while it is being
/// read: its place is there already.
class SliceFigure extends StatelessWidget {
  final String? figure;
  final String word;

  /// Before the word: its colour in a chart.
  final Widget? mark;

  const SliceFigure(this.figure, this.word, {super.key, this.mark});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _line(figure ?? '', FlumaelTokens.titleL(color: t.ink)),
        _line(word, FlumaelTokens.meta(color: t.inkMuted), mark: mark),
      ],
    );
  }

  /// As tall as those beside it, also where it had to shrink.
  static Widget _line(String text, TextStyle style, {Widget? mark}) => Stack(
    children: [
      Visibility(
        visible: false,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: Text('0', style: style),
      ),
      Positioned.fill(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: mark == null
              ? Text(text, maxLines: 1, style: style)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: FlumaelTokens.inlineGap,
                  children: [
                    mark,
                    Text(text, maxLines: 1, style: style),
                  ],
                ),
        ),
      ),
    ],
  );
}

/// A mark over its words, and what they mean where it needs saying.
class SliceFact extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? hint;

  const SliceFact({
    super.key,
    required this.icon,
    required this.title,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final words = Column(
      children: [
        IconMark(icon),
        const SizedBox(height: FlumaelTokens.controlGap),
        Text(
          title,
          textAlign: TextAlign.center,
          style: hint == null
              ? FlumaelTokens.meta(color: t.ink)
              : FlumaelTokens.titleM(color: t.ink),
        ),
        if (hint != null) ...[
          const SizedBox(height: 2),
          Text(
            hint!,
            textAlign: TextAlign.center,
            style: FlumaelTokens.meta(color: t.inkMuted),
          ),
        ],
      ],
    );
    if (hint == null) return words;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: FlumaelTokens.inlineGap),
      child: words,
    );
  }
}
