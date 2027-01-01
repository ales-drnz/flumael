import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/services/project_links.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/flumael_logo.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/rows/slice_grid.dart';
import 'package:flumael/shared/widgets/shortcuts/shortcuts_sheet.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// The app and its version, the project's pages, and what happens to one's
/// data.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = FlumaelTokens.of(context);
    return SettingsPage(
      title: l10n.settingsAboutTitle,
      sections: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: FlumaelTokens.paneGap,
          children: [_AppCard(), _Links()],
        ),
        SettingsColumns(
          start: [
            SettingsSection(
              title: l10n.privacyTitle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: FlumaelTokens.paneGap,
                children: [
                  const _PrivacyFacts(),
                  RowGroup(
                    children: [
                      SettingRow(
                        leading: const IconMark(AppIcons.policy),
                        title: l10n.privacyFull,
                        onTap: () => unawaited(
                          showFlumaelSheet<void>(
                            context,
                            builder: (context) => FlumaelSheetBody(
                              title: l10n.privacyTitle,
                              body: SelectableText(
                                l10n.privacyBody,
                                style: FlumaelTokens.body(
                                  color: FlumaelTokens.of(context).ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      SettingRow(
                        leading: const IconMark(AppIcons.link),
                        title: l10n.privacyOnline,
                        onTap: () => unawaited(
                          _open(
                            context,
                            ProjectLinks.privacy(
                              Localizations.localeOf(context).languageCode,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          end: [
            SettingsSection(
              title: l10n.settingsInfoMore,
              rows: [
                if (hasShortcuts)
                  SettingRow(
                    leading: const IconMark(AppIcons.keyboard),
                    title: l10n.shortcutsTitle,
                    onTap: () => unawaited(showShortcuts(context)),
                  ),
                SettingRow(
                  leading: const IconMark(AppIcons.license),
                  title: l10n.settingsInfoOpenSourceLicenses,
                  onTap: () => context.pushNamed('settings_licenses'),
                ),
              ],
            ),
          ],
        ),
        Text(
          l10n.settingsInfoCopyright,
          style: FlumaelTokens.meta(color: t.inkMuted),
        ),
      ],
    );
  }
}

/// Opens one of the project's pages in the browser.
Future<void> _open(BuildContext context, String address) async {
  final l10n = AppLocalizations.of(context);
  Object? failure;
  try {
    if (await launchUrl(
      Uri.parse(address),
      mode: LaunchMode.externalApplication,
    )) {
      return;
    }
    failure = 'No app opened $address';
  } catch (e) {
    failure = e;
  }
  if (!context.mounted) return;
  await ErrorDialog.failure(context, l10n.settingsInfoPageFailed, failure);
}

/// The app, on the colour of what plays.
class _AppCard extends StatefulWidget {
  const _AppCard();

  @override
  State<_AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<_AppCard> {
  late final Future<PackageInfo> _info = PackageInfo.fromPlatform();

  /// From here the button stands beside the words.
  static const double _line = 440;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CoverScope.header(
      artwork: null,
      child: Builder(
        builder: (context) {
          final t = FlumaelTokens.of(context);
          final app = Row(
            children: [
              const FlumaelLogo(size: 80),
              const SizedBox(width: FlumaelTokens.itemGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const TitleText('Flumael', role: TitleRole.headline),
                    FutureBuilder<PackageInfo>(
                      future: _info,
                      builder: (context, snap) => Text(
                        l10n.settingsInfoVersion(snap.data?.version ?? '—'),
                        style: FlumaelTokens.body(color: t.inkMuted),
                      ),
                    ),
                    Text(
                      l10n.settingsInfoBy('Alessandro Di Ronza'),
                      style: FlumaelTokens.body(color: t.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          );
          Widget news({bool expand = false}) => FlumaelButton(
            icon: AppIcons.campaign,
            label: l10n.settingsInfoNews,
            size: ControlSize.l,
            expand: expand,
            shrinks: expand,
            onTap: () => unawaited(_open(context, ProjectLinks.changelog)),
          );
          return DecoratedBox(
            decoration: BoxDecoration(
              color: t.ground,
              borderRadius: BorderRadius.circular(FlumaelShape.pane),
            ),
            child: Padding(
              padding: const EdgeInsets.all(FlumaelTokens.boxPad),
              child: LayoutBuilder(
                builder: (context, c) =>
                    c.maxWidth >= MediaQuery.textScalerOf(context).scale(_line)
                    ? Row(
                        children: [
                          Expanded(child: app),
                          const SizedBox(width: FlumaelTokens.itemGap),
                          news(),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: FlumaelTokens.itemGap,
                        children: [app, news(expand: true)],
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The project's pages: tiles side by side, or rows where they have no room.
class _Links extends StatelessWidget {
  const _Links();

  static const double _line = 560;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final links = [
      (
        AppIcons.code,
        l10n.settingsInfoCode,
        l10n.settingsInfoCodeHint,
        ProjectLinks.code,
      ),
      (
        AppIcons.bug_report,
        l10n.settingsInfoIssue,
        l10n.settingsInfoIssueHint,
        ProjectLinks.issues,
      ),
      (
        AppIcons.menu_book,
        l10n.settingsInfoGuide,
        l10n.settingsInfoGuideHint,
        ProjectLinks.guide,
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) =>
          c.maxWidth < MediaQuery.textScalerOf(context).scale(_line)
          ? RowGroup(
              children: [
                for (final (icon, title, hint, address) in links)
                  SettingRow(
                    leading: IconMark(icon),
                    title: title,
                    description: hint,
                    onTap: () => unawaited(_open(context, address)),
                  ),
              ],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: FlumaelTokens.paneGap,
                children: [
                  for (final (icon, title, hint, address) in links)
                    Expanded(
                      child: Pressable(
                        onTap: () => unawaited(_open(context, address)),
                        shape: const ControlShape.rounded(FlumaelShape.pane),
                        pressedShape: const ControlShape.rounded(
                          FlumaelShape.lPlus,
                        ),
                        pressedScale: 1,
                        fill: FillLevel.segment(context),
                        overlayColor: FlumaelTokens.of(context).ink,
                        child: FillLevel(
                          surface: FillSurface.segment,
                          child: Padding(
                            padding: const EdgeInsets.all(FlumaelTokens.boxPad),
                            child: SliceFact(
                              icon: icon,
                              title: title,
                              hint: hint,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

/// The privacy words in short: four in a line, two and two, or one by one.
class _PrivacyFacts extends StatelessWidget {
  const _PrivacyFacts();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SliceGrid(
      columns: const [4, 2, 1],
      least: 170,
      tight: 90,
      children: [
        for (final (icon, title, hint) in [
          (
            AppIcons.visibility_off,
            l10n.privacyNothing,
            l10n.privacyNothingHint,
          ),
          (AppIcons.key, l10n.privacyKeys, l10n.privacyKeysHint),
          (AppIcons.group, l10n.privacyOthers, l10n.privacyOthersHint),
          (AppIcons.delete, l10n.privacyErase, l10n.privacyEraseHint),
        ])
          SliceFact(icon: icon, title: title, hint: hint),
      ],
    );
  }
}
