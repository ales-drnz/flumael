import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/theme/flumael_rounded.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Rows one under the other as one shape in segments ([RowPlace]).
class RowGroup extends StatelessWidget {
  final List<Widget> children;

  /// Its outer corners, round the marks, buttons and switches of its rows.
  final double corner;

  const RowGroup({
    super.key,
    required this.children,
    this.corner = FlumaelShape.pane,
  });

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: FlumaelTokens.segmentGap,
    children: [
      for (final (i, child) in children.indexed)
        Segment(
          key: child.key == null ? null : ValueKey(('segment', child.key)),
          place: RowPlace.of(i, children.length),
          corner: corner,
          child: child,
        ),
    ],
  );
}

/// A row that draws its own slice of a [Segment]: a [HoverRow], and what is
/// made of one.
abstract interface class SegmentRow {}

/// One slice of a [RowGroup], or of any list built by hand.
///
/// A row that answers (a [SegmentRow]) draws the slice itself, since its
/// corners follow the press. Behind anything else it is drawn here, with
/// [FlumaelTokens.rowInset] at both sides.
class Segment extends StatelessWidget {
  final RowPlace place;
  final double corner;
  final Widget child;

  const Segment({
    super.key,
    required this.place,
    this.corner = FlumaelShape.l,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final drawn = child is! SegmentRow;
    final fill = FillLevel.segment(context);
    final scope = _SegmentScope(
      place: place,
      corner: corner,
      fill: fill,
      drawn: drawn,
      child: FillLevel(surface: FillSurface.segment, child: child),
    );
    if (!drawn) return scope;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: fill,
        shape: RoundedBorder(borderRadius: place.corners(corner)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: FlumaelTokens.rowInset),
        child: scope,
      ),
    );
  }
}

class _SegmentScope extends InheritedWidget {
  final RowPlace place;
  final double corner;
  final Color fill;

  /// Whether the [Segment] has drawn itself.
  final bool drawn;

  const _SegmentScope({
    required this.place,
    required this.corner,
    required this.fill,
    required this.drawn,
    required super.child,
  });

  static _SegmentScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SegmentScope>();

  @override
  bool updateShouldNotify(_SegmentScope old) =>
      old.place != place ||
      old.corner != corner ||
      old.fill != fill ||
      old.drawn != drawn;
}

/// The frame of every row that answers.
///
/// With a [place], or in a [RowGroup], it is a segment of a list: filled,
/// its content [FlumaelTokens.rowInset] inside, its corners those of the
/// place and round while held or [chosen]. Without one it lies on the page:
/// its content stands on the page's line, and the fill under the pointer
/// hangs outside it.
class HoverRow extends StatelessWidget implements SegmentRow {
  final Widget child;
  final VoidCallback? onTap;
  final double minHeight;
  final EdgeInsets padding;
  final bool? selected;
  final FocusNode? focusNode;

  /// A fill of its own: a row being dragged, the playing track in its
  /// cover's colour.
  final Color? color;

  final RowPlace? place;

  /// The side of the picture the row starts with. The row is then as far
  /// from it at the side as above and below, so its corner and the
  /// picture's are concentric.
  final double? picture;

  /// The [picture] is a circle: the row's end is half a circle round it.
  final bool circle;

  const HoverRow({
    super.key,
    required this.child,
    this.onTap,
    this.minHeight = FlumaelTokens.rowMin,
    this.padding = const EdgeInsets.symmetric(vertical: 6),
    this.selected,
    this.focusNode,
    this.color,
    this.place,
    this.picture,
    this.circle = false,
  });

  @override
  Widget build(BuildContext context) {
    final scope = _SegmentScope.of(context);
    final place = this.place ?? scope?.place;
    final own = this.place != null || (scope != null && !scope.drawn);
    final chosen = selected ?? false;
    final t = FlumaelTokens.of(context);
    final start = picture == null
        ? FlumaelTokens.rowInset
        : (minHeight - picture!) / 2;

    // Round what it starts with, or as the group says.
    final corner = picture == null
        ? scope?.corner ?? FlumaelShape.l
        : circle
        ? minHeight / 2
        : FlumaelShape.l;
    final held = ControlShape.rounded(corner);

    final content = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      alignment: Alignment.centerLeft,
      padding: own
          ? padding.add(
              EdgeInsetsDirectional.only(
                start: start,
                end: FlumaelTokens.rowInset,
              ),
            )
          : padding,
      color: own ? null : color,
      child: child,
    );
    final shape = place == null || chosen
        ? held
        : ControlShape.corners(place.corners(corner));
    final fill = !own
        ? null
        : color ??
              (chosen
                  ? t.secondaryContainer
                  : scope?.fill ?? FillLevel.segment(context));
    if (onTap == null) {
      return own
          ? DecoratedBox(
              decoration: ShapeDecoration(color: fill, shape: shape.border),
              child: content,
            )
          : content;
    }
    return Pressable(
      onTap: onTap,
      focusNode: focusNode,
      selected: selected,
      pressedScale: 1,
      shape: shape,
      pressedShape: own ? held : null,
      fill: fill,
      overlayColor: t.ink,
      outset: own
          ? EdgeInsets.zero
          // As far out at the end: a row with a picture stands on a surface
          // that may be no wider.
          : EdgeInsets.symmetric(horizontal: start),
      child: content,
    );
  }
}

/// A lazy list in segments on the page's inset: [itemBuilder] is told each
/// row's place, and hands it to its row.
class SliverSegments extends StatelessWidget {
  final int itemCount;
  final Widget Function(BuildContext context, int index, RowPlace place)
  itemBuilder;

  const SliverSegments({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
    sliver: SliverList.separated(
      itemCount: itemCount,
      separatorBuilder: (_, _) =>
          const SizedBox(height: FlumaelTokens.segmentGap),
      itemBuilder: (context, i) =>
          itemBuilder(context, i, RowPlace.of(i, itemCount)),
    ),
  );
}
