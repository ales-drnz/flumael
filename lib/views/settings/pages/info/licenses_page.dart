import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/widgets/segments.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Every package the app ships, by initial; a row opens its licence.
class LicensesPage extends StatefulWidget {
  const LicensesPage({super.key});

  @override
  State<LicensesPage> createState() => _LicensesPageState();
}

class _LicensesPageState extends State<LicensesPage> {
  late Future<Map<String, List<String>>> _packages = _load();

  static Future<Map<String, List<String>>> _load() async {
    final byPackage = <String, List<String>>{};
    await for (final entry in LicenseRegistry.licenses) {
      for (final package in entry.packages) {
        byPackage
            .putIfAbsent(package, () => [])
            .addAll(entry.paragraphs.map((p) => p.text));
      }
    }
    return byPackage;
  }

  void _open(String package, List<String> text) => showFlumaelSheet<void>(
    context,
    builder: (context) => FlumaelSheetBody(
      title: package,
      body: SelectableText(
        text.join('\n\n'),
        style: FlumaelTokens.mono(
          color: FlumaelTokens.of(context).ink,
          height: 1.45,
        ),
      ),
    ),
  );

  Widget _list(BuildContext context, Map<String, List<String>> packages) {
    final names = packages.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    String initial(int i) => names[i][0].toUpperCase();
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
      sliver: SliverList.builder(
        itemCount: names.length,
        itemBuilder: (context, i) {
          final name = names[i];
          final first = i == 0 || initial(i) != initial(i - 1);
          final last = i == names.length - 1 || initial(i) != initial(i + 1);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (first) ...[
                if (i > 0) const SizedBox(height: FlumaelTokens.sectionGap),
                SectionHeader(initial(i)),
                const SizedBox(height: FlumaelTokens.titleGap),
              ] else
                const SizedBox(height: FlumaelTokens.segmentGap),
              Segment(
                place: segmentPlace(first: first, last: last),
                child: SettingRow(
                  title: name,
                  onTap: () => _open(name, packages[name]!),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: FutureBuilder<Map<String, List<String>>>(
        future: _packages,
        builder: (context, snap) {
          final packages = snap.data;
          return PageScroll(
            slivers: [
              PageSliver(child: PageTitle(l10n.settingsInfoLicensesTitle)),
              if (snap.hasError)
                SliverPageMessage(
                  child: PageMessage(
                    icon: AppIcons.error,
                    title: l10n.commonAnErrorOccurred,
                    message: l10n.settingsInfoLicensesLoadFailed,
                    onAction: () => setState(() => _packages = _load()),
                  ),
                )
              else if (packages == null)
                const SliverLoadingRows(lead: false)
              else if (packages.isEmpty)
                SliverPageMessage(
                  child: PageMessage(
                    icon: AppIcons.description,
                    title: l10n.settingsInfoNoLicensesFound,
                  ),
                )
              else
                _list(context, packages),
            ],
          );
        },
      ),
    );
  }
}
