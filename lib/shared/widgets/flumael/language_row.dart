import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/language_controller.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The app's language, as a row: the system's, or one of the app's own.
class LanguageRow extends ConsumerWidget {
  const LanguageRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SettingRow(
      leading: const IconMark(AppIcons.translate),
      title: l10n.languageTitle,
      control: FlumaelSegmented<String?>(
        segments: [
          (null, l10n.settingsAppearanceThemeModeSystem),
          for (final e in LanguageController.names.entries) (e.key, e.value),
        ],
        selected: ref.watch(languageControllerProvider)?.languageCode,
        onSelected: (code) => ref
            .read(languageControllerProvider.notifier)
            .set(code == null ? null : Locale(code)),
      ),
    );
  }
}
