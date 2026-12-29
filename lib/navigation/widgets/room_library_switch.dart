import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Whose library the app browses while this device is a guest in a room:
/// the host's or its own. Nothing when there is no choice.
///
/// A row of the sidebar with the name; [RoomLibrarySwitch.alone], the picture
/// itself, in a phone's bar and over the folded sidebar's places.
class RoomLibrarySwitch extends ConsumerWidget {
  final bool _alone;

  const RoomLibrarySwitch({super.key}) : _alone = false;

  const RoomLibrarySwitch.alone({super.key}) : _alone = true;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final browse = ref.watch(roomBrowseProvider);
    if (browse == null) return const SizedBox.shrink();
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final source = ref.watch(roomLibrarySourceProvider);
    final me = ref.watch(
      roomSettingsControllerProvider.select((s) => (s.displayName, s.color)),
    );
    // The host's picture (it travels with the room) and this device's own.
    final hostPicture = ref.watch(
      roomGuestProvider.select((s) => s?.host?.avatarKey),
    );
    final host = source == LibrarySource.host;
    final name = host
        ? l10n.roomLibraryOf(browse.hostName)
        : l10n.roomLibraryMine;

    void pick(LibrarySource s) =>
        ref.read(roomLibraryModeProvider.notifier).select(s);

    Widget picture(double size) => host
        ? RoomAvatar(
            name: browse.hostName,
            color: browse.hostColor,
            size: size,
            pictureKey: hostPicture,
          )
        : MyAvatar(name: me.$1, color: me.$2, size: size);

    return MenuDrop(
      menuBuilder: (context) => [
        AppMenuItem(
          leading: RoomAvatar(
            name: browse.hostName,
            color: browse.hostColor,
            size: 32,
            pictureKey: hostPicture,
          ),
          label: l10n.roomLibraryOf(browse.hostName),
          subtitle: l10n.roomLibraryHostHint,
          selected: host,
          onPressed: () => pick(LibrarySource.host),
        ),
        AppMenuItem(
          leading: MyAvatar(name: me.$1, color: me.$2, size: 32),
          label: l10n.roomLibraryMine,
          subtitle: l10n.roomLibraryMineHint,
          selected: !host,
          onPressed: () => pick(LibrarySource.own),
        ),
      ],
      builder: (context, toggle) => _alone
          ? DockAlone(
              name: '$name, ${l10n.roomSwitchLibrary}',
              onTap: toggle,
              full: true,
              glyph: (_) => picture(DockPill.height),
            )
          : Pressable(
              onTap: toggle,
              semanticLabel: '$name, ${l10n.roomSwitchLibrary}',
              shape: const ControlShape.rounded(FlumaelTokens.radiusControl),
              overlayColor: t.ink,
              child: Tooltip(
                message: l10n.roomSwitchLibrary,
                child: Container(
                  height: FlumaelTokens.controlM,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: t.soft,
                    borderRadius: BorderRadius.circular(
                      FlumaelTokens.radiusControl,
                    ),
                  ),
                  child: Row(
                    children: [
                      picture(24),
                      const SizedBox(width: FlumaelTokens.inlineGap),
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FlumaelTokens.titleS(color: t.ink),
                        ),
                      ),
                      Icon(AppIcons.expand_more, size: 20, color: t.inkMuted),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
