import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/widgets/room_library_switch.dart';
import 'package:flumael/navigation/widgets/shell_section.dart';
import 'package:flumael/navigation/widgets/sidebar_pins.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/shown_pins.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/dock_place.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The sidebar folded: its glyphs and the covers of what is pinned alone, each named
/// by a tooltip. The sections are in a pill, as in a phone's dock, and so are
/// the profile and the settings at the foot. The way back and the search stand
/// alone over them.
class SidebarRail extends ConsumerWidget {
  /// The shell branch on screen.
  final int branch;
  final bool canPop;

  /// The album or playlist whose page is on screen.
  final String? item;
  final VoidCallback onBack;
  final ValueChanged<int> onBranch;
  final void Function(MediaEntity item, CoverStart? cover) onPin;

  const SidebarRail({
    super.key,
    required this.branch,
    required this.canPop,
    required this.item,
    required this.onBack,
    required this.onBranch,
    required this.onPin,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final searching = ref.watch(globalSearchProvider.select((s) => s.open));
    final pinned = searching ? null : watchPinned(ref, item);
    final here = searching || pinned != null ? null : branch;
    final chosen = ShellSection.values
        .where((s) => s.branch == here)
        .firstOrNull;
    final server = ref.watch(currentServerIdProvider);
    final (name, color) = ref.watch(
      roomSettingsControllerProvider.select((s) => (s.displayName, s.color)),
    );
    Widget place(ShellSection s) => DockPlace(
      name: s.label(l10n),
      selected: s == chosen,
      onTap: () => onBranch(s.branch),
      glyph: (ink) => s == ShellSection.friends
          ? _FriendsGlyph(ink)
          : SectionGlyph(s, size: 24, color: ink),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        12 + MediaQuery.paddingOf(context).top,
        12,
        12,
      ),
      child: Column(
        children: [
          HeightFollow(
            child: !canPop
                ? null
                : Center(
                    heightFactor: 1,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: DockAlone(
                        name: l10n.commonBack,
                        onTap: onBack,
                        glyph: (ink) =>
                            Icon(AppIcons.chevron_left, size: 24, color: ink),
                      ),
                    ),
                  ),
          ),
          if (ref.watch(roomBrowseProvider.select((b) => b != null)))
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: RoomLibrarySwitch.alone(),
            ),
          DockAlone(
            name: l10n.navSearch,
            selected: searching,
            onTap: ref.read(globalSearchProvider.notifier).open,
            glyph: (ink) => Icon(AppIcons.search, size: 24, color: ink),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: SidebarPins(
              folded: true,
              selected: pinned,
              onOpen: onPin,
              builder:
                  (
                    item, {
                    required selected,
                    required over,
                    required onTap,
                    required landing,
                  }) => _Cover(
                    name: item.name,
                    selected: selected || over,
                    onTap: onTap,
                    child: landing(
                      CommonImage(
                        artwork: item.toArtworkRef(server),
                        placeholderIcon: entityIcon(item),
                        width: 40,
                        height: 40,
                      ),
                    ),
                  ),
              top:
                  // The covers stay where they are when none is chosen, and
                  // the pill shorter.
                  Container(
                    height: DockPill.uprightFor(
                      ShellSection.values.length,
                      chosen: true,
                    ),
                    margin: const EdgeInsets.only(bottom: 12),
                    alignment: Alignment.topCenter,
                    child: DockPill(
                      axis: Axis.vertical,
                      selected: chosen == null
                          ? null
                          : ShellSection.values.indexOf(chosen),
                      onDrag: (i) => onBranch(ShellSection.values[i].branch),
                      tools: [for (final s in ShellSection.values) place(s)],
                    ),
                  ),
            ),
          ),
          const SizedBox(height: FlumaelTokens.inlineGap),
          DockPill(
            axis: Axis.vertical,
            selected: switch (here) {
              profileBranch => 0,
              settingsBranch => 1,
              _ => null,
            },
            onDrag: (i) => onBranch(i == 0 ? profileBranch : settingsBranch),
            tools: [
              DockPlace(
                name: l10n.sidebarProfile(name),
                selected: here == profileBranch,
                onTap: () => onBranch(profileBranch),
                glyph: (_) => MyAvatar(name: name, color: color, size: 28),
              ),
              DockPlace(
                name: l10n.navSettings,
                selected: here == settingsBranch,
                onTap: () => onBranch(settingsBranch),
                glyph: (ink) => Icon(AppIcons.tune, size: 24, color: ink),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The friends' glyph, with one who is listening at its lower corner.
class _FriendsGlyph extends StatelessWidget {
  final Color ink;

  const _FriendsGlyph(this.ink);

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SectionGlyph(ShellSection.friends, size: 24, color: ink),
        PositionedDirectional(
          end: -6,
          bottom: -6,
          child: FriendsListening(
            surface: ink == t.onPrimary ? t.primary : t.surfaceContainerHigh,
            most: 1,
            size: 18,
          ),
        ),
      ],
    );
  }
}

/// The way to one of the pinned, without its words.
class _Cover extends StatelessWidget {
  final String name;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  const _Cover({
    required this.name,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Center(
        child: Tooltip(
          message: name,
          excludeFromSemantics: true,
          child: Pressable(
            onTap: onTap,
            selected: selected,
            semanticLabel: name,
            shape: const ControlShape.rounded(FlumaelShape.l),
            fill: selected ? t.secondaryContainer : null,
            opens: true,
            overlayColor: t.ink,
            child: SizedBox.square(
              dimension: DockPill.height,
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}
