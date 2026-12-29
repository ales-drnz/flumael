import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/dock_ride.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A place in a dock, a phone's, the player's or the sidebar's: a glyph alone
/// on the dock's ground, named for who holds or hears it; only the chosen one
/// has a fill, the pill that slides to it in a `DockPill`. As large as it is given, unless it
/// has its [words] beside the glyph.
class DockPlace extends StatelessWidget {
  final String name;

  /// It is where one is: in the primary colour.
  final bool selected;

  /// Pressed again it is left: said as on or off, and not as the chosen one.
  final bool toggles;
  final VoidCallback onTap;

  final Widget Function(Color ink) glyph;

  /// Held, it opens a menu and not its name.
  final bool menu;

  /// [glyph] draws the whole line, name and all: it needs no other name, and is
  /// as tall as a place at least.
  final bool words;

  /// The least height of a place with its words.
  final double height;

  /// Not chosen, it is in the quieter ink: a place under another.
  final bool quiet;

  const DockPlace({
    super.key,
    required this.name,
    this.selected = false,
    this.toggles = false,
    required this.onTap,
    required this.glyph,
    this.menu = false,
    this.words = false,
    this.height = DockPill.place,
    this.quiet = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final off = quiet ? t.onSurfaceVariant : t.onSurface;
    final ink = selected ? t.onPrimary : off;
    // There the fill is the dock's own pill.
    final riding = DockCover.inside(context);
    return Pressable(
      onTap: onTap,
      selected: !toggles && selected,
      toggled: toggles ? selected : null,
      semanticLabel: words ? null : name,
      pressedScale: words ? FlumaelTokens.pressLarge : null,
      shape: const ControlShape.pill(),
      // The pill stays one; what is on it draws in a little.
      pressedShape: riding ? null : const ControlShape.rounded(FlumaelShape.l),
      fill: selected && !riding ? t.primary : null,
      opens: true,
      overlayColor: ink,
      child: words
          ? ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: riding
                  ? DockGlyph(
                      on: t.onPrimary,
                      off: off,
                      words: true,
                      glyph: glyph,
                    )
                  : ControlInk(
                      color: ink,
                      builder: (context, ink) => glyph(ink),
                    ),
            )
          : Tooltip(
              message: name,
              triggerMode: menu ? TooltipTriggerMode.manual : null,
              child: SizedBox.expand(
                child: riding
                    ? DockGlyph(on: t.onPrimary, off: off, glyph: glyph)
                    : Center(
                        child: ControlInk(
                          color: ink,
                          builder: (context, ink) => glyph(ink),
                        ),
                      ),
              ),
            ),
    );
  }
}
