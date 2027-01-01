import 'dart:async';

import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/notifications/app_notification.dart';
import 'package:flumael/shared/services/notifications/notification_backend.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_notifications.g.dart';

/// The system's notifications. Overridden in tests with a fake.
@Riverpod(keepAlive: true)
NotificationBackend notificationBackend(Ref ref) => LocalNotificationsBackend();

@immutable
class NotificationsState {
  /// The main switch.
  final bool enabled;
  final Map<NotificationGroup, bool> groups;
  final NotificationPermission permission;

  /// The system was asked for it.
  final bool asked;

  const NotificationsState({
    required this.enabled,
    required this.groups,
    this.permission = NotificationPermission.unknown,
    this.asked = false,
  });

  bool isOn(NotificationGroup g) => groups[g] ?? true;

  NotificationsState copyWith({
    bool? enabled,
    Map<NotificationGroup, bool>? groups,
    NotificationPermission? permission,
    bool? asked,
  }) => NotificationsState(
    enabled: enabled ?? this.enabled,
    groups: groups ?? this.groups,
    permission: permission ?? this.permission,
    asked: asked ?? this.asked,
  );

  @override
  bool operator ==(Object other) =>
      other is NotificationsState &&
      other.enabled == enabled &&
      mapEquals(other.groups, groups) &&
      other.permission == permission &&
      other.asked == asked;

  @override
  int get hashCode => Object.hash(
    enabled,
    Object.hashAllUnordered(groups.keys.where(isOn)),
    permission,
    asked,
  );
}

/// The app's notifications: the settings (Settings → Sharing), the
/// rule that decides whether one is shown, and the way back from a tap.
///
/// **A notification is shown only while Flumael is not in the foreground**
/// — in front of the app the same event is
/// already on screen (its sheet, its row). So [notify] can be called for
/// every event; it decides. The app reports the foreground with
/// [setForeground] (`NotificationEvents`, from the lifecycle).
@Riverpod(keepAlive: true)
class AppNotifications extends _$AppNotifications {
  static const String enabledPrefKey = 'notify_enabled';

  /// Whether the user was asked for the system's permission.
  static const String askedPrefKey = 'notify_asked';

  /// Whether the system itself was asked: it shows its question only once.
  static const String requestedPrefKey = 'notify_requested';

  final _responses = StreamController<NotificationResponse>.broadcast();
  bool _foreground = true;
  bool _started = false;

  // ignore: riverpod_lint/avoid_public_notifier_properties -- an event stream
  /// Taps on notifications and their buttons, for the app to act on.
  Stream<NotificationResponse> get responses => _responses.stream;

  @override
  NotificationsState build() {
    ref.onDispose(_responses.close);
    final prefs = ref.watch(sharedPreferencesProvider);
    return NotificationsState(
      enabled: prefs.getBool(enabledPrefKey) ?? true,
      groups: {
        for (final g in NotificationGroup.values)
          g: prefs.getBool(g.prefKey) ?? g.wasOn(prefs.getBool),
      },
      asked: prefs.getBool(requestedPrefKey) ?? false,
    );
  }

  /// Starts the system side once: names the Android channels and declares
  /// the buttons (both localized, so they come from the app's widgets).
  Future<void> start({
    required String Function(NotificationGroup) channelName,
    required Map<NotificationKind, List<NotificationAction>> buttons,
  }) async {
    if (_started) return;
    _started = true;
    final backend = ref.read(notificationBackendProvider);
    await backend.init(
      onResponse: (r) {
        if (!_responses.isClosed) _responses.add(r);
      },
      channelName: channelName,
      buttons: buttons,
    );
    await refreshPermission();
  }

  void setForeground(bool value) => _foreground = value;

  Future<void> refreshPermission() async {
    final p = await ref.read(notificationBackendProvider).permission();
    state = state.copyWith(permission: p);
  }

  Future<void> setEnabled(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(enabledPrefKey, value);
    state = state.copyWith(enabled: value);
    if (value && state.permission != NotificationPermission.granted) {
      await requestPermission();
    }
  }

  Future<void> setGroup(NotificationGroup group, bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(group.prefKey, value);
    state = state.copyWith(groups: {...state.groups, group: value});
  }

  /// Whether the moment has come to ask for the system's permission, with a
  /// reason first: the system asks only once. True once at most, and never
  /// where nothing is to be asked.
  Future<bool> takeFirstAsk() async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (!state.enabled || (prefs.getBool(askedPrefKey) ?? false)) return false;
    await refreshPermission();
    if (state.permission != NotificationPermission.denied) return false;
    // Two may have waited together.
    if (prefs.getBool(askedPrefKey) ?? false) return false;
    await prefs.setBool(askedPrefKey, true);
    return true;
  }

  Future<void> requestPermission() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(askedPrefKey, true);
    final p = await ref.read(notificationBackendProvider).requestPermission();
    await prefs.setBool(requestedPrefKey, true);
    state = state.copyWith(permission: p, asked: true);
  }

  /// The button of who wants them now: the system is asked while it still
  /// shows its question, and after that its settings are opened.
  Future<void> allow() async {
    final backend = ref.read(permissionBackendProvider);
    if (!state.asked || await backend.notificationsMayBeAsked()) {
      return requestPermission();
    }
    await backend.openSettings(SystemSettingsPage.notifications);
  }

  /// Shows [n] if the main switch and its group's are on and Flumael is not
  /// in the foreground. Returns whether it was handed to the system.
  bool notify(AppNotification n) {
    if (!state.enabled || _foreground || !state.isOn(n.kind.group)) {
      return false;
    }
    unawaited(ref.read(notificationBackendProvider).show(n));
    return true;
  }

  /// The "Test" button: shown whatever the foreground (the user is looking at
  /// Settings when they press it).
  void sendTest(AppNotification n) {
    unawaited(ref.read(notificationBackendProvider).show(n));
  }

  /// Takes back a notification whose question was answered in the app.
  void retract(AppNotification n) {
    unawaited(ref.read(notificationBackendProvider).cancel(n));
  }
}
