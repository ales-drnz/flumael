import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/storage/storage_usage.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/providers/app_notifications.dart';
import 'package:flumael/shared/providers/discord_presence.dart';
import 'package:flumael/shared/providers/language_controller.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/shared/services/discord/discord_sdk_client.dart';
import 'package:flumael/shared/services/notifications/app_notification.dart';
import 'package:flumael/shared/utils/format_bytes.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/icons/server_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/views/home/providers/home_settings_provider.dart';
import 'package:flumael/views/settings/pages/permissions/permissions_page.dart';
import 'package:flumael/views/settings/pages/servers/widgets/server_widgets.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Settings on a phone: the server in use, then a row for each page, in
/// groups. Under each name is how it is set now, so that many need not be
/// opened. Each row watches its own setting alone.
class SettingsList extends StatelessWidget {
  const SettingsList({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SettingsPage(
      title: l10n.navSettings,
      sections: [
        const SettingsSection(rows: [_ServerRow()]),
        SettingsSection(
          title: l10n.settingsGroupListening,
          rows: [
            _PageRow(
              icon: AppIcons.graphic_eq,
              title: l10n.settingsQualityTitle,
              route: 'settings_playback',
              now: _quality,
            ),
            _PageRow(
              icon: AppIcons.equalizer,
              title: l10n.settingsPlaybackSoundSection,
              route: 'settings_audio_effects',
              now: _sound,
            ),
          ],
        ),
        SettingsSection(
          title: l10n.settingsGroupSpace,
          rows: [
            _PageRow(
              icon: AppIcons.sd_card,
              title: l10n.settingsStorageTitle,
              route: 'settings_cache',
              now: _storage,
            ),
            _PageRow(
              icon: AppIcons.share,
              title: l10n.settingsSharingTitle,
              route: 'settings_sharing',
              now: _sharing,
            ),
          ],
        ),
        SettingsSection(
          title: l10n.settingsGroupApp,
          rows: [
            _PageRow(
              icon: AppIcons.palette,
              title: l10n.settingsLookTitle,
              route: 'settings_appearance',
              now: _look,
            ),
            _PageRow(
              icon: AppIcons.home,
              title: l10n.settingsTabHome,
              route: 'settings_home',
              now: _home,
            ),
            _PageRow(
              icon: AppIcons.notifications,
              title: l10n.settingsTabNotifications,
              route: 'settings_notifications',
              now: _notifications,
            ),
            if (systemAsksPermissions)
              _PageRow(
                icon: AppIcons.verified_user,
                title: l10n.permissionsTitle,
                route: 'settings_permissions',
                now: (_, l10n, ref) =>
                    l10n.permissionsNow(ref.watch(permissionsMissingProvider)),
              ),
            _PageRow(
              icon: AppIcons.info,
              title: l10n.settingsAboutTitle,
              route: 'settings_about',
              now: (_, l10n, _) => l10n.settingsAboutNow,
            ),
          ],
        ),
      ],
    );
  }

  static String _quality(BuildContext _, AppLocalizations l10n, WidgetRef ref) {
    final (wifi, mobile) = ref.watch(
      playbackSettingsControllerProvider.select(
        (s) => (s.wifiQuality, s.mobileQuality),
      ),
    );
    return l10n.settingsQualityNow(
      qualityStep(l10n, wifi),
      qualityStep(l10n, mobile),
    );
  }

  static String _sound(BuildContext _, AppLocalizations l10n, WidgetRef ref) {
    final (situation, effects) = ref.watch(
      playbackSettingsControllerProvider.select(
        (s) => (s.situation, activeEffectCount(s)),
      ),
    );
    return l10n.settingsEffectsCardSummary(
      situationLabel(l10n, situation),
      effects,
    );
  }

  static String? _storage(
    BuildContext context,
    AppLocalizations l10n,
    WidgetRef ref,
  ) {
    final usage = ref.watch(storageUsageProvider).value;
    if (usage == null || !usage.coversKnown) return null;
    return l10n.settingsStorageNow(
      formatBytes(
        usage.asked + usage.automatic + usage.covers,
        locale: Localizations.localeOf(context).toString(),
      ),
    );
  }

  static String _sharing(BuildContext _, AppLocalizations l10n, WidgetRef ref) {
    final (friends, private) = ref.watch(
      friendsControllerProvider.select(
        (s) => (s.settings.enabled, s.settings.privateSession),
      ),
    );
    final discord =
        DiscordSdkClient.available &&
        ref.watch(discordSettingsControllerProvider.select((d) => d.enabled));
    if (private && (friends || discord)) return l10n.friendsPrivateSession;
    return [
      l10n.settingsFriendsNow(friends ? 'yes' : 'no'),
      if (DiscordSdkClient.available)
        l10n.settingsDiscordNow(discord ? 'yes' : 'no'),
    ].join(', ');
  }

  static String _look(
    BuildContext context,
    AppLocalizations l10n,
    WidgetRef ref,
  ) => l10n.settingsLookNow(
    ref.watch(themeControllerProvider.select((s) => s.mode)).name,
    LanguageController.names[Localizations.localeOf(context).languageCode]!,
  );

  static String _home(BuildContext _, AppLocalizations l10n, WidgetRef ref) =>
      l10n.settingsHomeNow(
        ref.watch(
          homeSettingsControllerProvider.select(
            (s) => s.enabledSections.length,
          ),
        ),
      );

  static String _notifications(
    BuildContext _,
    AppLocalizations l10n,
    WidgetRef ref,
  ) {
    final (enabled, permission) = ref.watch(
      appNotificationsProvider.select((s) => (s.enabled, s.permission)),
    );
    return l10n.settingsNotificationsNow(
      !enabled
          ? 'off'
          : permission == NotificationPermission.denied
          ? 'missing'
          : 'on',
    );
  }
}

/// A page of the settings, and how it is set [now]; null while that is not
/// known yet.
class _PageRow extends ConsumerWidget implements SegmentRow {
  final IconData icon;
  final String title;
  final String route;
  final String? Function(BuildContext, AppLocalizations, WidgetRef) now;

  const _PageRow({
    required this.icon,
    required this.title,
    required this.route,
    required this.now,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingRow(
    leading: IconMark(icon),
    title: title,
    description: now(context, AppLocalizations.of(context), ref),
    onTap: () => context.pushNamed(route),
  );
}

/// The server in use, by its name, and the way to all of them.
class _ServerRow extends ConsumerWidget implements SegmentRow {
  const _ServerRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (server, none) = ref.watch(
      musicServiceControllerProvider.select(
        (s) => (s.value?.currentServer, s.value?.servers.isEmpty ?? true),
      ),
    );
    return SettingRow(
      leading: server == null
          ? const IconMark(AppIcons.dns)
          : ServerMark(server.type),
      title: server?.name ?? l10n.commonServer,
      description: server == null
          ? (none ? l10n.settingsServersAddSource : l10n.settingsNoServerNow)
          : [
              watchReach(l10n, ref, server).$1,
              ?serverDetailLine(l10n, ref, server),
            ].join(', '),
      onTap: () => context.pushNamed('settings_server'),
    );
  }
}
