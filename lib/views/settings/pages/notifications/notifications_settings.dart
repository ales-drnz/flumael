import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/app_notifications.dart';
import 'package:flumael/shared/services/notifications/app_notification.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/notifications/notification_events.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The main switch, the system's permission while it is missing, and a switch
/// for each [NotificationGroup].
abstract final class NotificationsSettings {
  /// Its one section, last in Settings → Sharing, or all of its own page on a
  /// phone, which has its [title] already. Watches through [ref].
  static List<Widget> parts(
    BuildContext context,
    WidgetRef ref, {
    bool title = true,
  }) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(appNotificationsProvider);
    final n = ref.read(appNotificationsProvider.notifier);
    final friends = ref.watch(
      friendsControllerProvider.select((s) => s.settings.enabled),
    );

    Widget group(NotificationGroup g, IconData icon, String description) =>
        SwitchRow(
          key: ValueKey(g.prefKey),
          leading: IconMark(icon),
          title: notificationGroupTitle(l10n, g),
          description: description,
          value: s.isOn(g),
          onChanged: s.enabled ? (v) => n.setGroup(g, v) : null,
        );

    return [
      SettingsSection(
        title: title ? l10n.settingsTabNotifications : null,
        rows: [
          SwitchRow(
            leading: const IconMark(AppIcons.notifications),
            title: l10n.notifyMainTitle,
            description: l10n.notifyMainDesc,
            value: s.enabled,
            onChanged: n.setEnabled,
          ),
          if (s.enabled && s.permission != NotificationPermission.granted)
            SettingRow(
              key: const ValueKey('notify_permission'),
              leading: const IconMark(AppIcons.verified_user),
              title: l10n.notifyPermissionTitle,
              description: s.permission == NotificationPermission.denied
                  ? l10n.notifyPermissionDenied
                  : l10n.notifyPermissionUnknown,
              control: Wrap(
                spacing: FlumaelTokens.inlineGap,
                runSpacing: FlumaelTokens.inlineGap,
                children: [
                  FlumaelButton(
                    label: l10n.notifyTest,
                    style: FlumaelButtonStyle.soft,
                    size: ControlSize.s,
                    onTap: () => n.sendTest(
                      AppNotification(
                        kind: NotificationKind.general,
                        tag: 'test',
                        title: 'Flumael',
                        body: l10n.notifyTestBody,
                      ),
                    ),
                  ),
                  FlumaelButton(
                    label: s.asked
                        ? l10n.permissionOpenSettings
                        : l10n.permissionGive,
                    style: FlumaelButtonStyle.soft,
                    size: ControlSize.s,
                    onTap: n.allow,
                  ),
                ],
              ),
            ),
          if (friends)
            group(
              NotificationGroup.friends,
              AppIcons.group,
              l10n.notifyGroupFriendsDesc,
            ),
          group(
            NotificationGroup.hostRoom,
            AppIcons.meeting_room,
            l10n.notifyGroupHostRoomDesc,
          ),
          group(
            NotificationGroup.guest,
            AppIcons.headphones,
            l10n.notifyGroupGuestDesc,
          ),
        ],
      ),
    ];
  }
}

/// Settings → Notifications, a page of its own only on a phone.
class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingsPage(
    title: AppLocalizations.of(context).settingsTabNotifications,
    sections: NotificationsSettings.parts(context, ref, title: false),
  );
}
