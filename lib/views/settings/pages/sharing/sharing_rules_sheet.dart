import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/sharing_rules.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// True once the rules are accepted: at once if they already were, else after
/// the sheet that says them. False: they went back.
Future<bool> acceptSharingRules(BuildContext context, WidgetRef ref) async {
  if (ref.read(sharingRulesProvider)) return true;
  final rules = ref.read(sharingRulesProvider.notifier);
  final yes = await showFlumaelSheet<bool>(
    context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      return FlumaelSheetBody(
        title: l10n.rulesTitle,
        message: l10n.rulesWhere,
        body: const SharingRulesList(),
        actions: [
          FlumaelButton(
            label: l10n.commonCancel,
            style: FlumaelButtonStyle.soft,
            onTap: () => Navigator.pop(context),
          ),
          FlumaelButton(
            label: l10n.rulesAccept,
            onTap: () => Navigator.pop(context, true),
          ),
        ],
      );
    },
  );
  if (yes != true) return false;
  rules.accept();
  return true;
}

/// The rules, to read again.
Future<void> showSharingRules(BuildContext context) => showFlumaelSheet<void>(
  context,
  builder: (context) {
    final l10n = AppLocalizations.of(context);
    return FlumaelSheetBody(
      title: l10n.rulesTitle,
      message: l10n.rulesWhere,
      body: const SharingRulesList(),
    );
  },
);

/// The rules, a mark each.
class SharingRulesList extends StatelessWidget {
  const SharingRulesList({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return RowGroup(
      children: [
        SettingRow(
          leading: const IconMark(AppIcons.image),
          title: l10n.rulesContent,
          description: l10n.rulesContentBody,
        ),
        SettingRow(
          leading: const IconMark(AppIcons.person),
          title: l10n.rulesOthers,
          description: l10n.rulesOthersBody,
        ),
        SettingRow(
          leading: const IconMark(AppIcons.mood),
          title: l10n.rulesHarassment,
          description: l10n.rulesHarassmentBody,
        ),
        SettingRow(
          leading: const IconMark(AppIcons.person_off),
          title: l10n.rulesBlock,
          description: l10n.rulesBlockBody,
        ),
      ],
    );
  }
}
