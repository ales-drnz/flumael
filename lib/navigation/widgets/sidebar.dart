import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/widgets/room_library_switch.dart';
import 'package:flumael/navigation/widgets/shell_section.dart';
import 'package:flumael/navigation/widgets/sidebar_pins.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/shown_pins.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/flumael/dock_lines.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/dock_place.dart';
import 'package:flumael/shared/widgets/flumael/dock_ride.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flumael/views/library/providers/library_place.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flumael/views/search/search_field.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A desktop window's navigation: the search alone, with the way back beside it,
/// the sections in one shape with the ways into the Library's own, what the user
/// pinned, and at the foot the user's profile and the settings. It stands on the window's own ground.
class Sidebar extends ConsumerWidget {
  /// The shell branch on screen.
  final int branch;

  /// A page is open over the section's own.
  final bool canPop;

  /// The album or playlist whose page is on screen.
  final String? item;
  final VoidCallback onBack;
  final ValueChanged<int> onBranch;

  /// A section of the Library, with one filter on or none.
  final ValueChanged<int> onLibrary;

  /// The Library's section the page on screen belongs to, when it is not the
  /// section itself.
  final int? pageSection;
  final void Function(MediaEntity item, CoverStart? cover) onPin;

  const Sidebar({
    super.key,
    required this.branch,
    required this.canPop,
    required this.item,
    required this.onBack,
    required this.onBranch,
    this.pageSection,
    required this.onLibrary,
    required this.onPin,
  });

  /// Until the user drags it, and how far that goes.
  static const double width = 248;
  static const double least = 208;
  static const double most = 360;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // An artist's page is one of the artists, also from an album or the search.
    final int tab = pageSection ?? ref.watch(libraryTabProvider);
    final searching = ref.watch(globalSearchProvider.select((s) => s.open));
    // What the page on screen is: none of these under the search, a pinned
    // item's its own row's, every other one its section's.
    final pinned = searching ? null : watchPinned(ref, item);
    final here = searching || pinned != null ? null : branch;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        12 + MediaQuery.paddingOf(context).top,
        12,
        12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ref.watch(roomBrowseProvider.select((b) => b != null)))
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: RoomLibrarySwitch(),
            ),
          Row(
            children: [
              Expanded(
                child: searching
                    ? const SearchField(dense: true)
                    : const _SearchRow(),
              ),
              _Back(shown: canPop, onTap: onBack),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: SidebarPins(
              selected: pinned,
              onOpen: onPin,
              builder:
                  (
                    item, {
                    required selected,
                    required over,
                    required onTap,
                    required landing,
                  }) => _PinRow(
                    item: item,
                    selected: selected,
                    over: over,
                    onTap: onTap,
                    landing: landing,
                  ),
              top: _Sections(
                branch: here,
                tab: tab,
                onBranch: onBranch,
                onLibrary: onLibrary,
              ),
            ),
          ),
          _Foot(
            here: here,
            onProfile: () => onBranch(profileBranch),
            onSettings: () => onBranch(settingsBranch),
          ),
        ],
      ),
    );
  }
}

/// The sections, and under the Library its own while they are shown: the lines
/// of one dock, whose pill goes from any to any.
class _Sections extends ConsumerWidget {
  /// The section one is in; null where it is none of them.
  final int? branch;

  /// Which of the Library's.
  final int tab;
  final ValueChanged<int> onBranch;
  final ValueChanged<int> onLibrary;

  const _Sections({
    required this.branch,
    required this.tab,
    required this.onBranch,
    required this.onLibrary,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final room = ref.watch(activeRoomLibraryProvider);
    final open = ref.watch(_librarySectionsProvider);
    final sections = librarySections(
      AppLocalizations.of(context),
      playlists: room == null || room.playlists,
    );
    final here = ShellSection.values
        .where((s) => s.branch == branch)
        .firstOrNull;
    // A line is its section, or the number of one of the Library's. Open, it is
    // the Library's section that is chosen.
    final Object? chosen = here == ShellSection.library && open ? tab : here;
    Widget line(ShellSection s, {Widget Function(Color ink)? end}) => DockLine(
      id: s,
      child: _NavRow(
        section: s,
        selected: chosen == s,
        onTap: () => onBranch(s.branch),
        end: end,
      ),
    );
    return DockGround(
      padding: EdgeInsets.zero,
      child: DockLines(
        order: [
          for (final s in ShellSection.values) ...[
            s,
            if (s == ShellSection.library)
              for (var i = 0; i < sections.length; i++) i,
          ],
        ],
        selected: chosen,
        onDrag: (id) =>
            id is ShellSection ? onBranch(id.branch) : onLibrary(id as int),
        color: t.primary,
        child: Padding(
          padding: const EdgeInsets.all(DockPill.ring),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              line(ShellSection.home),
              const SizedBox(height: DockPill.ring),
              DockLine(
                id: ShellSection.library,
                child: _LibraryRow(
                  selected: chosen == ShellSection.library,
                  here: here == ShellSection.library,
                  open: open,
                  onTap: () => onBranch(ShellSection.library.branch),
                ),
              ),
              HeightFollow(
                child: !open
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(top: DockPill.ring),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 2 * _apart,
                          children: [
                            for (final (i, (label, icon)) in sections.indexed)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: _under,
                                ),
                                child: DockLine(
                                  id: i,
                                  child: _SubRow(
                                    label,
                                    icon: icon,
                                    selected: chosen == i,
                                    onTap: () => onLibrary(i),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: DockPill.ring),
              line(ShellSection.downloads),
              const SizedBox(height: DockPill.ring),
              line(
                ShellSection.friends,
                end: (ink) => FriendsListening(
                  surface: ink == t.onPrimary
                      ? t.primary
                      : t.surfaceContainerHigh,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// The column's lines: a row's glyph or picture starts at [_inset] and is
// [_glyph] wide, and every word stands at [_words]. Two rows are twice [_apart] apart.
const double _inset = 16;
const double _glyph = 24;
const double _words = _inset + _glyph + 12;
const double _apart = 2;

/// Where a glyph starts in a place, which itself stands a ring in: on the
/// column's line.
const double _inPlace = _inset - DockPill.ring;

/// How far in the pill of a section under the Library starts.
const double _under = 28;

/// Whether the Library's sections are shown under it, kept across launches.
final _librarySectionsProvider = NotifierProvider<_LibrarySections, bool>(
  _LibrarySections.new,
);

class _LibrarySections extends Notifier<bool> {
  static const _prefsKey = 'sidebar_library_open';

  @override
  bool build() =>
      ref.read(sharedPreferencesProvider).getBool(_prefsKey) ?? true;

  void toggle() {
    state = !state;
    ref.read(sharedPreferencesProvider).setBool(_prefsKey, state);
  }
}

/// The way back, a circle at the end of the search's line: there only while
/// there is a page to go back to. The search gives it the room.
class _Back extends StatelessWidget {
  final bool shown;
  final VoidCallback onTap;

  const _Back({required this.shown, required this.onTap});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: shown ? 1 : 0),
    duration: FlumaelMotion.move(context, FlumaelMotion.swapOut),
    curve: FlumaelMotion.curve,
    builder: (context, room, child) => room == 0
        ? const SizedBox.shrink()
        : ClipRect(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              widthFactor: room,
              child: Opacity(opacity: room, child: child),
            ),
          ),
    child: ExcludeFocus(
      excluding: !shown,
      child: ExcludeSemantics(
        excluding: !shown,
        child: IgnorePointer(
          ignoring: !shown,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: DockPill.ring),
            child: DockAlone(
              name: AppLocalizations.of(context).commonBack,
              onTap: onTap,
              glyph: (ink) =>
                  Icon(AppIcons.chevron_left, size: _glyph, color: ink),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The search at rest, a pill of its own over the places. The keys that open it
/// are in the list of shortcuts, not here.
class _SearchRow extends ConsumerWidget {
  const _SearchRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = SearchHint.of(context, ref);
    return DockAlone(
      name: name,
      words: true,
      onTap: ref.read(globalSearchProvider.notifier).open,
      glyph: (ink) => _Line(
        name,
        glyph: Icon(AppIcons.search, size: _glyph, color: ink),
        ink: ink,
        inset: _inset,
      ),
    );
  }
}

/// What a place with its name holds: its glyph, the name, and what stands at
/// the [end].
class _Line extends StatelessWidget {
  final String name;
  final Widget glyph;
  final Color ink;
  final bool strong;
  final Widget? end;
  final double inset;

  const _Line(
    this.name, {
    required this.glyph,
    required this.ink,
    this.strong = false,
    this.end,
    this.inset = _inPlace,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: inset),
    child: Row(
      children: [
        glyph,
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FlumaelTokens.text(
              14,
              color: ink,
              weight: strong ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        ?end,
      ],
    ),
  );
}

/// The frame of a pinned item's row: its fill opens behind the chosen one.
class _Row extends StatelessWidget {
  final bool selected;

  /// Something is held over it, to be let go there.
  final bool over;

  final VoidCallback onTap;
  final double height;
  final double start;

  final double radius;
  final Widget Function(BuildContext context, Color ink) builder;

  const _Row({
    required this.selected,
    this.over = false,
    required this.onTap,
    required this.height,
    required this.builder,
    required this.start,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final chosen = selected || over;
    final ink = chosen ? t.onSecondaryContainer : t.onSurfaceVariant;
    final row = Pressable(
      onTap: onTap,
      selected: selected,
      shape: ControlShape.rounded(radius),
      fill: chosen ? t.secondaryContainer : null,
      opens: true,
      overlayColor: ink,
      pressedScale: FlumaelTokens.pressLarge,
      child: Container(
        constraints: BoxConstraints(minHeight: height),
        padding: EdgeInsetsDirectional.only(start: start, end: _inset),
        child: ControlInk(color: ink, builder: builder),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: _apart),
      child: row,
    );
  }
}

class _NavRow extends StatelessWidget {
  final ShellSection section;
  final bool selected;

  /// Its name in bold.
  final bool? strong;
  final VoidCallback onTap;

  /// In the ink of the rest.
  final Widget Function(Color ink)? end;

  const _NavRow({
    required this.section,
    required this.selected,
    this.strong,
    required this.onTap,
    this.end,
  });

  @override
  Widget build(BuildContext context) {
    final name = section.label(AppLocalizations.of(context));
    return DockPlace(
      name: name,
      words: true,
      selected: selected,
      onTap: onTap,
      glyph: (ink) => _Line(
        name,
        glyph: SectionGlyph(section, size: _glyph, color: ink),
        ink: ink,
        strong: strong ?? selected,
        end: end?.call(ink),
      ),
    );
  }
}

/// The Library, and the arrow that hides or shows its sections.
class _LibraryRow extends ConsumerWidget {
  final bool selected;

  /// One of its pages is on screen.
  final bool here;
  final bool open;
  final VoidCallback onTap;

  const _LibraryRow({
    required this.selected,
    required this.here,
    required this.open,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return Stack(
      alignment: AlignmentDirectional.centerEnd,
      children: [
        _NavRow(
          section: ShellSection.library,
          selected: selected,
          strong: here,
          onTap: onTap,
        ),
        Padding(
          // Concentric with the place.
          padding: const EdgeInsetsDirectional.only(
            end: (DockPill.place - 32) / 2,
          ),
          child: AnimatedRotation(
            turns: open ? 0 : -0.25,
            duration: HeightFollow.time(context, open: open),
            curve: FlumaelMotion.curve,
            child: FlumaelIconButton(
              icon: AppIcons.keyboard_arrow_down,
              size: 32,
              color: DockCover.underOf(context) == DockUnder.whole
                  ? t.onPrimary
                  : t.inkMuted,
              tooltip: open
                  ? l10n.sidebarCollapseLibrary
                  : l10n.sidebarExpandLibrary,
              onTap: ref.read(_librarySectionsProvider.notifier).toggle,
            ),
          ),
        ),
      ],
    );
  }
}

/// A section of the Library, its glyph on the line of the words above it.
class _SubRow extends StatelessWidget {
  final String label;

  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SubRow(
    this.label, {
    required this.selected,
    required this.onTap,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) => DockPlace(
    name: label,
    words: true,
    selected: selected,
    onTap: onTap,
    height: 36,
    quiet: true,
    glyph: (ink) => _Line(
      label,
      glyph: Icon(icon, size: 20, color: ink),
      ink: ink,
      strong: selected,
      inset: _words - DockPill.ring - _under,
    ),
  );
}

/// One of the pinned: its cover and its name.
class _PinRow extends ConsumerWidget {
  final MediaEntity item;
  final bool selected;
  final bool over;
  final VoidCallback onTap;
  final Widget Function(Widget cover) landing;

  const _PinRow({
    required this.item,
    required this.selected,
    required this.over,
    required this.onTap,
    required this.landing,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Row(
    selected: selected,
    over: over,
    onTap: onTap,
    // The cover is as far from the side as from above and below, and its
    // corners are concentric with the row's.
    height: 44,
    start: 8,
    radius: FlumaelShape.l,
    builder: (context, ink) => Row(
      children: [
        landing(
          CommonImage(
            artwork: item.toArtworkRef(ref.watch(currentServerIdProvider)),
            placeholderIcon: entityIcon(item),
            width: 28,
            height: 28,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            item.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FlumaelTokens.text(
              14,
              color: ink,
              weight: selected || over ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Who the user is, which opens their profile, and the settings. A server
/// that does not answer is said under the name.
class _Foot extends ConsumerWidget {
  /// The shell branch on screen; null under the search.
  final int? here;
  final VoidCallback onProfile;
  final VoidCallback onSettings;

  static const double _picture = 28;

  /// The least width in which the name says something.
  static const double _named = 88;

  const _Foot({
    required this.here,
    required this.onProfile,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final (name, color) = ref.watch(
      roomSettingsControllerProvider.select((s) => (s.displayName, s.color)),
    );
    final server = ref.watch(
      musicServiceControllerProvider.select((s) => s.value?.currentServer),
    );
    final away =
        server != null && ref.watch(serverPingProvider(server)).value == false;
    final scaler = MediaQuery.textScalerOf(context);
    // Two lines of large text are taller than a place.
    final tall = math.max(
      DockPill.place,
      scaler.scale(14) * 1.5 + (away ? scaler.scale(12) * 1.5 : 0),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: DockGround(
        padding: EdgeInsets.zero,
        child: LayoutBuilder(
          builder: (context, c) {
            // The settings are a circle, and the profile has the rest.
            final wide = c.maxWidth - tall - 3 * DockPill.ring;
            final places = <DockRoom>[
              (start: DockPill.ring, width: wide),
              (start: wide + 2 * DockPill.ring, width: tall),
            ];
            // Made once: a step of the pill builds only what it goes over.
            final profile = _profile(t, l10n, name, color, away, wide);
            final settings = DockPlace(
              name: l10n.navSettings,
              selected: here == settingsBranch,
              onTap: onSettings,
              glyph: (ink) => Icon(AppIcons.tune, size: 24, color: ink),
            );
            return DockTrack(
              selected: switch (here) {
                profileBranch => 0,
                settingsBranch => 1,
                _ => null,
              },
              laid: (_, _) => places,
              thickness: tall,
              across: tall + 2 * DockPill.ring,
              color: t.primary,
              onDrag: (i) => i == 0 ? onProfile() : onSettings(),
              builder: (context, track) => SizedBox(
                height: tall + 2 * DockPill.ring,
                child: Stack(
                  children: [
                    ...track.pill(),
                    track.place(0, profile, reach: wide / 2 - DockPill.ring),
                    track.place(1, settings),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _profile(
    FlumaelTokens t,
    AppLocalizations l10n,
    String name,
    int color,
    bool away,
    double wide,
  ) => MergeSemantics(
    // Merged, or the button itself would have no name.
    child: Semantics(
      label: l10n.sidebarProfile(name),
      child: DockPlace(
        name: name,
        words: true,
        selected: here == profileBranch,
        onTap: onProfile,
        glyph: (ink) => Padding(
          // The picture is concentric with the place.
          padding: const EdgeInsets.symmetric(
            horizontal: (DockPill.place - _picture) / 2,
          ),
          child: Row(
            // The name stands on the line of the words.
            spacing: _words - DockPill.ring - (DockPill.place + _picture) / 2,
            children: [
              MyAvatar(name: name, color: color, size: _picture),
              if (wide >= _named)
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FlumaelTokens.text(
                            14,
                            color: ink,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (away)
                        Tooltip(
                          message: l10n.sidebarServerAway,
                          child: Text(
                            l10n.sidebarServerAway,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: FlumaelTokens.caption(
                              color: ink == t.onPrimary ? ink : t.danger,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
