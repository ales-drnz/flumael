import 'dart:math' as math;

import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flutter/painting.dart';

/// Where every brick of the wall stands, worked out at once from how many
/// there are and how much room they have. The plus takes all that is left of
/// the last line, so the wall is a whole rectangle at any number.
class WallPlan {
  /// Bricks, without the plus.
  final int count;
  final int columns;
  final double width;

  /// The piece that is open, and how tall what opens under its line is.
  final int? open;
  final double panel;

  const WallPlan({
    required this.count,
    required this.columns,
    required this.width,
    this.open,
    this.panel = 0,
  });

  static const double gap = 8;

  /// How tall the plus is when it starts a line by itself.
  static const double course = 56;

  /// A phone's wall, up to this wide.
  static const double narrow = 560;

  /// The fewer the pieces, the larger they are: one is a picture, a hundred
  /// and twenty still end within two screens. While a piece is [open] the wall
  /// is never larger than the size it is built at.
  static int columnsFor(int count, double width, {bool open = false}) {
    int least(int n) => open ? math.max(n, width < narrow ? 3 : 4) : n;
    if (width < narrow) {
      return least(switch (count) {
        <= 1 => 1,
        <= 3 => 2,
        <= 35 => 3,
        <= 80 => 4,
        _ => 5,
      });
    }
    final base = least(switch (count) {
      <= 1 => 2,
      <= 5 => 3,
      <= 15 => 4,
      <= 35 => 5,
      <= 60 => 6,
      <= 90 => 7,
      _ => 8,
    });
    return (base * math.max(1, width / 780)).round();
  }

  double get side => (width - gap * (columns - 1)) / columns;

  int rowOf(int index) => index ~/ columns;

  double topOf(int row) {
    final at = open;
    return row * (side + gap) +
        (at != null && row > rowOf(at) ? panel + gap : 0);
  }

  Rect rectOf(int index) => Rect.fromLTWH(
    index % columns * (side + gap),
    topOf(rowOf(index)),
    side,
    side,
  );

  Rect get plus {
    final column = count % columns;
    final top = topOf(rowOf(count));
    if (column == 0) return Rect.fromLTWH(0, top, width, course);
    final left = column * (side + gap);
    return Rect.fromLTWH(left, top, width - left, side);
  }

  double get height => math.max(
    plus.bottom,
    open == null ? 0 : topOf(rowOf(open!)) + side + gap + panel,
  );

  /// The place nearest to [at].
  int nearest(Offset at) {
    var best = 0;
    var off = double.infinity;
    for (var i = 0; i < count; i++) {
      final d = (rectOf(i).center - at).distanceSquared;
      if (d < off) {
        off = d;
        best = i;
      }
    }
    return best;
  }

  /// A brick's corners: those of any cover as large.
  static double cornerOf(double side) => artworkBorderRadius(side);
}
