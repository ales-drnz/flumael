import 'dart:math' as math;

import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A square of the wall: its column and its row, from the first under the
/// title. Outside 0 to [WallGrid.columns] the wall runs on to the window's edge.
typedef WallCell = (int, int);

/// The lines a wall of covers stands on: in the first run everything from the
/// first frame to the genres, and on Home a library read for the first time.
@immutable
class WallGrid {
  final Size window;
  final int columns;
  final double side;
  final double gap;
  final double left;
  final double top;

  /// Whether it runs on past its columns, to the window's sides.
  final bool bleeds;

  const WallGrid._({
    required this.window,
    required this.columns,
    required this.side,
    required this.gap,
    required this.left,
    required this.top,
    this.bleeds = true,
  });

  static const double _wide = 720;
  static const double maxWidth = 1248;

  static bool isWide(Size window) => window.width >= _wide;

  /// Little height: the squares are smaller, and what is large lies.
  static bool isLow(Size window) => isWide(window) && window.height < 600;

  /// From the page's side to what stands on it.
  static double gutterOf(Size window) => isWide(window) ? 48 : 16;

  factory WallGrid.of(Size window, double top) {
    final wide = isWide(window);
    final gap = wide ? FlumaelTokens.controlGap : FlumaelTokens.inlineGap;
    final inner = math.min(window.width - 2 * gutterOf(window), maxWidth);
    // Even, so what is two wide stands in the middle.
    final columns = wide
        ? (((inner + gap) / (isLow(window) ? 96 : 120)).floor() ~/ 2 * 2).clamp(
            4,
            10,
          )
        : 4;
    return WallGrid._(
      window: window,
      columns: columns,
      side: (inner - gap * (columns - 1)) / columns,
      gap: gap,
      left: (window.width - inner) / 2,
      top: top,
    );
  }

  /// Whole squares from side to side, [edge] from each, over a page of
  /// [window]: only its foot cuts them.
  factory WallGrid.whole(Size window, {required double edge}) {
    const gap = FlumaelTokens.inlineGap;
    final inner = window.width - 2 * edge;
    // Even, as above.
    final columns = math.max(
      4,
      ((inner + gap) / (isWide(window) ? 128 : 96)).round() ~/ 2 * 2,
    );
    return WallGrid._(
      window: window,
      columns: columns,
      side: (inner - gap * (columns - 1)) / columns,
      gap: gap,
      left: edge,
      top: edge,
      bleeds: false,
    );
  }

  bool get wide => isWide(window);
  bool get low => isLow(window);
  double get pitch => side + gap;
  double get width => columns * pitch - gap;

  /// One corner for all of it, a cover's: what takes four squares ends as
  /// they do.
  double get corner => artworkBorderRadius(side);

  /// From [cell] on, so many squares wide and tall.
  Rect rect(WallCell cell, {int across = 1, int down = 1}) => Rect.fromLTWH(
    left + cell.$1 * pitch,
    top + cell.$2 * pitch,
    across * pitch - gap,
    down * pitch - gap,
  );

  /// How many squares it takes to be [height] tall.
  int rowsFor(double height) => ((height + gap) / pitch).ceil();

  /// Everything in the window, from its middle out.
  List<WallCell> get cells {
    final before = bleeds ? ((left - 1) / pitch).ceil() : 0;
    final over = bleeds ? (top / pitch).ceil() : 0;
    final rows = ((window.height - top) / pitch).ceil();
    return [
      for (var y = -over; y < rows; y++)
        for (var x = -before; x < columns + before; x++) (x, y),
    ]..sort((a, b) => fromHeart(a).compareTo(fromHeart(b)));
  }

  /// How many squares away from the window's middle.
  double fromHeart(WallCell cell) =>
      (rect(cell).center - window.center(Offset.zero)).distance / pitch;

  @override
  bool operator ==(Object other) =>
      other is WallGrid &&
      other.window == window &&
      other.top == top &&
      other.left == left &&
      other.bleeds == bleeds;

  @override
  int get hashCode => Object.hash(window, top, left, bleeds);
}
