import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/storage/storage_usage.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/providers/play_event_providers.dart';
import 'package:flumael/shared/utils/format_bytes.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/rows/slice_grid.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/widgets/erase_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The listens this device remembers, of every server it has.
final listensHereProvider = FutureProvider.autoDispose<int>((ref) async {
  ref.watch(playEventRevisionProvider);
  final servers = await ref.watch(
    musicServiceControllerProvider.selectAsync(
      (s) => s.servers.map((s) => s.id).join(' '),
    ),
  );
  return ref
      .watch(playEventStoreProvider)
      .countListens(servers.isEmpty ? const [] : servers.split(' '));
});

/// Starting again from nothing: how much of the user's goes with it, in
/// figures, and the button that asks.
class EraseAllCard extends ConsumerWidget {
  final VoidCallback onErase;

  const EraseAllCard({super.key, required this.onErase});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final number = NumberFormat.decimalPattern(locale);
    final servers = ref.watch(
      musicServiceControllerProvider.select((s) => s.value?.servers.length),
    );
    final usage = ref.watch(storageUsageProvider).value;
    final listens = ref.watch(listensHereProvider).value;
    final friends = ref.watch(
      friendsControllerProvider.select((s) => s.friends.length),
    );
    final figures = [
      (
        servers == null ? null : number.format(servers),
        l10n.eraseAllServersWord(servers ?? 0),
      ),
      (
        usage == null
            ? null
            : formatBytes(
                usage.asked + usage.automatic + usage.covers,
                locale: locale,
              ),
        l10n.eraseAllSavedWord,
      ),
      (
        listens == null ? null : number.format(listens),
        l10n.profilePlaysWord(listens ?? 0),
      ),
      (number.format(friends), l10n.eraseAllFriendsWord(friends)),
    ];

    return EraseCard(
      icon: AppIcons.restart_alt,
      title: l10n.eraseAllSection,
      hint: l10n.eraseAllHint,
      figures: figures,
      action: l10n.eraseAll,
      style: FlumaelButtonStyle.dangerSoft,
      onErase: onErase,
    );
  }
}

/// What erasing everything takes away, and under it the [notes].
class EraseAllParts extends StatelessWidget {
  final List<String> notes;

  const EraseAllParts({super.key, required this.notes});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: FlumaelTokens.inlineGap,
      children: [
        SliceGrid(
          columns: const [3, 2, 1],
          least: 96,
          radius: FlumaelShape.sheet - FlumaelTokens.sheetPad,
          children: [
            for (final (icon, name) in [
              (AppIcons.dns, l10n.eraseAllPartServers),
              (AppIcons.library_music, l10n.eraseAllPartLibrary),
              (AppIcons.download, l10n.eraseAllPartDownloads),
              (AppIcons.history, l10n.eraseAllPartHistory),
              (AppIcons.group, l10n.navFriends),
              (AppIcons.tune, l10n.eraseAllPartSettings),
            ])
              SliceFact(icon: icon, title: name),
          ],
        ),
        for (final note in notes)
          Text(note, style: FlumaelTokens.bodyL(color: t.inkMuted)),
      ],
    );
  }
}
