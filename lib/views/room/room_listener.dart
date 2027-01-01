import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_notices.dart';
import 'package:flumael/shared/providers/app_notifications.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/views/notifications/notification_events.dart';
import 'package:flumael/views/room/room_add_sheet.dart';
import 'package:flumael/views/room/room_people.dart';
import 'package:flumael/views/room/room_request_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shows what a room has to tell the user, wherever they are in the app:
/// a device asking to join (to the host), a friend asking to listen
/// together, the room ending or the connection lost (to a guest). Sits in
/// the shell, above the pages.
class RoomListener extends ConsumerStatefulWidget {
  final Widget child;
  const RoomListener({super.key, required this.child});

  @override
  ConsumerState<RoomListener> createState() => _RoomListenerState();
}

class _RoomListenerState extends ConsumerState<RoomListener> {
  /// Requests already put in front of the host: each is shown once (it stays on
  /// the Together page after that).
  final Set<String> _shown = {};

  /// Friends' "listen with you" asks already shown, the same way.
  final Set<String> _asksShown = {};

  @override
  void initState() {
    super.initState();
    PlayerController.confirmLeaveRoom = _confirmLeave;
  }

  @override
  void dispose() {
    if (PlayerController.confirmLeaveRoom == _confirmLeave) {
      PlayerController.confirmLeaveRoom = null;
    }
    super.dispose();
  }

  /// "Leave the room?" before one's own music is played in a room: the
  /// host cannot play it, so playing it means leaving (Stay / Leave
  /// and play). Dismissing the sheet is staying.
  Future<bool> _confirmLeave(RoomLeavePrompt p) async {
    if (!mounted) return false;
    final l10n = AppLocalizations.of(context);
    final title = p.title;
    return showConfirmSheet(
      context,
      title: l10n.roomLeaveToPlayTitle,
      message: title == null || title.isEmpty
          ? l10n.roomLeaveToPlayBodyAny(p.hostName, p.roomName)
          : l10n.roomLeaveToPlayBody(p.hostName, title, p.roomName),
      confirmLabel: l10n.roomLeaveAndPlay,
      cancelLabel: l10n.roomStay,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A room opened for a friend gets the same name as one opened by hand.
    FriendsController.roomNameFor = AppLocalizations.of(
      context,
    ).roomDefaultName;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(friendsControllerProvider.select((s) => s.joinAsks), (_, asks) {
      _asksShown.retainAll({for (final a in asks) a.friendId});
      for (final a in asks) {
        if (_asksShown.add(a.friendId)) {
          unawaited(_showJoinAsk(a));
          break;
        }
      }
    });
    ref.listen(roomHostProvider.select((s) => s?.requests), (_, requests) {
      if (requests == null) {
        _shown.clear();
        return;
      }
      for (final r in requests) {
        if (_shown.add(r.id)) {
          unawaited(showRoomRequestSheet(context, r));
          break; // One at a time; the next shows when this one is answered.
        }
      }
    });
    ref.listen(roomNoticesProvider, (_, notice) {
      if (notice == null) return;
      ref.read(roomNoticesProvider.notifier).clear();
      // The same notice as a system notification, for when Flumael is not
      // in the foreground (AppNotifications decides).
      final n = roomNoticeNotification(AppLocalizations.of(context), notice);
      if (n != null) ref.read(appNotificationsProvider.notifier).notify(n);
      unawaited(_show(notice));
    });
    return widget.child;
  }

  /// "Marco wants to listen with you": Decline, or open this device's room
  /// and let them in. Dismissing the sheet is a no — the friend is waiting.
  Future<void> _showJoinAsk(FriendJoinAsk a) async {
    final l10n = AppLocalizations.of(context);
    final c = ref.read(friendsControllerProvider.notifier);
    final hosting = ref.read(roomHostProvider) != null;
    final picture = ref
        .read(friendsControllerProvider)
        .data
        .friend(a.friendId)
        ?.avatarKey;
    final open = await showFlumaelSheet<bool>(
      context,
      builder: (context) => _ClosesWhenAnswered(
        friendId: a.friendId,
        child: FlumaelSheetBody(
          title: l10n.friendsJoinAskTitle(a.name),
          message: hosting
              ? l10n.friendsJoinAskBodyHosting(a.name)
              : l10n.friendsJoinAskBody(a.name),
          body: Row(
            children: [
              RoomAvatar(
                name: a.name,
                color: a.color,
                size: 48,
                pictureKey: picture,
              ),
            ],
          ),
          actions: [
            FlumaelButton(
              label: l10n.roomDecline,
              style: FlumaelButtonStyle.soft,
              onTap: () => Navigator.pop(context, false),
            ),
            FlumaelButton(
              label: hosting
                  ? l10n.friendsJoinAskLetIn
                  : l10n.friendsJoinAskOpen,
              autofocus: true,
              onTap: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    );
    if (open == null &&
        !ref
            .read(friendsControllerProvider)
            .joinAsks
            .any((x) => x.friendId == a.friendId)) {
      // Answered from the notification: nothing more to do here.
      return;
    }
    if (open == true) {
      await c.acceptJoinAsk(a.friendId);
      if (ref.read(roomHostProvider) != null) {
        requestPlayerView(PlayerView.room);
      }
    } else {
      c.declineJoinAsk(a.friendId);
    }
  }

  Future<void> _show(RoomNotice n) async {
    final l10n = AppLocalizations.of(context);
    final hostName = ref.read(roomGuestProvider)?.host?.name ?? n.roomName;
    final snack = switch (n.kind) {
      RoomNoticeKind.leftToPlay => l10n.roomNoticeLeftToPlay(n.roomName),
      RoomNoticeKind.addedToRoom =>
        n.next ? l10n.roomAddedNext(n.count) : l10n.roomAddedToRoom(n.count),
      _ => null,
    };
    if (snack != null) {
      showAppMessage(ScaffoldMessenger.maybeOf(context), snack);
      return;
    }
    final (title, body) = switch (n.kind) {
      RoomNoticeKind.ended => (
        l10n.roomNoticeEndedTitle,
        l10n.roomNoticeEnded(n.roomName),
      ),
      RoomNoticeKind.removed => (
        l10n.roomNoticeRemovedTitle,
        l10n.roomNoticeRemoved(n.roomName),
      ),
      RoomNoticeKind.dropped => (
        l10n.roomNoticeDroppedTitle,
        l10n.roomNoticeDropped(n.roomName),
      ),
      RoomNoticeKind.refused => (
        l10n.roomNoticeDroppedTitle,
        l10n.roomNoticeNotReadmitted,
      ),
      RoomNoticeKind.unreachable => (
        l10n.roomNoticeDroppedTitle,
        l10n.roomUnreachable,
      ),
      RoomNoticeKind.ownTracksInRoom => (
        l10n.roomNoticeOwnTracksTitle,
        l10n.roomNoticeOwnTracks(hostName),
      ),
      RoomNoticeKind.trackRefused => (
        l10n.roomNoticeSilentTitle,
        l10n.roomNoticeTrackRefused(hostName),
      ),
      RoomNoticeKind.trackLate => (
        l10n.roomNoticeSilentTitle,
        l10n.roomNoticeTrackLate(hostName),
      ),
      RoomNoticeKind.notAllowed => (
        l10n.roomNotAllowedTitle(hostName),
        n.control
            ? l10n.roomNotAllowedControl(hostName)
            : l10n.roomNotAllowedAdd(hostName),
      ),
      RoomNoticeKind.leftToPlay || RoomNoticeKind.addedToRoom => ('', ''),
    };
    final canAdd =
        n.kind == RoomNoticeKind.ownTracksInRoom &&
        (ref.read(roomGuestProvider)?.permissions.add ?? false);
    await showFlumaelSheet<void>(
      context,
      builder: (context) => FlumaelSheetBody(
        title: title,
        message: body,
        actions: [
          if (n.back != null)
            FlumaelButton(
              label: l10n.commonOk,
              style: FlumaelButtonStyle.soft,
              onTap: () => Navigator.pop(context),
            )
          else if (canAdd)
            FlumaelButton(
              label: l10n.roomAddTracks,
              style: FlumaelButtonStyle.soft,
              onTap: () {
                Navigator.pop(context);
                openRoomAdd(this.context, ref);
              },
            ),
          if (n.back case final back?)
            FlumaelButton(
              label: l10n.roomRejoin,
              autofocus: true,
              onTap: () {
                Navigator.pop(context);
                ref.read(roomRejoinProvider.notifier).ask(back);
                requestPlayerView(PlayerView.room);
              },
            )
          else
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

/// Closes the "listen with you" sheet when its ask is gone: answered from
/// the notification, or withdrawn by the friend.
class _ClosesWhenAnswered extends ConsumerWidget {
  final String friendId;
  final Widget child;

  const _ClosesWhenAnswered({required this.friendId, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(
      friendsControllerProvider.select(
        (s) => s.joinAsks.any((a) => a.friendId == friendId),
      ),
    );
    return ClosesWhen(!pending, child: child);
  }
}
