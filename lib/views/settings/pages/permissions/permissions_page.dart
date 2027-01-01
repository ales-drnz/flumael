import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/app_notifications.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/services/notifications/app_notification.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/permissions/permission_words.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Whether this system asks the user anything: Windows and Linux do not.
bool get systemAsksPermissions => switch (defaultTargetPlatform) {
  TargetPlatform.iOS || TargetPlatform.macOS || TargetPlatform.android => true,
  _ => false,
};

/// How many of them are not given.
final permissionsMissingProvider = Provider.autoDispose<int>((ref) {
  final all = ref.watch(permissionsProvider).values;
  final notifications = ref.watch(
    appNotificationsProvider.select((s) => s.permission),
  );
  return all.where((s) => !s.allowed).length +
      (notifications == NotificationPermission.granted ? 0 : 1);
});

/// What the system lets the app do, and the way to change it.
abstract final class PermissionsSettings {
  /// Last in Settings → Sharing, or all of its own page on a phone. Watches
  /// through [ref]; without the [notifications] where theirs are beside it.
  static List<Widget> parts(
    BuildContext context,
    WidgetRef ref, {
    bool notifications = true,
  }) {
    if (!systemAsksPermissions) return const [];
    final l10n = AppLocalizations.of(context);
    final all = ref.watch(permissionsProvider);
    final permissions = ref.read(permissionsProvider.notifier);
    final notify = ref.watch(appNotificationsProvider);

    SettingRow row({
      required IconData icon,
      required String title,
      required String description,
      required bool given,
      required bool asks,
      required VoidCallback onTap,
    }) => SettingRow(
      leading: IconMark(icon),
      title: title,
      description: description,
      short: given,
      control: given
          ? Icon(
              AppIcons.check_circle,
              color: FlumaelTokens.of(context).positive,
              semanticLabel: l10n.permissionGiven,
            )
          : FlumaelButton(
              label: asks ? l10n.permissionGive : l10n.permissionOpenSettings,
              style: FlumaelButtonStyle.soft,
              size: ControlSize.s,
              onTap: onTap,
            ),
    );

    SettingRow? of(SystemPermission p, IconData icon, String title, String d) {
      final status = all[p];
      if (status == null) return null;
      final blocked = status == PermissionStatus.blocked;
      return row(
        icon: icon,
        title: title,
        description: d,
        given: status.allowed,
        asks: !blocked,
        onTap: () => unawaited(
          blocked ? permissions.openSettings() : permissions.ask(p),
        ),
      );
    }

    final rows = [
      ?of(
        SystemPermission.localNetwork,
        AppIcons.wifi,
        l10n.permissionsNetwork,
        l10n.permissionsNetworkDesc,
      ),
      ?of(
        SystemPermission.audio,
        AppIcons.audio_file,
        l10n.permissionsMusic,
        l10n.permissionsMusicDesc,
      ),
      if (notifications)
        row(
          icon: AppIcons.notifications,
          title: l10n.settingsTabNotifications,
          description: l10n.permissionsNotificationsDesc,
          given: notify.permission == NotificationPermission.granted,
          asks: !notify.asked,
          onTap: () =>
              unawaited(ref.read(appNotificationsProvider.notifier).allow()),
        ),
    ];
    return [
      if (rows.isNotEmpty)
        SettingsSection(
          title: l10n.permissionsWhere(deviceKind(context)),
          rows: rows,
        ),
    ];
  }
}

/// Settings → Permissions, a page of its own only on a phone.
class PermissionsPage extends ConsumerWidget {
  const PermissionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingsPage(
    title: AppLocalizations.of(context).permissionsTitle,
    sections: PermissionsSettings.parts(context, ref),
  );
}
