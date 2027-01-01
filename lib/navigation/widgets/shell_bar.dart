import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/widgets/bar_pill.dart';
import 'package:flumael/navigation/widgets/room_library_switch.dart';
import 'package:flumael/navigation/widgets/shell_section.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/dock_place.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flumael/views/friends/friends_screen.dart';
import 'package:flumael/views/search/search_over.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// At the top of a page where there is no sidebar, and scrolling with it: the
/// section's name, or the way back once a page is open over it; at its end the
/// settings and the user's profile, in a pill like the dock's. What stands
/// alone beside it, the way back, a room's library and a new friend, is a
/// circle as tall.
class ShellBar extends ConsumerWidget {
  /// Null in the settings and in the profile.
  final ShellSection? section;
  final bool settings;
  final bool profile;
  final bool canPop;
  final VoidCallback onBack;
  final VoidCallback onSettings;
  final VoidCallback onProfile;

  /// In place of the section's name.
  final String? name;

  /// The one pill of the bars of all the pages.
  final BarPills? pills;

  const ShellBar({
    super.key,
    this.name,
    this.pills,
    required this.section,
    required this.settings,
    required this.profile,
    required this.canPop,
    required this.onBack,
    required this.onSettings,
    required this.onProfile,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (name, color) = ref.watch(
      roomSettingsControllerProvider.select((s) => (s.displayName, s.color)),
    );
    final title =
        this.name ??
        (settings
            ? l10n.navSettings
            : profile
            ? l10n.navProfile
            : section?.label(l10n));

    final Widget bar = Row(
      spacing: FlumaelTokens.inlineGap,
      children: [
        Expanded(
          child: canPop
              ? Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: DockAlone(
                    name: l10n.commonBack,
                    onTap: onBack,
                    glyph: (ink) =>
                        Icon(AppIcons.chevron_left, size: 24, color: ink),
                  ),
                )
              : title == null
              ? const SizedBox.shrink()
              : Semantics(
                  header: true,
                  // Smaller where it does not fit, never cut.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: TitleText(title, role: TitleRole.page, maxLines: 1),
                  ),
                ),
        ),
        if (ref.watch(roomBrowseProvider.select((b) => b != null)))
          const RoomLibrarySwitch.alone(),
        if (section == ShellSection.friends && !canPop)
          const FriendsBarActions(),
        BarPill(
          pills: pills,
          selected: settings
              ? 0
              : profile
              ? 1
              : null,
          onDrag: (place) => place == 0 ? onSettings() : onProfile(),
          tools: [
            DockPlace(
              name: l10n.navSettings,
              selected: settings,
              onTap: onSettings,
              glyph: (ink) => Icon(AppIcons.tune, size: 24, color: ink),
            ),
            DockPlace(
              name: l10n.sidebarProfile(name),
              selected: profile,
              onTap: onProfile,
              glyph: (_) => MyAvatar(name: name, color: color, size: 28),
            ),
          ],
        ),
      ],
    );
    return BarRoom(child: bar);
  }
}
