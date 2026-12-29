import 'package:flutter/foundation.dart';

/// What the user turns on and off, each a switch in Settings → Sharing and, on
/// Android, a channel of its own. [general] has no switch: it only follows the
/// main one.
enum NotificationGroup {
  friends,
  hostRoom,
  guest,
  general;

  /// SharedPreferences key of its switch.
  String get prefKey => 'notify_group_$name';

  /// Whether it was on when each kind had a switch of its own, given what is
  /// [stored] under a key: on if any of its kinds was.
  bool wasOn(bool? Function(String key) stored) {
    // The kinds each had, with what they were before a choice.
    final kinds = switch (this) {
      friends => const {
        'friendRequest': true,
        'friendAccepted': false,
        'friendJoinAsk': true,
        'friendRoomOpened': false,
      },
      hostRoom => const {
        'roomJoinRequest': true,
        'roomMemberJoined': false,
        'roomMemberLeft': false,
      },
      guest => const {
        'guestAnswer': true,
        'guestRoomEnded': true,
        'guestRemoved': true,
        'guestDropped': true,
      },
      general => const {'general': true},
    };
    return kinds.entries.any((k) => stored('notify_${k.key}') ?? k.value);
  }
}

/// Every kind of notification the app can send: what asks for an answer, and
/// what happens to the user directly. A new kind is a new value here, with its
/// group.
enum NotificationKind {
  friendRequest(NotificationGroup.friends),
  friendJoinAsk(NotificationGroup.friends),
  roomJoinRequest(NotificationGroup.hostRoom),
  guestAnswer(NotificationGroup.guest),
  guestRoomEnded(NotificationGroup.guest),
  guestRemoved(NotificationGroup.guest),
  guestDropped(NotificationGroup.guest),

  /// The "Test" button's notification.
  general(NotificationGroup.general);

  final NotificationGroup group;

  const NotificationKind(this.group);
}

/// A button inside a notification. [id] is what comes back when it is
/// pressed (see [AppNotification.payload]).
@immutable
class NotificationAction {
  final String id;
  final String label;

  const NotificationAction(this.id, this.label);
}

/// One notification. [tag] identifies the thing it is about (a request, a
/// friend): a second notification with the same kind and tag replaces the
/// first instead of piling up. [data] comes back with a tap or a button,
/// so the app can act on the right thing.
@immutable
class AppNotification {
  final NotificationKind kind;
  final String tag;
  final String title;
  final String body;
  final List<NotificationAction> actions;
  final String data;

  const AppNotification({
    required this.kind,
    required this.tag,
    required this.title,
    required this.body,
    this.actions = const [],
    this.data = '',
  });

  /// A stable id for the OS: the same kind and tag, the same id.
  int get id => Object.hash(kind.name, tag) & 0x7fffffff;

  /// What the OS gives back on a tap: the kind and the data.
  String get payload => '${kind.name}\u0001$data';

  static (NotificationKind, String)? parsePayload(String? payload) {
    if (payload == null) return null;
    final i = payload.indexOf('\u0001');
    if (i < 0) return null;
    final kind = NotificationKind.values
        .where((k) => k.name == payload.substring(0, i))
        .firstOrNull;
    return kind == null ? null : (kind, payload.substring(i + 1));
  }
}

/// A tap on a notification ([actionId] null) or on one of its buttons.
@immutable
class NotificationResponse {
  final NotificationKind kind;
  final String data;
  final String? actionId;

  const NotificationResponse(this.kind, this.data, this.actionId);

  @override
  String toString() => 'NotificationResponse($kind, $data, $actionId)';
}

/// Whether the system lets the app show notifications.
enum NotificationPermission { granted, denied, unknown }
