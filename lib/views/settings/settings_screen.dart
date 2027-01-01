import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/section_tabs.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/views/settings/pages/appearance/appearance_settings_page.dart';
import 'package:flumael/views/settings/pages/home/home_settings_page.dart';
import 'package:flumael/views/settings/pages/info/about_page.dart';
import 'package:flumael/views/settings/pages/playback/playback_page.dart';
import 'package:flumael/views/settings/pages/servers/server_settings_page.dart';
import 'package:flumael/views/settings/pages/sharing/sharing_page.dart';
import 'package:flumael/views/settings/pages/storage/storage_page.dart';
import 'package:flumael/views/settings/settings_list.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

typedef _Section = ({
  String id,
  String location,
  IconData icon,
  String Function(AppLocalizations l10n) label,
  Widget page,
});

/// Settings, a section for each thing they are about: tabs where the page is
/// wide, and a list of them on a phone ([SettingsList]). The pages are those
/// their own routes build. `/settings?tab=<id>` opens a given one.
class SettingsScreen extends StatefulWidget {
  final String? initialTab;

  const SettingsScreen({super.key, this.initialTab});

  static final List<_Section> _sections = [
    (
      id: 'server',
      location: '/settings/server',
      icon: AppIcons.dns,
      label: (l) => l.commonServer,
      page: const ServerSettingsPage(),
    ),
    (
      id: 'playback',
      location: '/settings/playback',
      icon: AppIcons.graphic_eq,
      label: (l) => l.settingsPlaybackTitle,
      page: const PlaybackPage(),
    ),
    (
      id: 'home',
      location: '/settings/home',
      icon: AppIcons.home,
      label: (l) => l.navHome,
      page: const HomeSettingsPage(),
    ),
    (
      id: 'appearance',
      location: '/settings/appearance',
      icon: AppIcons.palette,
      label: (l) => l.settingsAppearanceTitle,
      page: const AppearanceSettingsPage(),
    ),
    (
      id: 'storage',
      location: '/settings/cache',
      icon: AppIcons.sd_card,
      label: (l) => l.settingsStorageTitle,
      page: const StoragePage(),
    ),
    (
      id: 'sharing',
      location: '/settings/sharing',
      icon: AppIcons.share,
      label: (l) => l.settingsSharingTitle,
      page: const SharingPage(),
    ),
    (
      id: 'about',
      location: '/settings/about',
      icon: AppIcons.info,
      label: (l) => l.settingsAboutTitle,
      page: const AboutPage(),
    ),
  ];

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  static int? _indexOf(String? id) {
    final i = SettingsScreen._sections.indexWhere((s) => s.id == id);
    return i < 0 ? null : i;
  }

  @override
  void didUpdateWidget(SettingsScreen old) {
    super.didUpdateWidget(old);
    // A `go('/settings?tab=…')` while Settings is open keeps this state.
    if (widget.initialTab != old.initialTab) _follow();
  }

  /// Opens the section the link names, over the list where there is one. The
  /// location is then no more the link's, so the same link asks again.
  void _follow() {
    final i = _indexOf(widget.initialTab);
    if (i == null) return;
    _tab = i;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      GoRouter.maybeOf(context)?.go(
        context.isWide ? '/settings' : SettingsScreen._sections[i].location,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sections = SettingsScreen._sections;
    return Scaffold(
      body: SettingsRoot(
        child: context.isWide
            ? SectionedPage(
                selected: _tab,
                onSelected: (i) => setState(() => _tab = i),
                icons: [for (final s in sections) s.icon],
                sections: [
                  for (final s in sections) (s.label(l10n), (_) => s.page),
                ],
              )
            : const SettingsList(),
      ),
    );
  }
}
