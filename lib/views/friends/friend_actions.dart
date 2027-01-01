import 'dart:async';

import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/views/friends/block_person.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Listens with friend [id]: into their room, or asks them to open one. A sheet
/// waits while they decide; on success the player opens on Together.
Future<void> listenWithFriend(
  BuildContext context,
  WidgetRef ref,
  Friend friend,
) async {
  final l10n = AppLocalizations.of(context);
  final controller = ref.read(friendsControllerProvider.notifier);
  final hasRoom = ref.read(friendsControllerProvider).online[friend.id]?.room;
  final nav = Navigator.of(context, rootNavigator: true);
  var waiting = false;
  var answered = false;
  if (hasRoom == null) {
    waiting = true;
    unawaited(
      showFlumaelSheet<void>(
        context,
        builder: (context) => FlumaelSheetBody(
          title: l10n.friendsAskingTitle(friend.name),
          message: l10n.friendsAskingBody(friend.name),
          actions: [
            FlumaelButton(
              label: l10n.commonCancel,
              style: FlumaelButtonStyle.soft,
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ).whenComplete(() {
        waiting = false;
        // However it was closed: nobody waits for the answer any more.
        if (!answered) controller.cancelJoin(friend.id);
      }),
    );
  }
  final result = await controller.join(friend.id);
  answered = true;
  if (waiting && nav.mounted) nav.pop();
  if (!context.mounted) return;
  switch (result) {
    case FriendJoinResult.joined:
      requestPlayerView(PlayerView.room);
    case FriendJoinResult.cancelled:
      break;
    case FriendJoinResult.declined:
    case FriendJoinResult.unreachable:
    case FriendJoinResult.failed:
    case FriendJoinResult.inRoom:
      await showFlumaelSheet<void>(
        context,
        builder: (context) => FlumaelSheetBody(
          title: l10n.friendsJoinFailedTitle,
          message: switch (result) {
            FriendJoinResult.declined => l10n.friendsJoinDeclined(friend.name),
            FriendJoinResult.unreachable => l10n.friendsJoinUnreachable(
              friend.name,
            ),
            FriendJoinResult.inRoom => l10n.friendsJoinInRoom(friend.name),
            _ => l10n.friendsJoinFailed,
          },
          actions: [
            FlumaelButton(
              label: l10n.commonOk,
              autofocus: true,
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      );
  }
}

/// What can be decided about a friend, as a menu.
List<Widget> friendMenuItems(BuildContext context, WidgetRef ref, Friend f) {
  final l10n = AppLocalizations.of(context);
  final c = ref.read(friendsControllerProvider.notifier);
  final root = Navigator.of(context, rootNavigator: true).context;
  return [
    AppMenuItem(
      icon: AppIcons.headphones,
      label: f.canJoinWithoutAsking
          ? l10n.friendsJoinWithoutAskingOff
          : l10n.friendsJoinWithoutAskingOn,
      onPressed: () => c.setCanJoinWithoutAsking(f.id, !f.canJoinWithoutAsking),
    ),
    AppMenuItem(
      icon: f.hideMyActivity ? AppIcons.visibility : AppIcons.visibility_off,
      label: f.hideMyActivity
          ? l10n.friendsShowActivity
          : l10n.friendsHideActivity,
      onPressed: () => c.setHideMyActivity(f.id, !f.hideMyActivity),
    ),
    const AppMenuDivider(),
    AppMenuItem(
      icon: AppIcons.person_remove,
      label: l10n.friendsRemove,
      isDestructive: true,
      onPressed: () async {
        final ok = await showDestructiveConfirm(
          root,
          title: l10n.friendsRemoveConfirmTitle(f.name),
          message: l10n.friendsRemoveConfirmBody(f.name),
          confirmLabel: l10n.friendsRemove,
        );
        if (ok) c.remove(f.id);
      },
    ),
    AppMenuItem(
      icon: AppIcons.person_off,
      label: l10n.blockPerson,
      isDestructive: true,
      onPressed: () => unawaited(
        blockPerson(
          root,
          ref,
          id: f.id,
          name: f.name,
          color: f.color,
          device: f.device,
        ),
      ),
    ),
  ];
}
