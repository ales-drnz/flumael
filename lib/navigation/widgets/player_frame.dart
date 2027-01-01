import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/back_follow.dart';
import 'package:flumael/navigation/player_drag.dart';
import 'package:flumael/navigation/widgets/library_menu.dart';
import 'package:flumael/navigation/widgets/shell_section.dart';
import 'package:flumael/player/widgets/player/cover_flight.dart';
import 'package:flumael/player/widgets/player/track_travel.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/dock_place.dart';
import 'package:flumael/shared/widgets/flumael/dock_ride.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/library/widgets/selection_bar.dart';
import 'package:flumael/views/search/search_field.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The player's coloured field, from its place in the window ([docked]) to
/// the whole of it, following [expansion]: a wide window's pane, or a phone's
/// pill.
///
/// Both contents are laid out once at their own size and only cut by the
/// field's edge while it grows: the docked one fades out first, the open one
/// in after it.
class PlayerFrame extends StatefulWidget {
  /// 0 = [docked], 1 = [window].
  final Animation<double> expansion;

  /// The open player fades in over the window at its full size, and nothing
  /// grows (reduce motion).
  final bool fades;

  /// A back gesture took it from the whole window ([BackFollow.drawnIn]).
  final bool drawsIn;
  final Rect docked;
  final Size window;

  /// A pane at the window's right; else a pill floating over the page.
  final bool wide;
  final PlayerDrag drag;

  /// A phone's pill draws in with the dock under it (see [PhoneDock.compact]).
  final ValueListenable<bool> compact;

  /// Which of the two the keyboard and a screen reader reach.
  final bool open;
  final Widget dockedChild;
  final Widget openChild;

  /// How much of the docked pill is there: it goes as the keyboard comes up
  /// under a phone's search.
  final double shown;

  const PlayerFrame({
    super.key,
    required this.expansion,
    this.fades = false,
    this.drawsIn = false,
    required this.docked,
    required this.window,
    required this.wide,
    required this.drag,
    required this.compact,
    required this.open,
    required this.dockedChild,
    required this.openChild,
    this.shown = 1,
  });

  @override
  State<PlayerFrame> createState() => _PlayerFrameState();
}

class _PlayerFrameState extends State<PlayerFrame> {
  /// Carries the cover from one player to the other.
  late final CoverFlight _flight = CoverFlight(widget.expansion);

  /// The same for a phone's name and Play.
  late final PlayerTravel _travel = PlayerTravel(_flight);

  @override
  Widget build(BuildContext context) {
    final PlayerFrame(:wide, :open, :compact, :dockedChild, :openChild) =
        widget;
    _flight
      ..off = widget.fades
      ..lead = wide ? 0 : 0.7;
    _travel.toEnd = open;
    final t = FlumaelTokens.of(context);
    Widget reach(bool reachable, Widget child) => IgnorePointer(
      ignoring: !reachable,
      child: ExcludeFocus(
        excluding: !reachable,
        child: ExcludeSemantics(excluding: !reachable, child: child),
      ),
    );
    final alignment = wide ? Alignment.topRight : Alignment.topCenter;
    Widget at(Size size, Widget child) => OverflowBox(
      alignment: alignment,
      minWidth: size.width,
      maxWidth: size.width,
      minHeight: size.height,
      maxHeight: size.height,
      child: child,
    );
    Widget layer(CoverEnd end, Widget child) => TravelScope(
      travel: _travel,
      child: CoverFlightEnd(flight: _flight, end: end, child: child),
    );
    final dockedLayer = layer(
      CoverEnd.docked,
      reach(!open && widget.shown == 1, dockedChild),
    );
    final openLayer = layer(CoverEnd.open, reach(open, openChild));
    final corner = wide ? FlumaelShape.pane : FlumaelShape.xlPlus;
    return ValueListenableBuilder(
      valueListenable: compact,
      builder: (context, compact, _) => SpringTo.number(
        value: compact && !wide ? PhoneDock.compactScale : 1,
        spring: FlumaelSprings.calm,
        builder: (context, scale, _) =>
            _frame(t, corner, scale, at, dockedLayer, openLayer),
      ),
    );
  }

  Widget _frame(
    FlumaelTokens t,
    double corner,
    double scale,
    Widget Function(Size size, Widget child) at,
    Widget dockedLayer,
    Widget openLayer,
  ) {
    final PlayerFrame(
      :expansion,
      :fades,
      :drawsIn,
      :docked,
      :window,
      :wide,
      :drag,
      :shown,
    ) = widget;
    return AnimatedBuilder(
      animation: expansion,
      builder: (context, _) {
        final value = expansion.value;
        final fading = fades && value > 0;
        final e = fading ? 1.0 : value;
        // Round until it is nearly the window.
        final round = corner * (1 - e * e * e);
        final radius = BorderRadius.circular(round);
        final rect = Rect.lerp(docked, Offset.zero & window, e)!;
        final moves = value > 0 && value < 1 && !fades;
        final flying = moves
            ? FlyingCover(
                key: const ValueKey('flying'),
                flight: _flight,
                corner: round,
                side: wide ? 720 : window.width * 1.35,
                slides: !wide,
              )
            : const SizedBox.shrink(key: ValueKey('landed'));
        return Positioned.fromRect(
          rect: rect,
          // Full size again as it opens.
          child: Transform.scale(
            scale: drawsIn && !fading ? BackFollow.drawnIn(value) : 1,
            child: Transform.scale(
              scale: 1 - (1 - scale) * (1 - e.clamp(0.0, 1.0)),
              alignment: Alignment.topLeft,
              origin: PhoneDock.scaleOrigin(docked) - rect.topLeft,
              child: RepaintBoundary(
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: systemOverlayFor(t),
                  child: GestureDetector(
                    onVerticalDragUpdate: (d) =>
                        drag.dragBy(d.primaryDelta ?? 0),
                    onVerticalDragEnd: (d) =>
                        drag.dragEnd(d.primaryVelocity ?? 0),
                    onVerticalDragCancel: drag.dragCancel,
                    child: Opacity(
                      opacity: fading
                          ? value
                          : shown + (1 - shown) * e.clamp(0, 1),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: t.ground,
                          borderRadius: radius,
                        ),
                        child: ClipRRect(
                          borderRadius: radius,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Opacity(
                                opacity: _dockedOpacity(e),
                                // Two waves never run at once.
                                child: TickerMode(
                                  enabled: e < 0.34,
                                  child: at(docked.size, dockedLayer),
                                ),
                              ),
                              // A phone's is under the open player, whose
                              // buttons and names stand on it; a wide one goes
                              // over the page beside it.
                              if (!wide) flying,
                              Opacity(
                                key: const ValueKey('open'),
                                // A phone's Play goes down to its place first.
                                opacity:
                                    (wide ? (e - 0.3) / 0.6 : (e - 0.45) / 0.45)
                                        .clamp(0.0, 1.0),
                                child: at(window, openLayer),
                              ),
                              if (wide)
                                flying
                              else if (moves)
                                TravellingTrack(_travel),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// What is docked is gone by a third of the way.
double _dockedOpacity(double expansion) => (1 - expansion * 3).clamp(0.0, 1.0);

/// A phone's dock, floating over the page: the player's pill ([playerRect],
/// which `PlayerFrame` draws and opens), and under it this, a pill that holds
/// the sections, each a circle, and the search in a circle of its own beside
/// it; the section the page is in is long and in the app's colour. Searching,
/// the search's circle grows into the field, and the pill draws in to a circle
/// with the section's glyph, the way back. All of it draws in together while
/// the page is read down ([compact]). It is flat: what keeps it apart
/// from the page is that it fades out behind them ([DockFade]). Both fade as
/// the player opens.
class PhoneDock extends StatelessWidget {
  final Animation<double> expansion;

  /// Null in the settings and in the profile.
  final ShellSection? section;
  final bool searching;

  /// Songs are picked: what they can do is over it ([SelectionBar]).
  final bool picking;

  /// The page was last scrolled down: the dock gives it some room.
  final ValueListenable<bool> compact;
  final ValueChanged<ShellSection> onSection;
  final VoidCallback onSearch;

  /// Straight to one of the Library's own sections.
  final ValueChanged<int> onLibrary;
  final ValueChanged<MediaEntity> onPlaylist;

  /// Closes the search: the section's glyph beside the field.
  final VoidCallback onBack;

  const PhoneDock({
    super.key,
    required this.expansion,
    required this.section,
    required this.searching,
    required this.picking,
    required this.compact,
    required this.onSection,
    required this.onSearch,
    required this.onBack,
    required this.onLibrary,
    required this.onPlaylist,
  });

  /// The player's own, which holds a line more than a dock's glyphs.
  static const double pill = 64;

  /// The sections and the search are as every other dock ([DockPill]).
  static const double bar = DockPill.height;
  static const double _ring = DockPill.ring;
  static const double _place = DockPill.place;

  /// Where a field's words start: the glyph is in the middle of the circle it
  /// grew from, and as far from them as in any field.
  static const double _words = bar / 2 + 12 + FlumaelTokens.controlGap;
  static const double compactScale = 0.86;
  static const double gap = 8;
  static const double _side = 16;
  static const double _bottom = 24;

  /// On a window wider than a phone it stays a phone's, in the middle.
  static const double _maxWidth = 560;

  /// The dock's texts grow with the reader's size only as far as they fit.
  static const double maxTextScale = 1.3;

  /// How much of the window's bottom it takes: a page's bottom padding. The
  /// keyboard comes over it, and moves it only under its own search.
  static double heightFor(BuildContext context) =>
      pill +
      gap +
      bar +
      math.max(_bottom, MediaQuery.viewPaddingOf(context).bottom);

  static Rect playerRect(BuildContext context, Size window) {
    final safe = MediaQuery.viewPaddingOf(context);
    final left = math.max(_side, safe.left);
    final room = window.width - left - math.max(_side, safe.right);
    final width = math.min(room, _maxWidth);
    return Rect.fromLTWH(
      left + (room - width) / 2,
      window.height - heightFor(context),
      width,
      pill,
    );
  }

  static Rect sectionsRect(BuildContext context, Size window) {
    final player = playerRect(context, window);
    return Rect.fromLTWH(player.left, player.bottom + gap, player.width, bar);
  }

  /// The point the two pills draw in to, the middle of the dock's foot, so
  /// that they stay one thing and keep their distance.
  static Offset scaleOrigin(Rect player) =>
      player.bottomCenter + const Offset(0, gap + bar);

  static const Animatable<double> _fade = Animatable.fromCallback(
    _dockedOpacity,
  );

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return FadeTransition(
      opacity: expansion.drive(_fade),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: maxTextScale,
        child: ValueListenableBuilder(
          valueListenable: compact,
          // Only painted smaller: the page's own room stays the same.
          builder: (context, compact, child) => SpringTo.number(
            value: compact ? compactScale : 1,
            spring: FlumaelSprings.calm,
            builder: (context, scale, child) => Transform.scale(
              scale: scale,
              alignment: Alignment.bottomCenter,
              child: child,
            ),
            child: child,
          ),
          // Heard as one thing, and not mixed with the player over it.
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _reach(!picking, _places(l10n, t)),
                const SelectionBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The places, and what they are while the search is open: its circle grows
  /// into the field, and the pill draws in to the section's circle.
  Widget _places(AppLocalizations l10n, FlumaelTokens t) {
    // Built once: the springs only place them.
    final places = (
      sections: [for (final s in ShellSection.values) _sectionPlace(l10n, s)],
      back: _back(l10n, section),
      search: _reach(
        !searching,
        DockAlone(
          name: l10n.navSearch,
          onTap: onSearch,
          size: null,
          glyph: (_) => const SizedBox.shrink(),
        ),
      ),
      glyph: Icon(AppIcons.search, size: 24, color: t.onSurface),
    );
    return LayoutBuilder(
      builder: (context, c) => SpringTo.number(
        value: searching ? 1 : 0,
        spring: FlumaelSprings.calm,
        builder: (context, value, _) {
          final v = value.clamp(0.0, 1.0);
          final wide = c.maxWidth - bar - gap;
          double to(double from, double end) => from + (end - from) * v;
          return Stack(
            children: [
              PositionedDirectional(
                start: 0,
                width: to(wide, bar),
                top: 0,
                bottom: 0,
                child: _sections(places.sections, places.back, t, wide, v),
              ),
              PositionedDirectional(
                start: to(wide + gap, bar + gap),
                width: to(bar, wide),
                top: 0,
                bottom: 0,
                child: _search(places.search, places.glyph, v, wide),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sections(
    List<Widget> places,
    Widget back,
    FlumaelTokens t,
    double wide,
    double v,
  ) {
    // The others are gone before the pill has drawn in.
    final others = (1 - v * 2.5).clamp(0.0, 1.0);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.surfaceContainerHigh,
        shape: const StadiumBorder(),
      ),
      child: ClipPath(
        clipper: const ShapeBorderClipper(shape: StadiumBorder()),
        child: DockTrack(
          selected: section?.index,
          laid: (chosen, open) =>
              DockPill.opening(wide, places.length, chosen, open),
          thickness: _place,
          across: bar,
          color: t.primary,
          onDrag: searching ? null : (i) => onSection(ShellSection.values[i]),
          builder: (context, track) => Stack(
            children: [
              ...track.pill(by: v, toStart: _ring, toLength: _place),
              for (final (i, s) in ShellSection.values.indexed)
                if (s == section)
                  track.place(
                    key: ValueKey(s),
                    i,
                    by: v,
                    toStart: _ring,
                    toLength: _place,
                    searching ? back : places[i],
                  )
                else if (others > 0)
                  track.place(
                    key: ValueKey(s),
                    i,
                    _reach(
                      !searching,
                      Opacity(opacity: others, child: places[i]),
                    ),
                  ),
              if (section == null && v > 0)
                track.at(
                  _ring,
                  _place,
                  _place,
                  _reach(searching, Opacity(opacity: v, child: back)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _reach(bool reachable, Widget child) => IgnorePointer(
    ignoring: !reachable,
    child: ExcludeSemantics(
      excluding: !reachable,
      child: ExcludeFocus(excluding: !reachable, child: child),
    ),
  );

  Widget _sectionPlace(AppLocalizations l10n, ShellSection s) {
    final place = DockPlace(
      name: s.label(l10n),
      selected: s == section,
      onTap: () => onSection(s),
      menu: s == ShellSection.library,
      glyph: (ink) => SectionGlyph(s, size: 24, color: ink),
    );
    return s == ShellSection.library
        ? LibraryMenu(
            onLibrary: onLibrary,
            onPlaylist: onPlaylist,
            child: place,
          )
        : place;
  }

  Widget _back(AppLocalizations l10n, ShellSection? s) => DockPlace(
    name: l10n.commonBack,
    onTap: onBack,
    glyph: (ink) => s == null
        ? Icon(AppIcons.arrow_back, size: 24, color: ink)
        : SectionGlyph(s, size: 24, color: ink),
  );

  /// The search's circle, or its field, at one width all along and cut by the
  /// pill: its glyph never moves in it.
  Widget _search(Widget circle, Widget glyph, double v, double field) => Stack(
    fit: StackFit.expand,
    children: [
      circle,
      if (searching || v > 0)
        // Still there while it closes, and the keyboard already gone.
        _reach(
          searching,
          ClipPath(
            clipper: const ShapeBorderClipper(shape: StadiumBorder()),
            child: Opacity(
              // The words wait for the room they need.
              opacity: ((v - 0.35) / 0.65).clamp(0.0, 1.0),
              child: OverflowBox(
                alignment: AlignmentDirectional.topStart,
                minWidth: field,
                maxWidth: field,
                child: const Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: _words,
                    end: _ring,
                  ),
                  child: SearchField(bare: true),
                ),
              ),
            ),
          ),
        ),
      // In the middle of the circle, and there in the field too.
      IgnorePointer(
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(width: bar, child: glyph),
        ),
      ),
    ],
  );
}

/// The page going into its own ground before it reaches the dock.
class DockFade extends StatelessWidget {
  final Color ground;

  /// How much of the player's pill is there over the sections'.
  final double player;

  const DockFade({super.key, required this.ground, this.player = 1});

  /// How far over the dock it starts, and how much of the ground it is at
  /// the middle of the player's pill and from the sections' down. Barely
  /// there: only what is between and under the pills goes.
  static const double _above = 16;
  static const double _middle = 0.45;
  static const double _end = 0.92;

  static double heightFor(BuildContext context) =>
      PhoneDock.heightFor(context) + _above;

  /// Over the keyboard, from the sections' pill down to its edge.
  static double heightOver(double player) =>
      _above +
      (PhoneDock.pill + PhoneDock.gap) * player +
      PhoneDock.bar +
      PhoneDock.gap;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, c) => _fade(c.maxHeight));

  Widget _fade(double height) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              ground.withValues(alpha: 0),
              ground.withValues(alpha: _middle),
              ground.withValues(alpha: _end),
              ground.withValues(alpha: _end),
            ],
            stops: [
              0,
              (_above + PhoneDock.pill / 2 * player) / height,
              (_above + (PhoneDock.pill + PhoneDock.gap) * player) / height,
              1,
            ],
          ),
        ),
      ),
    );
  }
}
