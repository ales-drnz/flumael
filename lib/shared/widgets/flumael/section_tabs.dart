import 'dart:math' as math;

import 'package:flumael/shared/widgets/flumael/dock_ride.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/section_change.dart';
import 'package:flumael/shared/widgets/flumael/touch_room.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The names of a page's sections, and the pill that slides under the one
/// shown. They close up to be all in sight; where they do not fit even so the
/// row scrolls sideways, a name cut at its end, and brings the chosen one into
/// view.
class SectionTabs extends StatefulWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  /// One per label: the sections are then tiles all alike, the icon over the
  /// word, sharing the page's width where they fit.
  final List<IconData>? icons;

  const SectionTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.icons,
  });

  @override
  State<SectionTabs> createState() => _SectionTabsState();
}

class _SectionTabsState extends State<SectionTabs> {
  late List<GlobalKey> _keys = _newKeys();

  List<GlobalKey> _newKeys() => [for (final _ in widget.labels) GlobalKey()];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(false));
  }

  @override
  void didUpdateWidget(SectionTabs old) {
    super.didUpdateWidget(old);
    if (old.labels.length != widget.labels.length) _keys = _newKeys();
    if (old.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(true));
    }
  }

  void _reveal(bool animate) {
    if (!mounted) return;
    final tab = _keys[widget.selected].currentContext;
    // Covered by a pushed page it is not laid out.
    if (tab == null || !(tab.findRenderObject()! as RenderBox).hasSize) return;
    // Only this row: `ensureVisible` would scroll the page's own too.
    Scrollable.of(tab).position.ensureVisible(
      tab.findRenderObject()!,
      alignment: 0.1,
      duration: animate
          ? FlumaelMotion.move(context, FlumaelMotion.swapIn)
          : Duration.zero,
      curve: FlumaelMotion.curve,
    );
  }

  static const double _tileLeast = 60;
  static const double _tileGap = 4;

  /// Each tile is as wide as its word needs when chosen, so every word has
  /// the same size and choosing one moves nothing; what is left of the page's
  /// width goes to all alike.
  Widget _tiles(List<IconData> icons) => LayoutBuilder(
    builder: (context, c) {
      final inset = PageInset.of(context);
      final widths = [
        for (final label in widget.labels)
          math.max(
            _tileLeast,
            _widthOf(context, label, _Tile.word(chosen: true)) + 2 * _Tile.side,
          ),
      ];
      final n = widths.length;
      final left =
          c.maxWidth -
          2 * inset -
          (n - 1) * _tileGap -
          widths.fold(0.0, (sum, w) => sum + w);
      final more = math.max(0.0, left / n);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: inset),
        child: Row(
          spacing: _tileGap,
          children: [
            for (final (i, label) in widget.labels.indexed)
              SizedBox(
                width: widths[i] + more,
                child: _Tile(
                  key: _keys[i],
                  icon: icons[i],
                  label: label,
                  selected: i == widget.selected,
                  onTap: () => widget.onSelected(i),
                ),
              ),
          ],
        ),
      );
    },
  );

  /// Beside a name: as much as there is room for.
  static const double _most = 16;
  static const double _least = 4;
  static const double _gap = 4;

  /// How much stands beside each of [names], and between two, in a page [room]
  /// wide between its edges and [inset] more to the window's.
  static ({double side, double gap}) _air(
    List<double> names,
    double room,
    double inset,
  ) {
    final n = names.length;
    final left = room - names.fold(0.0, (sum, w) => sum + w);
    final side = math.min(_most, left / (2 * n));
    if (side >= _least) {
      final over = n < 2 ? 0.0 : (left - 2 * n * side) / (n - 1);
      return (side: side, gap: math.min(_gap, over));
    }
    // Not all of them fit: the last in sight is cut well inside its name, or
    // the row would look whole.
    for (var side = _most; side >= 10; side--) {
      var x = 0.0;
      for (final name in names) {
        final seen = (room + inset - x - side) / name;
        if (seen > 0.25 && seen < 0.75) return (side: side, gap: _gap);
        x += name + 2 * side + _gap;
      }
    }
    return (side: _most, gap: _gap);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.icons case final icons?) return _tiles(icons);
    final t = FlumaelTokens.of(context);
    final inset = PageInset.of(context);
    final style = FlumaelTokens.titleM();
    final names = [
      for (final label in widget.labels) _widthOf(context, label, style),
    ];
    final tall = math.max(
      FlumaelTokens.controlM,
      MediaQuery.textScalerOf(context).scale(style.fontSize! * style.height!) +
          8,
    );
    return LayoutBuilder(
      builder: (context, c) {
        final (:side, :gap) = _air(names, c.maxWidth - 2 * inset, inset);
        var x = 0.0;
        final places = <DockRoom>[];
        for (final name in names) {
          places.add((start: x, width: name + 2 * side));
          x += name + 2 * side + gap;
        }
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: DockTrack(
            selected: widget.selected,
            laid: (_, _) => places,
            thickness: tall,
            across: tall,
            color: t.secondaryContainer,
            builder: (context, track) => SizedBox(
              width: x - gap,
              height: tall,
              child: Stack(
                children: [
                  ...track.pill(),
                  for (final (i, label) in widget.labels.indexed)
                    track.place(
                      i,
                      key: _keys[i],
                      reach: names[i] / 2,
                      Pressable(
                        onTap: () => widget.onSelected(i),
                        selected: i == widget.selected,
                        shape: const ControlShape.pill(),
                        overlayColor: t.ink,
                        child: DockGlyph(
                          on: t.onSecondaryContainer,
                          off: t.onSurfaceVariant,
                          glyph: (ink) => Text(
                            label,
                            maxLines: 1,
                            softWrap: false,
                            style: FlumaelTokens.titleM(color: ink),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// How wide [word] is on one line.
double _widthOf(BuildContext context, String word, TextStyle style) =>
    TitleText.widthOf(context, word, style).ceilToDouble();

/// A section as a tile: its icon over its word.
class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Tile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  /// Beside the word.
  static const double side = 6;

  static TextStyle word({required bool chosen, Color? color}) =>
      FlumaelTokens.text(
        13,
        color: color,
        weight: chosen ? FontWeight.w700 : FontWeight.w500,
        height: 18 / 13,
      );

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final ink = selected ? t.onSecondaryContainer : t.onSurfaceVariant;
    return Pressable(
      onTap: onTap,
      selected: selected,
      shape: ControlShape.rounded(
        selected ? FlumaelShape.lPlus : FlumaelShape.m,
      ),
      pressedShape: const ControlShape.rounded(FlumaelShape.s),
      fill: selected ? t.secondaryContainer : t.surfaceContainer,
      overlayColor: t.ink,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: side, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 24, color: ink),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: word(chosen: selected, color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// A page of a few sections under their [SectionTabs]; the shown one is
/// built, and takes the place of the one before under them ([SectionChange]);
/// bar and tabs scroll away with it ([PageScroll]).
class SectionedPage extends StatefulWidget {
  final List<(String label, WidgetBuilder builder)> sections;
  final int selected;
  final ValueChanged<int> onSelected;

  /// See [SectionTabs.icons].
  final List<IconData>? icons;

  /// At the end of the tabs' line, given the room between the page's edges:
  /// how the section shown is looked at. Null where it goes elsewhere.
  final Widget? Function(BuildContext context, double room)? tools;

  const SectionedPage({
    super.key,
    required this.sections,
    required this.selected,
    required this.onSelected,
    this.icons,
    this.tools,
  });

  @override
  State<SectionedPage> createState() => _SectionedPageState();
}

class _SectionedPageState extends State<SectionedPage> {
  final _head = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final SectionedPage(:sections, :selected, :onSelected, :icons) = widget;
    final tabs = SectionTabs(
      labels: [for (final (label, _) in sections) label],
      selected: selected,
      onSelected: onSelected,
      icons: icons,
    );
    return PageLead(
      headKey: _head,
      lead: Padding(
        padding: const EdgeInsets.only(bottom: FlumaelTokens.controlGap),
        child: TouchRoom(
          above: 0,
          under: 8,
          child: widget.tools == null
              ? tabs
              : LayoutBuilder(
                  builder: (context, c) {
                    final inset = PageInset.of(context);
                    final tools = widget.tools!(
                      context,
                      c.maxWidth - 2 * inset,
                    );
                    return Row(
                      children: [
                        Expanded(child: tabs),
                        if (tools != null)
                          Padding(
                            padding: EdgeInsetsDirectional.only(end: inset),
                            child: tools,
                          ),
                      ],
                    );
                  },
                ),
        ),
      ),
      child: SectionChange.pages(
        of: selected,
        place: selected,
        child: Builder(builder: sections[selected].$2),
      ),
    );
  }
}
