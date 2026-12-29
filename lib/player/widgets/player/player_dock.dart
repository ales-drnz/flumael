import 'dart:math' as math;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/widgets/player/player_volume.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/reachable.dart';
import 'package:material_ui/material_ui.dart';

/// A page's place among the docked player's tools.
typedef PlayerDockPage = ({IconData icon, Widget place});

/// The docked player's tools: its pages in a pill, and the volume in a circle
/// beside it, or under it where it is upright. While the volume is a slider
/// the pages draw in to one circle, the way back to them.
class PlayerDock extends StatelessWidget {
  final Axis axis;
  final List<PlayerDockPage> pages;

  /// Which of [pages] is shown; null where none is.
  final int? selected;

  /// The pill of the page shown was let go on another.
  final ValueChanged<int>? onDrag;

  const PlayerDock({
    super.key,
    this.axis = Axis.horizontal,
    required this.pages,
    this.selected,
    this.onDrag,
  });

  static const double _circle = DockPill.height;
  static const double _gap = 8;

  /// How tall it is upright.
  static double uprightFor(int pages) =>
      _circle +
      (pages == 0 ? 0 : _gap + DockPill.uprightFor(pages, chosen: false));

  @override
  Widget build(BuildContext context) => axis == Axis.vertical
      ? SizedBox(
          width: _circle,
          height: uprightFor(pages.length),
          child: _row(uprightFor(pages.length)),
        )
      : SizedBox(
          height: _circle,
          child: LayoutBuilder(builder: (context, c) => _row(c.maxWidth)),
        );

  Widget _row(double whole) {
    final lying = axis == Axis.horizontal;
    final length = whole - _circle - _gap;
    return VolumeMorph(
      axis: axis,
      length: length,
      builder: (context, swell, volume) {
        final slider = _circle + math.max(0, length - _circle) * swell.open;
        final pill = math.max(_circle, whole - _gap - slider);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (pages.isNotEmpty)
              Positioned(
                left: 0,
                top: 0,
                width: lying ? pill : _circle,
                height: lying ? _circle : pill,
                child: _pages(context, pill, swell),
              ),
            Positioned(
              right: 0,
              bottom: 0,
              width: lying ? slider : _circle,
              height: lying ? _circle : slider,
              child: volume,
            ),
          ],
        );
      },
    );
  }

  Widget _pages(BuildContext context, double pill, VolumeSwell swell) {
    final open = swell.open;
    // The glyphs are gone before the pill has no more room for them.
    final glyphs = (1 - open * 2.4).clamp(0.0, 1.0);
    final back = ((open - 0.45) * 2.2).clamp(0.0, 1.0);
    final least = DockPill.lyingFor(pages.length, chosen: false);
    final room = math.max(pill, least);
    final lying = axis == Axis.horizontal;
    return ClipRRect(
      borderRadius: BorderRadius.circular(DockPill.corner),
      clipBehavior: open > 0 ? Clip.antiAlias : Clip.none,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Reachable(
            reachable: !swell.opened,
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: lying ? room : _circle,
              maxWidth: lying ? room : _circle,
              minHeight: lying ? _circle : least,
              maxHeight: lying ? _circle : least,
              child: DockPill(
                axis: axis,
                selected: selected,
                onDrag: onDrag,
                shown: glyphs,
                tools: [for (final page in pages) page.place],
              ),
            ),
          ),
          if (back > 0)
            Reachable(
              reachable: swell.opened,
              child: Opacity(
                opacity: back,
                child: Center(
                  child: DockAlone(
                    name: AppLocalizations.of(context).commonBack,
                    selected: selected != null,
                    onTap: swell.close,
                    glyph: (ink) =>
                        Icon(pages[selected ?? 0].icon, size: 24, color: ink),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
