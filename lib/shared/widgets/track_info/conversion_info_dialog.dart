import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/settings_pages.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Explains the conversions the Info page's output row shows ("A to B"),
/// in the one sheet, with a way on to the output settings.
void showConversionInfoDialog(BuildContext context) {
  // The page opens on the navigator the sheet was opened from, after the
  // sheet has gone.
  final navigator = Navigator.of(context);
  showFlumaelSheet<void>(
    context,
    builder: (context) {
      final t = FlumaelTokens.of(context);
      final l10n = AppLocalizations.of(context);
      // In the reader's own figures, as the Info page says them.
      final figures = NumberFormat('0.#', l10n.localeName);
      String rate(double kHz) => '${figures.format(kHz)} kHz';
      return FlumaelSheetBody(
        title: l10n.dialogConversionsTitle,
        message: l10n.dialogConversionsIntro,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Section(
              title: l10n.dialogConversionApplied,
              color: t.ink,
              description: l10n.dialogConversionAppliedDesc,
              examples: [
                ('16 bit', '32 bit'),
                (rate(44.1), rate(192)),
                ('Stereo', 'Mono'),
              ],
            ),
            const SizedBox(height: FlumaelTokens.itemGap),
            _Section(
              title: l10n.dialogConversionAutoConverted,
              color: t.ink,
              description: l10n.dialogConversionAutoConvertedDesc,
              examples: [
                ('32 bit', '16 bit'),
                (rate(96), rate(48)),
                ('5.1', 'Stereo'),
              ],
            ),
            const SizedBox(height: FlumaelTokens.itemGap),
            _Section(
              // The one place a conversion is a problem.
              title: l10n.dialogConversionNotSupported,
              color: t.danger,
              description: l10n.dialogConversionNotSupportedDesc,
              // What was asked for, and what the device has in its place.
              examples: [('32 bit', '24 bit'), (rate(192), rate(44.1))],
            ),
          ],
        ),
        actions: [
          FlumaelButton(
            label: l10n.dialogAdvancedSettings,
            style: FlumaelButtonStyle.soft,
            onTap: () {
              Navigator.pop(context);
              pushAdvancedSettings(navigator);
            },
          ),
          FlumaelButton(
            label: l10n.commonClose,
            autofocus: true,
            onTap: () => Navigator.pop(context),
          ),
        ],
      );
    },
  );
}

class _Section extends StatelessWidget {
  final String title;
  final Color color;
  final String description;
  final List<(String, String)> examples;

  const _Section({
    required this.title,
    required this.color,
    required this.description,
    required this.examples,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: FlumaelTokens.titleM(color: color)),
        Text(description, style: FlumaelTokens.body(color: t.inkMuted)),
        const SizedBox(height: FlumaelTokens.inlineGap),
        Wrap(
          spacing: FlumaelTokens.sectionGapDense,
          runSpacing: FlumaelTokens.inlineGap,
          children: [
            for (final (from, to) in examples)
              Text(
                l10n.trackInfoChange(from, to),
                style: FlumaelTokens.titleS(color: t.ink),
              ),
          ],
        ),
      ],
    );
  }
}
