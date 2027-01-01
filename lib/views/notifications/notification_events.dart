import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/downloads/background_downloads.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_server.dart'
    show RoomJoinRequest;
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_notices.dart';
import 'package:flumael/shared/providers/app_notifications.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/services/notifications/app_notification.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/permissions/permission_words.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The ids of buttons inside a notification.
abstract final class NotificationButtons {
  static const String accept = 'accept';
  static const String decline = 'decline';
}

/// Starts the system's side of the notifications, once: before it nothing can
/// be shown, nor asked for.
Future<void> startNotifications(AppNotifications c, AppLocalizations l10n) =>
    c.start(
      channelName: (g) => notificationGroupTitle(l10n, g),
      buttons: {
        NotificationKind.friendJoinAsk: [
          NotificationAction(
            NotificationButtons.accept,
            l10n.friendsJoinAskOpen,
          ),
          NotificationAction(NotificationButtons.decline, l10n.roomDecline),
        ],
        NotificationKind.roomJoinRequest: [
          NotificationAction(NotificationButtons.accept, l10n.roomLetIn),
          NotificationAction(NotificationButtons.decline, l10n.roomDecline),
        ],
      },
    );

/// The name of a [NotificationGroup], as Settings and the Android channels
/// give it.
String notificationGroupTitle(AppLocalizations l10n, NotificationGroup g) =>
    switch (g) {
      NotificationGroup.friends => l10n.notifyGroupFriends,
      NotificationGroup.hostRoom => l10n.notifyGroupHostRoom,
      NotificationGroup.guest => l10n.notifyGroupGuest,
      NotificationGroup.general => l10n.notifyKindGeneral,
    };

/// The notification for a room notice a guest receives (the room closed,
/// they were removed, the connection was lost, the host declined), or null
/// for notices that are not notifications (a snackbar's worth).
AppNotification? roomNoticeNotification(AppLocalizations l10n, RoomNotice n) =>
    switch (n.kind) {
      RoomNoticeKind.ended => AppNotification(
        kind: NotificationKind.guestRoomEnded,
        tag: n.roomName,
        title: l10n.roomNoticeEndedTitle,
        body: l10n.roomNoticeEnded(n.roomName),
      ),
      RoomNoticeKind.removed => AppNotification(
        kind: NotificationKind.guestRemoved,
        tag: n.roomName,
        title: l10n.roomNoticeRemovedTitle,
        body: l10n.roomNoticeRemoved(n.roomName),
      ),
      RoomNoticeKind.dropped || RoomNoticeKind.unreachable => AppNotification(
        kind: NotificationKind.guestDropped,
        tag: n.roomName,
        title: l10n.roomNoticeDroppedTitle,
        body: l10n.roomNoticeDropped(n.roomName),
      ),
      RoomNoticeKind.refused => AppNotification(
        kind: NotificationKind.guestAnswer,
        tag: n.roomName,
        title: l10n.notifyGuestRefusedTitle(n.roomName),
        body: l10n.roomNoticeNotReadmitted,
      ),
      _ => null,
    };

/// Turns what happens with friends and rooms into notifications, and acts
/// on the answers (a tap, a button). Sits in the shell beside
/// `RoomListener`, which shows the same events inside the app; whether a
/// notification goes out is [AppNotifications.notify]'s call (only with the
/// app out of the foreground).
class NotificationEvents extends ConsumerStatefulWidget {
  final Widget child;

  const NotificationEvents({super.key, required this.child});

  @override
  ConsumerState<NotificationEvents> createState() => _NotificationEventsState();
}

class _NotificationEventsState extends ConsumerState<NotificationEvents> {
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<NotificationResponse>? _responses;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final c = ref.read(appNotificationsProvider.notifier);
    c.setForeground(
      WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
    );
    _lifecycle = AppLifecycleListener(
      onStateChange: (s) {
        c.setForeground(s == AppLifecycleState.resumed);
        // The system's settings may have changed it.
        if (s == AppLifecycleState.resumed) unawaited(c.refreshPermission());
      },
    );
    _responses = c.responses.listen(_onResponse);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final l10n = AppLocalizations.of(context);
    unawaited(
      startNotifications(ref.read(appNotificationsProvider.notifier), l10n),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_responses?.cancel());
    super.dispose();
  }

  /// Asks for the system's permission when notifications first have something
  /// to say: Friends turned on, a room opened or knocked at, a download that goes
  /// on out of sight.
  Future<void> _askOnce({bool downloads = false}) async {
    // One question at a time.
    if (!downloads) {
      await ref
          .read(permissionsProvider.notifier)
          .ask(SystemPermission.localNetwork);
      if (!mounted) return;
    }
    final c = ref.read(appNotificationsProvider.notifier);
    if (!await c.takeFirstAsk() || !mounted) return;
    final l10n = AppLocalizations.of(context);
    final yes = await showFlumaelSheet<bool>(
      context,
      builder: (context) => FlumaelSheetBody(
        title: l10n.notifyAskTitle,
        message: l10n.notifyAskLine(deviceKind(context)),
        body: RowGroup(
          children: [
            if (downloads)
              SettingRow(
                leading: const IconMark(AppIcons.download),
                title: l10n.notifyAskDownloadsRow,
                description: l10n.notifyAskDownloadsLine,
              ),
            SettingRow(
              leading: const IconMark(AppIcons.group),
              title: l10n.notifyGroupFriends,
              description: l10n.notifyAskFriends,
            ),
            SettingRow(
              leading: const IconMark(AppIcons.meeting_room),
              title: l10n.notifyGroupHostRoom,
              description: l10n.notifyAskRoom,
            ),
          ],
        ),
        actions: [
          // Apple wants its question to follow, and no other way out.
          if (defaultTargetPlatform == TargetPlatform.android)
            FlumaelButton(
              label: l10n.notifyAskLater,
              style: FlumaelButtonStyle.soft,
              onTap: () => Navigator.pop(context),
            ),
          FlumaelButton(
            label: l10n.settingsAddContinue,
            onTap: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    // Put away on an Apple device, it was read all the same.
    if (yes ?? defaultTargetPlatform != TargetPlatform.android) {
      await c.requestPermission();
    }
  }

  void _notify(AppNotification n) =>
      ref.read(appNotificationsProvider.notifier).notify(n);

  void _retract(AppNotification n) =>
      ref.read(appNotificationsProvider.notifier).retract(n);

  /// A tap or a button: answers the question, or opens where it happened.
  void _onResponse(NotificationResponse r) {
    if (!mounted) return;
    final accept = r.actionId == NotificationButtons.accept;
    final decline = r.actionId == NotificationButtons.decline;
    switch (r.kind) {
      case NotificationKind.friendJoinAsk:
        final friends = ref.read(friendsControllerProvider.notifier);
        if (decline) {
          friends.declineJoinAsk(r.data);
        } else if (accept) {
          unawaited(
            friends.acceptJoinAsk(r.data).then((_) {
              if (ref.read(roomHostProvider) != null) {
                requestPlayerView(PlayerView.room);
              }
            }),
          );
        }
      // A plain tap brings the app forward, where the question waits in
      // its sheet.
      case NotificationKind.roomJoinRequest:
        final host = ref.read(roomHostProvider.notifier);
        if (accept || decline) {
          host.decide(
            r.data,
            admit: accept,
            permissions:
                ref.read(roomHostProvider)?.joinPermissions ??
                RoomPermissions.listenOnly,
          );
        } else {
          requestPlayerView(PlayerView.room);
        }
      case NotificationKind.friendRequest:
        GoRouter.of(context).go('/friends?tab=requests');
      case NotificationKind.guestAnswer:
        if (ref.read(roomHostProvider) != null ||
            ref.read(roomGuestProvider)?.room != null) {
          requestPlayerView(PlayerView.room);
        }
      case NotificationKind.guestRoomEnded ||
          NotificationKind.guestRemoved ||
          NotificationKind.guestDropped ||
          NotificationKind.general:
        break;
    }
  }

  AppNotification _friendRequest(AppLocalizations l10n, FriendRequest r) =>
      AppNotification(
        kind: NotificationKind.friendRequest,
        tag: r.id,
        data: r.id,
        title: l10n.notifyFriendRequestTitle(r.name),
        body: r.device,
      );

  AppNotification _joinAsk(AppLocalizations l10n, FriendJoinAsk a) {
    final hosting = ref.read(roomHostProvider) != null;
    return AppNotification(
      kind: NotificationKind.friendJoinAsk,
      tag: a.friendId,
      data: a.friendId,
      title: l10n.friendsJoinAskTitle(a.name),
      body: hosting
          ? l10n.friendsJoinAskBodyHosting(a.name)
          : l10n.friendsJoinAskBody(a.name),
      actions: [
        NotificationAction(
          NotificationButtons.accept,
          hosting ? l10n.friendsJoinAskLetIn : l10n.friendsJoinAskOpen,
        ),
        NotificationAction(NotificationButtons.decline, l10n.roomDecline),
      ],
    );
  }

  AppNotification _joinRequest(AppLocalizations l10n, RoomJoinRequest r) =>
      AppNotification(
        kind: NotificationKind.roomJoinRequest,
        tag: r.id,
        data: r.id,
        title: l10n.roomWantsToJoin(r.name),
        body: r.device,
        actions: [
          NotificationAction(NotificationButtons.accept, l10n.roomLetIn),
          NotificationAction(NotificationButtons.decline, l10n.roomDecline),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    for (final starts in [
      friendsControllerProvider.select((s) => s.settings.enabled),
      roomHostProvider.select((s) => s != null),
      roomGuestProvider.select((s) => s != null),
    ]) {
      ref.listen(starts, (_, now) {
        if (now) unawaited(_askOnce());
      });
    }
    // Android shows them as a notification; iOS in a way of its own.
    ref.listen(backgroundDownloadsProvider, (_, begun) {
      if (begun && Platform.isAndroid) unawaited(_askOnce(downloads: true));
    });

    // Friend requests: new ones notify, answered ones are taken back.
    ref.listen(friendsControllerProvider.select((s) => s.data.incoming), (
      before,
      now,
    ) {
      final old = {for (final r in before ?? const <FriendRequest>[]) r.id};
      final current = {for (final r in now) r.id};
      for (final r in now) {
        if (!old.contains(r.id)) _notify(_friendRequest(l10n, r));
      }
      for (final r in before ?? const <FriendRequest>[]) {
        if (!current.contains(r.id)) _retract(_friendRequest(l10n, r));
      }
    });

    // "Wants to listen with you", with its buttons.
    ref.listen(friendsControllerProvider.select((s) => s.joinAsks), (
      before,
      now,
    ) {
      final old = {
        for (final a in before ?? const <FriendJoinAsk>[]) a.friendId,
      };
      final current = {for (final a in now) a.friendId};
      for (final a in now) {
        if (!old.contains(a.friendId)) _notify(_joinAsk(l10n, a));
      }
      for (final a in before ?? const <FriendJoinAsk>[]) {
        if (!current.contains(a.friendId)) _retract(_joinAsk(l10n, a));
      }
    });

    // Someone at the door of this device's room, with its buttons.
    ref.listen(roomHostProvider.select((s) => s?.requests), (before, now) {
      final was = before ?? const <RoomJoinRequest>[];
      final is_ = now ?? const <RoomJoinRequest>[];
      final old = {for (final r in was) r.id};
      final current = {for (final r in is_) r.id};
      for (final r in is_) {
        if (!old.contains(r.id)) _notify(_joinRequest(l10n, r));
      }
      for (final r in was) {
        if (!current.contains(r.id)) _retract(_joinRequest(l10n, r));
      }
    });

    // This device let into a room it asked to join.
    ref.listen(roomGuestProvider.select((s) => s?.phase), (before, now) {
      if (before == RoomGuestPhase.waiting && now == RoomGuestPhase.joined) {
        final room = ref.read(roomGuestProvider)?.room?.name ?? '';
        _notify(
          AppNotification(
            kind: NotificationKind.guestAnswer,
            tag: room,
            title: l10n.notifyGuestInTitle(room),
            body: l10n.notifyGuestInBody,
          ),
        );
      }
    });

    return widget.child;
  }
}
