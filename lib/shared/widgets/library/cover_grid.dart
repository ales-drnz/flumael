import 'dart:math' as math;

import 'package:flumael/shared/widgets/flumael/carousel_focus.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/shelf.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The measures every grid and row of covers shares, so covers have one size
/// across the app at a given width.
abstract final class CoverMetrics {
  /// The widest a cover grows before another column fits.
  static const double maxSide = 180;
  static const double gap = FlumaelTokens.itemGap;
  static const double rowGap = 24;
  static const double titleGap = 12;

  static const double _titleSize = 16;
  static const double _titleLine = 24;

  static TextStyle title(Color color) => FlumaelTokens.text(
    _titleSize,
    color: color,
    weight: FontWeight.w600,
    height: _titleLine / _titleSize,
  );
  static TextStyle subtitle(Color color) => FlumaelTokens.meta(color: color);

  /// What stands under a cover: the gap and two lines (or the name alone),
  /// at the text scale.
  static double textExtent(TextScaler scaler, {bool nameOnly = false}) =>
      titleGap +
      scaler.scale(_titleSize) * _titleLine / _titleSize +
      (nameOnly ? 0 : scaler.scale(14) * 20 / 14) +
      2;

  static int columnsFor(double width, [double most = maxSide]) =>
      math.max(2, ((width + gap) / (most + gap)).ceil());

  /// A cover's side in a grid [width] wide.
  static double sideFor(double width, [double most = maxSide]) {
    final n = columnsFor(width, most);
    return (width - gap * (n - 1)) / n;
  }
}

class _CoverDelegate extends SliverGridDelegate {
  final double textExtent;
  final double maxSide;

  const _CoverDelegate(this.textExtent, this.maxSide);

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final width = constraints.crossAxisExtent;
    final side = CoverMetrics.sideFor(width, maxSide);
    return SliverGridRegularTileLayout(
      crossAxisCount: CoverMetrics.columnsFor(width, maxSide),
      mainAxisStride: side + textExtent + CoverMetrics.rowGap,
      crossAxisStride: side + CoverMetrics.gap,
      childMainAxisExtent: side + textExtent,
      childCrossAxisExtent: side,
      reverseCrossAxis: false,
    );
  }

  @override
  bool shouldRelayout(_CoverDelegate old) =>
      old.textExtent != textExtent || old.maxSide != maxSide;
}

/// The app's grid of covers, on the page's inset.
class SliverCoverGrid extends StatelessWidget {
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// The widest a cover grows before another column fits.
  final double maxSide;

  const SliverCoverGrid({
    super.key,
    this.maxSide = CoverMetrics.maxSide,
    required this.itemCount,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
    sliver: SliverGrid.builder(
      gridDelegate: _CoverDelegate(
        CoverMetrics.textExtent(MediaQuery.textScalerOf(context)),
        maxSide,
      ),
      itemCount: itemCount,
      itemBuilder: itemBuilder,
    ),
  );
}

/// One row of covers that scrolls sideways out to the page's edges. In a
/// wide page its covers are as large as a grid's; in a narrow one the last
/// is cut, so the row reads as a row.
///
/// One Tab stop ([CarouselFocus]): the arrows move inside it.
class CoverRail extends StatelessWidget {
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// Its cards are [CoverCard.nameOnly].
  final bool nameOnly;

  const CoverRail({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.nameOnly = false,
  });

  static double sideFor(double width) =>
      width < 560 ? math.min(160, width * 0.42) : CoverMetrics.sideFor(width);

  @override
  Widget build(BuildContext context) {
    final inset = PageInset.of(context);
    final text = CoverMetrics.textExtent(
      MediaQuery.textScalerOf(context),
      nameOnly: nameOnly,
    );
    return LayoutBuilder(
      builder: (context, c) {
        final side = sideFor(c.maxWidth - 2 * inset);
        return Rail(
          itemCount: itemCount,
          itemExtent: side,
          height: side + text,
          itemBuilder: itemBuilder,
        );
      },
    );
  }
}

/// A sideways row of cards out to the page's edges, about [itemExtent] wide:
/// where they do not all fit, a little more or less, so that the last one in
/// sight is clearly cut ([sideFor]).
class Rail extends StatelessWidget {
  final int itemCount;
  final double itemExtent;
  final double height;
  final double gap;

  /// Off: the cards are as wide as [itemExtent] says, whatever is cut.
  final bool fit;
  final IndexedWidgetBuilder itemBuilder;

  const Rail({
    super.key,
    required this.itemCount,
    required this.itemExtent,
    required this.height,
    required this.itemBuilder,
    this.gap = CoverMetrics.gap,
    this.fit = true,
  });

  /// The least and the most of the cut card that shows.
  static const double _least = 0.3;
  static const double _most = 0.6;

  /// How wide a card is in [room], from the first one's edge to the page's
  /// end: [target] where the last in sight is cut between [_least] and
  /// [_most], else the nearest width at which it is.
  static double sideFor(
    double room, {
    required double target,
    required double gap,
    required double inset,
    required int count,
  }) {
    // They all fit: nothing to cut.
    if (count * (target + gap) - gap <= room - inset) return target;
    final whole = (room / (target + gap)).floor();
    final shown = (room - whole * (target + gap)) / target;
    if (whole > 0 && shown >= _least && shown <= _most) return target;
    double at(int n, double part) => (room - n * gap) / (n + part);
    var best = target;
    var off = double.infinity;
    for (var n = math.max(1, whole - 1); n <= whole + 1; n++) {
      for (final part in [_least, _most]) {
        final side = at(n, part);
        if ((side - target).abs() < off) {
          off = (side - target).abs();
          best = side;
        }
      }
    }
    // Whole points: the covers' edges stay sharp.
    return best.roundToDouble();
  }

  @override
  Widget build(BuildContext context) {
    if (!fit) return _row(context, itemExtent, height);
    final inset = PageInset.of(context);
    return LayoutBuilder(
      builder: (context, c) {
        final side = sideFor(
          c.maxWidth - inset,
          target: itemExtent,
          gap: gap,
          inset: inset,
          count: itemCount,
        );
        // A card under a square cover grows as much as it is wider.
        return _row(context, side, height + side - itemExtent);
      },
    );
  }

  Widget _row(BuildContext context, double side, double height) => SizedBox(
    height: height,
    child: CarouselFocus(
      itemCount: itemCount,
      stride: side + gap,
      builder: (context, controller) {
        ShelfScope.maybeOf(context)?.attach(controller, side + gap);
        return ListView.separated(
          controller: controller,
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
          clipBehavior: Clip.none,
          itemCount: itemCount,
          separatorBuilder: (_, _) => SizedBox(width: gap),
          itemBuilder: (context, i) => CarouselFocusItem(
            index: i,
            child: SizedBox(width: side, child: itemBuilder(context, i)),
          ),
        );
      },
    ),
  );
}
