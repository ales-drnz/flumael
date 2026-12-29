import 'dart:async';
import 'dart:io';

import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/notifications/app_notification.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    as fln;
// ignore: implementation_imports -- the package leaves its hints out of what it exports
import 'package:flutter_local_notifications_linux/src/model/hint.dart' as hint;
import 'package:path/path.dart' as p;

/// The system's notifications, behind an interface so the rules above them
/// (settings, foreground, routing) are testable without a platform.
abstract class NotificationBackend {
  /// [onResponse] gets taps and buttons. [channelName] names an Android
  /// channel for a group (shown in the system settings). [buttons] are the
  /// buttons of the kinds that have them: Apple platforms need them
  /// declared before the first notification.
  Future<void> init({
    required void Function(NotificationResponse) onResponse,
    required String Function(NotificationGroup) channelName,
    required Map<NotificationKind, List<NotificationAction>> buttons,
  });

  Future<void> show(AppNotification n);

  Future<void> cancel(AppNotification n);

  Future<NotificationPermission> permission();

  /// Asks the system (Android 13+, iOS, macOS); elsewhere granted.
  Future<NotificationPermission> requestPermission();
}

/// What launched the app, when the platform can say. Linux's implementation of
/// flutter_local_notifications has no `getNotificationAppLaunchDetails` (the
/// platform interface throws `UnimplementedError`), so it is not asked there
/// ([supported] false), and an `UnimplementedError` from any other platform
/// reads as "not launched by a notification", silently.
Future<T?> notificationLaunchDetails<T>(
  Future<T?> Function() read, {
  required bool supported,
}) async {
  if (!supported) return null;
  try {
    return await read();
  } on UnimplementedError {
    return null;
  }
}

/// [NotificationBackend] over flutter_local_notifications: Android
/// (NotificationCompat, one channel per group), iOS and macOS
/// (UserNotifications, a category per kind with buttons), Linux (the
/// desktop notification spec over D-Bus) and Windows (toasts).
class LocalNotificationsBackend implements NotificationBackend {
  final fln.FlutterLocalNotificationsPlugin _plugin =
      fln.FlutterLocalNotificationsPlugin();
  String Function(NotificationGroup) _channelName = (g) => g.name;
  bool _ready = false;

  /// Windows identifies the app's toasts by these; the GUID is Flumael's,
  /// minted once — never change it, or Windows sees a new app.
  static const String _windowsAppId = 'Flumael.Flumael';
  static const String _windowsGuid = '6f3a2c1e-8b4d-4e7a-9c2f-5d1b7e8a3f60';

  /// The menu entry's name, and its icon's: a desktop finds both by it.
  static const String linuxAppId = 'io.github.ales_drnz.flumael';

  /// The menu entry, said again beside the icon's name. Without it a desktop
  /// does not know whose the notification is: Plasma leaves the icon out
  /// beside the app's name, and files it under the other apps.
  static final List<hint.LinuxNotificationCustomHint<String>> linuxHints = [
    hint.LinuxNotificationCustomHint(
      name: 'desktop-entry',
      value: hint.LinuxHintStringValue(linuxAppId),
    ),
  ];

  /// Where `windows/CMakeLists.txt` puts the icon. A package from the Store
  /// shows its own.
  static String windowsIcon(String executable) => p.windows.join(
    p.windows.dirname(executable),
    'data',
    'icons',
    'notification.png',
  );

  @override
  Future<void> init({
    required void Function(NotificationResponse) onResponse,
    required String Function(NotificationGroup) channelName,
    required Map<NotificationKind, List<NotificationAction>> buttons,
  }) async {
    _channelName = channelName;
    void handle(fln.NotificationResponse r) {
      final parsed = AppNotification.parsePayload(r.payload);
      if (parsed == null) return;
      final action =
          r.notificationResponseType ==
              fln.NotificationResponseType.selectedNotificationAction
          ? r.actionId
          : null;
      onResponse(NotificationResponse(parsed.$1, parsed.$2, action));
    }

    // Categories carry the buttons on Apple platforms, declared up front:
    // one per kind that has buttons, opening the app (foreground).
    final darwin = fln.DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: [
        for (final MapEntry(key: kind, value: list) in buttons.entries)
          fln.DarwinNotificationCategory(
            kind.name,
            actions: [
              for (final a in list)
                fln.DarwinNotificationAction.plain(
                  a.id,
                  a.label,
                  options: {fln.DarwinNotificationActionOption.foreground},
                ),
            ],
          ),
      ],
    );
    try {
      await _plugin.initialize(
        settings: fln.InitializationSettings(
          android: const fln.AndroidInitializationSettings('ic_stat_flumael'),
          iOS: darwin,
          macOS: darwin,
          linux: fln.LinuxInitializationSettings(
            defaultActionName: 'Open',
            defaultIcon: fln.ThemeLinuxIcon(linuxAppId),
          ),
          windows: fln.WindowsInitializationSettings(
            appName: 'Flumael',
            appUserModelId: _windowsAppId,
            guid: _windowsGuid,
            iconPath: windowsIcon(Platform.resolvedExecutable),
          ),
        ),
        onDidReceiveNotificationResponse: handle,
      );
      _ready = true;
      await _dropOldChannels();
      // Launched by a tap while the app was closed.
      final launch = await notificationLaunchDetails(
        _plugin.getNotificationAppLaunchDetails,
        supported: !Platform.isLinux,
      );
      final r = launch?.notificationResponse;
      if ((launch?.didNotificationLaunchApp ?? false) && r != null) handle(r);
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'notifications', context: 'init');
    }
  }

  /// The channels of when each kind had its own: the system goes on listing
  /// them until they are deleted.
  Future<void> _dropOldChannels() async {
    if (!Platform.isAndroid) return;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          fln.AndroidFlutterLocalNotificationsPlugin
        >();
    for (final id in const [
      'friendRequest',
      'friendAccepted',
      'friendJoinAsk',
      'friendRoomOpened',
      'roomJoinRequest',
      'roomMemberJoined',
      'roomMemberLeft',
      'guestAnswer',
      'guestRoomEnded',
      'guestRemoved',
      'guestDropped',
    ]) {
      await android?.deleteNotificationChannel(channelId: id);
    }
  }

  @override
  Future<void> show(AppNotification n) async {
    if (!_ready) return;
    final actions = n.actions;
    final details = fln.NotificationDetails(
      android: fln.AndroidNotificationDetails(
        n.kind.group.name,
        _channelName(n.kind.group),
        importance: fln.Importance.high,
        priority: fln.Priority.high,
        category: fln.AndroidNotificationCategory.social,
        actions: [
          for (final a in actions)
            fln.AndroidNotificationAction(
              a.id,
              a.label,
              showsUserInterface: true,
            ),
        ],
      ),
      iOS: fln.DarwinNotificationDetails(
        categoryIdentifier: actions.isEmpty ? null : n.kind.name,
      ),
      macOS: fln.DarwinNotificationDetails(
        categoryIdentifier: actions.isEmpty ? null : n.kind.name,
      ),
      linux: fln.LinuxNotificationDetails(
        customHints: linuxHints,
        actions: [
          for (final a in actions)
            fln.LinuxNotificationAction(key: a.id, label: a.label),
        ],
      ),
      windows: fln.WindowsNotificationDetails(
        actions: [
          for (final a in actions)
            fln.WindowsAction(content: a.label, arguments: a.id),
        ],
      ),
    );
    try {
      await _plugin.show(
        id: n.id,
        title: n.title,
        body: n.body,
        notificationDetails: details,
        payload: n.payload,
      );
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'notifications', context: 'show');
    }
  }

  @override
  Future<void> cancel(AppNotification n) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: n.id);
    } catch (_) {
      // Best effort: Windows without package identity cannot cancel.
    }
  }

  @override
  Future<NotificationPermission> permission() async {
    if (!_ready) return NotificationPermission.unknown;
    try {
      if (Platform.isAndroid) {
        final a = _plugin
            .resolvePlatformSpecificImplementation<
              fln.AndroidFlutterLocalNotificationsPlugin
            >();
        final on = await a?.areNotificationsEnabled();
        return on == null
            ? NotificationPermission.unknown
            : (on
                  ? NotificationPermission.granted
                  : NotificationPermission.denied);
      }
      if (Platform.isIOS || Platform.isMacOS) {
        final options = Platform.isIOS
            ? await _plugin
                  .resolvePlatformSpecificImplementation<
                    fln.IOSFlutterLocalNotificationsPlugin
                  >()
                  ?.checkPermissions()
            : await _plugin
                  .resolvePlatformSpecificImplementation<
                    fln.MacOSFlutterLocalNotificationsPlugin
                  >()
                  ?.checkPermissions();
        if (options == null) return NotificationPermission.unknown;
        return options.isEnabled
            ? NotificationPermission.granted
            : NotificationPermission.denied;
      }
      // Linux and Windows ask nobody.
      return NotificationPermission.granted;
    } catch (_) {
      return NotificationPermission.unknown;
    }
  }

  @override
  Future<NotificationPermission> requestPermission() async {
    if (!_ready) return NotificationPermission.unknown;
    try {
      bool? ok;
      if (Platform.isAndroid) {
        ok = await _plugin
            .resolvePlatformSpecificImplementation<
              fln.AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      } else if (Platform.isIOS) {
        ok = await _plugin
            .resolvePlatformSpecificImplementation<
              fln.IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, sound: true);
      } else if (Platform.isMacOS) {
        ok = await _plugin
            .resolvePlatformSpecificImplementation<
              fln.MacOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, sound: true);
      } else {
        return NotificationPermission.granted;
      }
      if (ok == null) return await permission();
      return ok
          ? NotificationPermission.granted
          : NotificationPermission.denied;
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'notifications',
        context: 'permission',
      );
      return NotificationPermission.unknown;
    }
  }
}
