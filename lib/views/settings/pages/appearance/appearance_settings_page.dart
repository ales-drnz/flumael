import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/shared/widgets/flumael/language_row.dart';
import 'package:flumael/shared/widgets/flumael/look_cards.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Settings → Appearance: language, theme, motion.
class AppearanceSettingsPage extends ConsumerWidget {
  const AppearanceSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = ref.watch(themeControllerProvider);
    final themeN = ref.read(themeControllerProvider.notifier);

    return SettingsPage(
      title: SettingsRoot.isListed(context)
          ? l10n.settingsLookTitle
          : l10n.settingsAppearanceTitle,
      sections: [
        SettingsColumns(
          start: [
            SettingsSection(
              title: l10n.settingsAppearanceThemeSection,
              child: const ThemeCards(),
            ),
          ],
          end: [
            SettingsSection(
              title: l10n.settingsAppearanceAlbumColour,
              child: const AlbumColourCards(),
            ),
          ],
        ),
        SettingsSection(
          title: l10n.settingsAppearanceInterfaceSection,
          rows: [
            const LanguageRow(),
            SwitchRow(
              leading: const IconMark(AppIcons.animation),
              title: l10n.settingsAppearanceReduceMotion,
              description: l10n.settingsAppearanceReduceMotionSubtitle,
              value: theme.reduceMotion,
              onChanged: themeN.setReduceMotion,
            ),
          ],
        ),
      ],
    );
  }
}
