import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/settings_pages.dart';
import 'package:flumael/player/providers/play_event_providers.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flumael/views/home/providers/home_settings_provider.dart';
import 'package:flumael/views/settings/pages/home/home_section_preview.dart';
import 'package:flumael/views/settings/widgets/erase_card.dart';
import 'package:flumael/views/settings/widgets/segments.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// What the Home shows and in what order, and the listening history the
/// mixes are made from.
class HomeSettingsPage extends ConsumerWidget {
  const HomeSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final home = ref.watch(homeSettingsControllerProvider);
    final homeN = ref.read(homeSettingsControllerProvider.notifier);

    return SettingsPage(
      title: l10n.settingsTabHome,
      sections: [
        SettingsColumns(
          start: [
            SettingsSection(
              title: l10n.settingsHomeSectionsTitle,
              child: ReorderSegments(
                count: home.sections.length,
                keyOf: (i) => ValueKey(home.sections[i].id),
                onReorder: homeN.reorderSections,
                rowBuilder: (context, i) {
                  final section = home.sections[i];
                  return _SectionRow(
                    index: i,
                    section: section,
                    on: !home.disabledSections.contains(section),
                    onToggle: () => homeN.toggleSection(section),
                  );
                },
              ),
            ),
          ],
          end: [
            SettingsSection(
              title: l10n.settingsForYouHistorySection,
              footnote: l10n.settingsForYouHistoryFootnote,
              child: _HistoryCard(onClear: () => _confirmClear(context)),
            ),
          ],
        ),
      ],
    );
  }

  static Future<void> _confirmClear(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // The page can be left before it is all gone.
    final container = ProviderScope.containerOf(context, listen: false);
    final ok = await showDestructiveConfirm(
      context,
      title: l10n.settingsForYouClearHistoryDialogTitle,
      message: l10n.settingsForYouClearHistoryDialogBody,
      confirmLabel: l10n.settingsForYouClearHistoryConfirm,
    );
    if (!ok) return;
    await container.read(playEventStoreProvider).clearHistory();
    // The stored feed was made from the history that just went away;
    // keeping it would go on serving mixes built from deleted data.
    await container.read(forYouFeedStoreProvider).clear();
    container.read(playEventRevisionProvider.notifier).bump();
    container.invalidate(tasteProfileProvider);
    container.invalidate(savedForYouFeedProvider);
    container.invalidate(forYouFeedProvider);
    showAppMessage(messenger, l10n.settingsForYouHistoryClearedSnackbar);
  }
}

final _historyProvider = FutureProvider.autoDispose((ref) {
  ref
    ..watch(ownServerIdProvider)
    ..watch(playEventRevisionProvider);
  return ref.watch(playEventStoreProvider).total();
});

/// What is remembered of the listening on the server in use.
class _HistoryCard extends ConsumerWidget {
  final VoidCallback onClear;

  const _HistoryCard({required this.onClear});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final number = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    );
    final heard = ref.watch(_historyProvider).value;
    final time = heard?.time ?? Duration.zero;
    String? figure(int? count) => count == null ? null : number.format(count);
    return EraseCard(
      icon: AppIcons.history,
      title: l10n.historyCardTitle,
      hint: l10n.settingsForYouClearHistorySubtitle,
      figures: [
        (figure(heard?.plays), l10n.profilePlaysWord(heard?.plays ?? 0)),
        (
          heard == null
              ? null
              : time.inHours > 0
              ? '${number.format(time.inHours)} h'
              : '${time.inMinutes} min',
          l10n.historyTimeWord,
        ),
        (figure(heard?.tracks), l10n.profileTracksWord(heard?.tracks ?? 0)),
        (figure(heard?.artists), l10n.profileArtistsWord(heard?.artists ?? 0)),
      ],
      action: l10n.settingsForYouClearHistoryTitle,
      onErase: onClear,
      rows: [
        // Of the user's own server: not while a room host's is browsed.
        if (ref.watch(ownServerIdProvider) != null &&
            ref.watch(activeRoomLibraryProvider) == null)
          SettingRow(
            leading: const IconMark(AppIcons.tune),
            title: l10n.tasteAgainTitle,
            description: l10n.tasteAgainHint,
            control: FlumaelButton(
              label: l10n.tasteAgainAction,
              style: FlumaelButtonStyle.soft,
              onTap: () => askTasteAgain(
                Navigator.of(context, rootNavigator: true),
                ScaffoldMessenger.of(context),
              ),
            ),
          ),
      ],
    );
  }
}

class _SectionRow extends StatelessWidget {
  final int index;
  final HomeSection section;
  final bool on;
  final VoidCallback onToggle;

  const _SectionRow({
    required this.index,
    required this.section,
    required this.on,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final name = section.label(l10n);
    return Row(
      children: [
        ReorderableDragStartListener(
          index: index,
          child: MouseRegion(
            cursor: SystemMouseCursors.grab,
            child: Semantics(
              label: l10n.settingsHomeDragHandle(name),
              child: SizedBox(
                width: FlumaelTokens.controlM,
                height: FlumaelTokens.controlL,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Icon(AppIcons.drag_indicator, color: t.inkMuted),
                ),
              ),
            ),
          ),
        ),
        // Large text has the room of the drawing, or a word breaks in two.
        if (!TrackRow.tallOf(context)) ...[
          HomeSectionPreview(section),
          const SizedBox(width: FlumaelTokens.itemGap),
        ],
        Expanded(
          child: ExcludeSemantics(
            child: TitleText(name, role: TitleRole.group, wholeWords: true),
          ),
        ),
        const SizedBox(width: FlumaelTokens.controlGap),
        FlumaelSwitch(
          value: on,
          onChanged: (_) => onToggle(),
          semanticLabel: name,
        ),
      ],
    );
  }
}
