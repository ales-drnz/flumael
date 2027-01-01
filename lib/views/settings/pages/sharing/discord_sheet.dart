import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/wheel_picker.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/sharing/seen_pictures.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The month somebody was born in.
typedef Birth = ({int year, int month});

/// Says what Discord shows and receives, before it is turned on the first
/// time, then asks when the user was born, unless the system said their age
/// ([askBirth]). Null: they went back.
Future<({Birth? birth})?> showDiscordSheet(
  BuildContext context, {
  required bool askBirth,
}) => showFlumaelSheet(
  context,
  builder: (_) => _DiscordSheet(askBirth: askBirth),
);

/// Says why Discord stays off.
Future<void> showTooYoungSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showFlumaelSheet<void>(
    context,
    builder: (context) => FlumaelSheetBody(
      title: l10n.discordTooYoungTitle,
      message: l10n.discordTooYoungBody,
      actions: [
        FlumaelButton(
          label: l10n.commonOk,
          onTap: () => Navigator.pop(context),
        ),
      ],
    ),
  );
}

class _DiscordSheet extends StatefulWidget {
  final bool askBirth;

  const _DiscordSheet({required this.askBirth});

  @override
  State<_DiscordSheet> createState() => _DiscordSheetState();
}

class _DiscordSheetState extends State<_DiscordSheet> {
  bool _asking = false;

  @override
  Widget build(BuildContext context) => HeightFollow(
    child: _asking
        ? _BirthStep(onBack: () => setState(() => _asking = false))
        : _AboutStep(
            askBirth: widget.askBirth,
            onNext: () => widget.askBirth
                ? setState(() => _asking = true)
                : Navigator.pop(context, (birth: null)),
          ),
  );
}

/// What the others see, and what Discord is told.
class _AboutStep extends StatelessWidget {
  final bool askBirth;
  final VoidCallback onNext;

  const _AboutStep({required this.askBirth, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FlumaelSheetBody(
      title: l10n.discordAboutTitle,
      message: l10n.discordAboutBody,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: FlumaelTokens.itemGap,
        children: [
          const DiscordPicture(asIfOn: true),
          RowGroup(
            children: [
              SettingRow(
                leading: const IconMark(AppIcons.visibility),
                title: l10n.discordAboutGets,
                description: l10n.discordAboutGetsBody,
              ),
              if (askBirth)
                SettingRow(
                  leading: const IconMark(AppIcons.calendar_today),
                  title: l10n.discordAboutBirth,
                  description: l10n.discordBirthBody,
                ),
            ],
          ),
        ],
      ),
      actions: [
        FlumaelButton(
          label: l10n.commonCancel,
          style: FlumaelButtonStyle.soft,
          onTap: () => Navigator.pop(context),
        ),
        FlumaelButton(
          label: askBirth ? l10n.settingsAddContinue : l10n.discordAboutTurnOn,
          onTap: onNext,
        ),
      ],
    );
  }
}

/// Two wheels, which start on no date and say nothing of the age needed.
class _BirthStep extends StatefulWidget {
  final VoidCallback onBack;

  const _BirthStep({required this.onBack});

  @override
  State<_BirthStep> createState() => _BirthStepState();
}

class _BirthStepState extends State<_BirthStep> {
  /// How far back the years go.
  static const int _years = 120;

  final int _now = DateTime.now().year;
  int? _month;
  int? _year;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final names = DateFormat.LLLL(l10n.localeName);
    String named(int month) =>
        toBeginningOfSentenceCase(names.format(DateTime(2000, month)));
    final (month, year) = (_month, _year);
    return FlumaelSheetBody(
      title: l10n.discordBirthTitle,
      message: l10n.discordBirthBody,
      body: Row(
        spacing: FlumaelTokens.inlineGap,
        children: [
          Expanded(
            child: WheelPicker(
              key: const ValueKey('birth_month'),
              name: l10n.discordBirthMonth,
              values: [for (var m = 1; m <= 12; m++) named(m)],
              onChanged: (i) => setState(() => _month = i),
            ),
          ),
          Expanded(
            child: WheelPicker(
              key: const ValueKey('birth_year'),
              name: l10n.discordBirthYear,
              values: [for (var y = 0; y <= _years; y++) '${_now - y}'],
              onChanged: (i) => setState(() => _year = i),
            ),
          ),
        ],
      ),
      actions: [
        FlumaelButton(
          label: l10n.commonBack,
          style: FlumaelButtonStyle.soft,
          onTap: widget.onBack,
        ),
        FlumaelButton(
          label: l10n.settingsAddContinue,
          onTap: month == null || year == null
              ? null
              : () => Navigator.pop(context, (
                  birth: (year: _now - year, month: month + 1),
                )),
        ),
      ],
    );
  }
}
