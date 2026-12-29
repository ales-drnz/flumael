import 'dart:math' as math;

import 'package:flumael/shared/widgets/flumael/dock_ride.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Places (`DockPlace`) in one pill, as a phone's sections are in its dock:
/// the player's tools, and the sidebar's sections once it is folded. The
/// chosen one is long, and its fill is one pill that slides to it (`DockRide`):
/// the dock grows for it, or lying in a given width the others give it the room.
class DockPill extends StatelessWidget {
  final Axis axis;

  /// Which of [tools] is chosen; null where none is.
  final int? selected;
  final List<Widget> tools;

  /// The chosen place's pill was let go on another: what pressing that does.
  /// Null where it cannot be taken.
  final ValueChanged<int>? onDrag;

  /// The pill of more docks than this one: it says which place is chosen.
  final DockRide? ride;

  /// Lying, it is only as long as its places, as an upright one is.
  final bool hug;

  /// How much of the places is seen, while the dock draws in.
  final double shown;

  const DockPill({
    super.key,
    this.axis = Axis.horizontal,
    this.selected,
    this.onDrag,
    this.ride,
    this.hug = false,
    this.shown = 1,
    required this.tools,
  });

  /// Round the places, and between two of them. Every dock has these sizes.
  static const double ring = 6;

  /// A place's height, and its width where it is a circle: as small as a
  /// finger takes.
  static const double place = 44;
  static const double height = place + 2 * ring;

  /// Its corners, concentric with a place's.
  static const double corner = height / 2;

  /// How much longer the chosen place is, in every dock.
  static const double _more = 28;

  /// The height of an upright pill of [count] places.
  static double uprightFor(int count, {required bool chosen}) =>
      count * (place + ring) + ring + (chosen ? _more : 0);

  /// The width of a lying pill that is only as wide as its [count] places.
  static double lyingFor(int count, {required bool chosen}) =>
      uprightFor(count, chosen: chosen);

  /// The least the chosen place is where they are short of room: less would be
  /// an oval.
  static const double _least = place * 1.4;

  /// Where each of the places starts in [width], and how wide it is: circles
  /// [place] wide and the chosen one as long as in every dock, with the room
  /// that is left between them. The first and the last stand [ring] from the
  /// ends, as from the edges over and under them.
  static List<DockRoom> measure(double width, int count, int? selected) {
    final room = width - (count + 1) * ring;
    final others = selected == null ? count : count - 1;
    final chosen = selected == null
        ? 0.0
        : math.min(room, (room - others * place).clamp(_least, place + _more));
    final side = others == 0 ? 0.0 : math.min(place, (room - chosen) / others);
    final left = width - 2 * ring - chosen - others * side;
    final gap = count > 1 ? left / (count - 1) : 0.0;
    var x = count > 1 ? ring : ring + left / 2;
    return [
      for (var i = 0; i < count; i++)
        () {
          final long = i == selected ? chosen : side;
          final at = (start: x, width: long);
          x += long + gap;
          return at;
        }(),
    ];
  }

  /// The same with the chosen place [open] so far.
  static List<DockRoom> opening(
    double width,
    int count,
    int? selected,
    double open,
  ) {
    final none = measure(width, count, null);
    if (selected == null || open == 0) return none;
    final at = measure(width, count, selected);
    if (open == 1) return at;
    double mix(double a, double b) => a + (b - a) * open;
    return [
      for (var i = 0; i < count; i++)
        (
          start: mix(none[i].start, at[i].start),
          width: mix(none[i].width, at[i].width),
        ),
    ];
  }

  /// Where they are in a dock only as long as they are.
  List<DockRoom> _hugging(int? selected, double open) {
    var x = ring;
    return [
      for (var i = 0; i < tools.length; i++)
        () {
          final long = place + (i == selected ? _more * open : 0);
          final at = (start: x, width: long);
          x += long + ring;
          return at;
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    Widget track(DockLayout laid) => DockTrack(
      axis: axis,
      selected: selected,
      ride: ride,
      laid: laid,
      thickness: place,
      across: height,
      color: FlumaelTokens.of(context).primary,
      onDrag: onDrag,
      builder: (context, track) {
        final long =
            uprightFor(tools.length, chosen: false) + _more * track.frame.open;
        final upright = axis == Axis.vertical;
        return SizedBox(
          width: upright ? height : (hug ? long : double.infinity),
          height: upright ? long : height,
          child: Opacity(
            opacity: shown,
            child: Stack(
              children: [
                ...track.pill(),
                for (final (i, tool) in tools.indexed) track.place(i, tool),
              ],
            ),
          ),
        );
      },
    );
    return DockGround(
      padding: EdgeInsets.zero,
      child: hug || axis == Axis.vertical
          ? track(_hugging)
          : SizedBox(
              height: height,
              child: LayoutBuilder(
                builder: (context, c) => track(
                  (chosen, open) =>
                      opening(c.maxWidth, tools.length, chosen, open),
                ),
              ),
            ),
    );
  }
}

/// What stands alone beside a dock: one filled circle, as wide as the dock, or
/// with its [words] a pill as tall.
class DockAlone extends StatelessWidget {
  final String name;
  final VoidCallback onTap;

  /// Fills the circle itself; else it stands in the middle of the ground.
  final bool full;

  /// It is where one is: in the primary colour.
  final bool selected;

  /// [glyph] draws the whole line, name and all: it needs no other name.
  final bool words;

  /// As wide as the dock it is beside; null, as large as it is given.
  final double? size;
  final Widget Function(Color ink) glyph;

  const DockAlone({
    super.key,
    required this.name,
    required this.onTap,
    this.full = false,
    this.selected = false,
    this.words = false,
    this.size = DockPill.height,
    required this.glyph,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final ink = selected ? t.onPrimary : t.onSurface;
    final drawn = ControlInk(color: ink, builder: (context, ink) => glyph(ink));
    return Pressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: words ? null : name,
      pressedScale: words ? FlumaelTokens.pressLarge : null,
      shape: const ControlShape.pill(),
      pressedShape: const ControlShape.rounded(FlumaelShape.l),
      fill: full
          ? null
          : selected
          ? t.primary
          : t.surfaceContainerHigh,
      overlayColor: ink,
      child: words
          ? SizedBox(height: DockPill.height, child: drawn)
          : Tooltip(
              message: name,
              child: SizedBox(
                width: size ?? double.infinity,
                height: size ?? double.infinity,
                child: full ? drawn : Center(child: drawn),
              ),
            ),
    );
  }
}

/// What the places of a dock stand on, where they are not only glyphs too: the
/// sidebar's sections with their names, one under the other.
class DockGround extends StatelessWidget {
  final EdgeInsets padding;
  final Widget child;

  const DockGround({
    super.key,
    this.padding = const EdgeInsets.all(DockPill.ring),
    required this.child,
  });

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: FlumaelTokens.of(context).surfaceContainerHigh,
      borderRadius: BorderRadius.circular(DockPill.corner),
    ),
    child: Padding(padding: padding, child: child),
  );
}
