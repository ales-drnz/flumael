import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/section_tabs.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/views/settings/pages/appearance/appearance_settings_page.dart';
import 'package:flumael/views/settings/pages/home/home_settings_page.dart';
import 'package:flumael/views/settings/pages/info/about_page.dart';
import 'package:flumael/views/settings/pages/playback/playback_page.dart';
import 'package:flumael/views/settings/pages/servers/server_settings_page.dart';
import 'package:flumael/views/settings/pages/sharing/sharing_page.dart';
import 'package:flumael/views/settings/pages/storage/storage_page.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:material_ui/material_ui.dart';

typedef _Section = ({
  String id,
  IconData icon,
  String Function(AppLocalizations l10n) label,
  Widget page,
});

/// Settings, a section for each thing they are about: the same pages their
/// own routes build. `/settings?tab=<id>` opens a given one.
class SettingsScreen extends StatefulWidget {
  final String? initialTab;

  const SettingsScreen({super.key, this.initialTab});

  static final List<_Section> _sections = [
    (
      id: 'server',
      icon: AppIcons.dns,
      label: (l) => l.commonServer,
      page: const ServerSettingsPage(),
    ),
    (
      id: 'playback',
      icon: AppIcons.graphic_eq,
      label: (l) => l.settingsPlaybackTitle,
      page: const PlaybackPage(),
    ),
    (
      id: 'home',
      icon: AppIcons.home,
      label: (l) => l.navHome,
      page: const HomeSettingsPage(),
    ),
    (
      id: 'appearance',
      icon: AppIcons.palette,
      label: (l) => l.settingsAppearanceTitle,
      page: const AppearanceSettingsPage(),
    ),
    (
      id: 'storage',
      icon: AppIcons.sd_card,
      label: (l) => l.settingsStorageTitle,
      page: const StoragePage(),
    ),
    (
      id: 'sharing',
      icon: AppIcons.share,
      label: (l) => l.settingsSharingTitle,
      page: const SharingPage(),
    ),
    (
      id: 'about',
      icon: AppIcons.info,
      label: (l) => l.settingsAboutTitle,
      page: const AboutPage(),
    ),
  ];

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late int _tab = _indexOf(widget.initialTab) ?? 0;

  static int? _indexOf(String? id) {
    final i = SettingsScreen._sections.indexWhere((s) => s.id == id);
    return i < 0 ? null : i;
  }

  @override
  void didUpdateWidget(SettingsScreen old) {
    super.didUpdateWidget(old);
    // A `go('/settings?tab=…')` while Settings is open keeps this state.
    final i = _indexOf(widget.initialTab);
    if (widget.initialTab != old.initialTab && i != null) _tab = i;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sections = SettingsScreen._sections;
    return Scaffold(
      body: SettingsRoot(
        child: SectionedPage(
          selected: _tab,
          onSelected: (i) => setState(() => _tab = i),
          icons: [for (final s in sections) s.icon],
          sections: [for (final s in sections) (s.label(l10n), (_) => s.page)],
        ),
      ),
    );
  }
}
