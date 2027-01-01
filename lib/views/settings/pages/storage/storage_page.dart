import 'dart:math' as math;

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/storage/cache_controller.dart';
import 'package:flumael/infrastructure/storage/cache_settings_provider.dart';
import 'package:flumael/infrastructure/storage/device_space.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/infrastructure/storage/storage_usage.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/services/local_data.dart';
import 'package:flumael/shared/utils/format_bytes.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/icons/server_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/rows/slice_grid.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flumael/views/settings/pages/storage/open_folder.dart';
import 'package:flumael/views/settings/pages/storage/widgets/erase_all_card.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

String _size(BuildContext context, int bytes) =>
    formatBytes(bytes, locale: Localizations.localeOf(context).toString());

/// The room of a disk: whole gigabytes, but for the last ten.
String _roomSize(BuildContext context, int bytes) {
  final mb = bytes / (1024 * 1024);
  return formatMegabytes(
    mb < 10 * 1024 ? mb : (mb / 1024).roundToDouble() * 1024,
    locale: Localizations.localeOf(context).toString(),
    trimZeros: true,
  );
}

/// Changes how much the app may save by itself. Less than what is here deletes
/// some at once, so it says how much and asks first. What was asked for stays.
Future<void> chooseAutoSave(BuildContext context, WidgetRef ref, int gb) async {
  final l10n = AppLocalizations.of(context);
  final choice = ref.read(autoSaveGbProvider.notifier);
  final over = await ref
      .read(cacheControllerProvider.notifier)
      .autoSaveOver(gb);
  if (!context.mounted) return;
  if (over > 0) {
    final ok = await showDestructiveConfirm(
      context,
      title: gb == 0
          ? l10n.settingsStorageShrinkTitleNone
          : l10n.settingsStorageShrinkTitle('$gb GB'),
      message: l10n.settingsStorageShrinkMessage,
      consequences: [
        (
          l10n.settingsStorageShrinkAmount,
          l10n.settingsStorageShrinkAbout(_size(context, over)),
        ),
      ],
      confirmLabel: l10n.commonDelete,
    );
    if (!ok) return;
  }
  await choice.set(gb);
}

/// Settings → Storage: what the app takes and what is left, the songs the user
/// asked for, server by server, and what the app saves by itself: the last
/// songs played, up to a choice, and the covers.
class StoragePage extends ConsumerWidget {
  const StoragePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final servers =
        ref.watch(musicServiceControllerProvider).value?.servers ??
        const <MusicServer>[];
    final usage = ref.watch(storageUsageProvider).value ?? const StorageUsage();
    final space = ref.watch(deviceSpaceProvider).value;
    final autoSaveGb = ref.watch(autoSaveGbProvider);
    final activeServerId = ref.watch(ownServerIdProvider);
    final quality = ref.watch(
      playbackSettingsControllerProvider.select((s) => s.downloadQuality),
    );

    final asked = [
      for (final s in usage.servers)
        if (s.asked.count > 0) s,
    ]..sort((a, b) => b.asked.bytes.compareTo(a.asked.bytes));
    final ofItself = usage.automatic + usage.covers;
    final (askedInk, automaticInk, coversInk) = (
      t.primary,
      t.outline,
      t.surfaceContainerHighest,
    );

    Widget serverRow(ServerUsage u) {
      final server = servers.where((s) => s.id == u.serverId).firstOrNull;
      return SettingRow(
        leading: server == null
            ? const IconMark(AppIcons.dns)
            : ServerMark(server.type),
        title: server?.name ?? u.serverId,
        description: l10n.songCount(u.asked.count),
        value: _size(context, u.asked.bytes),
        // The downloads of the server in use are a section of the app.
        onTap: server == null
            ? null
            : server.id == activeServerId
            ? () => context.go('/downloads')
            : () => context.pushNamed(
                'settings_cache_offline_songs_for_server',
                pathParameters: {'serverId': server.id},
                extra: server,
              ),
      );
    }

    Widget choice({bool expand = false}) => FlumaelSegmented<int>(
      segments: [
        for (final gb in AutoSaveGb.steps)
          (gb, gb == 0 ? l10n.settingsStorageHeardNone : '$gb GB'),
      ],
      selected: autoSaveGb,
      onSelected: (gb) => chooseAutoSave(context, ref, gb),
      expand: expand,
    );

    return SettingsPage(
      title: l10n.settingsStorageTitle,
      onRefresh: ref.read(cacheControllerProvider.notifier).refresh,
      sections: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TitleText(
                    _size(context, usage.asked + ofItself),
                    role: TitleRole.page,
                  ),
                  Text(
                    space == null
                        ? l10n.settingsStorageUsed
                        : l10n.settingsStorageUsedFree(
                            _roomSize(context, space.free),
                          ),
                    style: FlumaelTokens.meta(color: t.inkMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: FlumaelTokens.titleGap),
            _StorageBar(
              parts: [
                (usage.asked, askedInk),
                (usage.automatic, automaticInk),
                (usage.covers, coversInk),
              ],
            ),
            const SizedBox(height: FlumaelTokens.controlGap),
            SliceGrid(
              columns: const [3],
              radius: FlumaelShape.l,
              children: [
                for (final (bytes, word, ink) in [
                  (usage.asked, l10n.settingsStorageFigureDownloaded, askedInk),
                  (
                    usage.automatic,
                    l10n.settingsStorageFigureHeard,
                    automaticInk,
                  ),
                  (
                    usage.coversKnown ? usage.covers : null,
                    l10n.settingsStorageFigureCovers,
                    coversInk,
                  ),
                ])
                  SliceFigure(
                    bytes == null ? null : _size(context, bytes),
                    word,
                    mark: _Swatch(ink),
                  ),
              ],
            ),
          ],
        ),
        SettingsColumns(
          start: [
            SettingsSection(
              title: l10n.settingsStorageSongsSection,
              rows: [
                for (final u in asked) serverRow(u),
                SettingRow(
                  leading: const IconMark(AppIcons.high_quality),
                  title: l10n.settingsPlaybackDownloadQualityTitle,
                  value: qualityLabel(l10n, quality),
                  onTap: () => context.pushNamed(
                    'settings_playback',
                    queryParameters: const {'section': 'downloads'},
                  ),
                ),
              ],
              buttons: [
                if (canOpenFolders)
                  FlumaelButton(
                    label: l10n.settingsStorageOpenFolder,
                    style: FlumaelButtonStyle.soft,
                    onTap: () => openFolder(
                      context,
                      ServerStoragePaths.persistentRoot(),
                      l10n.settingsStorageOfflineFolderNotFound,
                    ),
                  ),
                FlumaelButton(
                  label: l10n.settingsStorageDeleteDownloads,
                  style: FlumaelButtonStyle.dangerSoft,
                  onTap: usage.asked + usage.automatic == 0
                      ? null
                      : () => _deleteDownloads(context, ref, usage, servers),
                ),
              ],
            ),
          ],
          end: [
            SettingsSection(
              title: l10n.settingsStorageAutoSection,
              rows: [
                SettingRow(
                  leading: const IconMark(AppIcons.history),
                  title: l10n.settingsStorageHeardTitle,
                  description: autoSaveGb == 0
                      ? l10n.settingsStorageHeardOff
                      : l10n.settingsStorageHeardOn(
                          _size(context, usage.automatic),
                        ),
                  control: choice(),
                  // The short steps share a phone's line.
                  stacked: choice(expand: true),
                ),
                SettingRow(
                  leading: const IconMark(AppIcons.image),
                  title: l10n.settingsStorageCoversSection,
                  description: usage.coversKnown
                      ? _size(context, usage.covers)
                      : l10n.settingsStorageCounting,
                  control: FlumaelButton(
                    label: l10n.commonClear,
                    style: FlumaelButtonStyle.soft,
                    onTap: usage.covers == 0
                        ? null
                        : () => _clearCovers(context, ref, usage.covers),
                  ),
                ),
              ],
            ),
            EraseAllCard(onErase: () => _eraseAll(context, ref, servers)),
          ],
        ),
      ],
    );
  }

  /// Asked twice: nothing brings it back.
  Future<void> _eraseAll(
    BuildContext context,
    WidgetRef ref,
    List<MusicServer> servers,
  ) async {
    final l10n = AppLocalizations.of(context);
    final erase = ref.read(eraseLocalDataProvider);
    var favourites = false;
    for (final s in servers.where((s) => !isIndexedServer(s))) {
      favourites |= (await keptHereOf(ref, s.id)).favourites > 0;
      if (!context.mounted) return;
    }
    final go = await showConfirmSheet(
      context,
      title: l10n.eraseAllTitle,
      body: EraseAllParts(
        notes: [
          l10n.eraseAllMessage,
          if (servers.any(isIndexedServer)) l10n.eraseAllLocalLists,
          if (favourites) l10n.eraseAllFavourites,
        ],
      ),
      confirmLabel: l10n.eraseAllContinue,
    );
    if (!go || !context.mounted) return;
    final sure = await showDestructiveConfirm(
      context,
      title: l10n.eraseAllSureTitle,
      message: l10n.eraseAllSureMessage,
      confirmLabel: l10n.eraseAllConfirm,
    );
    if (sure) await erase();
  }

  Future<void> _deleteDownloads(
    BuildContext context,
    WidgetRef ref,
    StorageUsage usage,
    List<MusicServer> servers,
  ) async {
    final l10n = AppLocalizations.of(context);
    // The page can be left before they are all gone.
    final container = ProviderScope.containerOf(context, listen: false);
    final ok = await showDestructiveConfirm(
      context,
      title: l10n.settingsStorageDeleteAllTracksTitle,
      message: l10n.settingsStorageDeleteDownloadsMessage,
      consequences: [
        for (final u in usage.servers)
          if (u.asked.bytes > 0)
            (
              servers.where((s) => s.id == u.serverId).firstOrNull?.name ??
                  u.serverId,
              _size(context, u.asked.bytes),
            ),
        // They go too: a song is one file, whoever wanted it.
        if (usage.automatic > 0)
          (l10n.settingsStorageHeardTitle, _size(context, usage.automatic)),
      ],
      confirmLabel: l10n.commonRemove,
    );
    if (!ok) return;
    await container.read(cacheControllerProvider.notifier).clearOffline();
    container.invalidate(offlineSongsControllerProvider);
  }

  Future<void> _clearCovers(
    BuildContext context,
    WidgetRef ref,
    int bytes,
  ) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDestructiveConfirm(
      context,
      title: l10n.settingsStorageClearImageCacheTitle,
      message: l10n.settingsStorageClearCoversMessage,
      consequences: [
        (l10n.settingsStorageCoversSection, _size(context, bytes)),
      ],
      confirmLabel: l10n.commonClear,
    );
    if (!ok) return;
    await ref.read(cacheControllerProvider.notifier).clearImages();
  }
}

/// The colour a section has in the bar.
class _Swatch extends StatelessWidget {
  final Color color;

  const _Swatch(this.color);

  @override
  Widget build(BuildContext context) => Container(
    width: 12,
    height: 12,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(FlumaelShape.xs),
    ),
  );
}

/// What is used, as one bar: a piece for each kind of thing.
class _StorageBar extends StatelessWidget {
  final List<(int bytes, Color color)> parts;

  const _StorageBar({required this.parts});

  static const double _height = 16;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final p in parts)
        if (p.$1 > 0) p,
    ];
    if (shown.isEmpty) {
      shown.add((1, FlumaelTokens.of(context).surfaceContainerHighest));
    }
    final total = shown.fold(0, (sum, p) => sum + p.$1);
    Radius end({required bool outer}) =>
        Radius.circular(outer ? _height / 2 : FlumaelShape.xs);
    return ExcludeSemantics(
      child: SizedBox(
        height: _height,
        child: Row(
          spacing: FlumaelTokens.segmentGap,
          children: [
            for (final (i, p) in shown.indexed)
              Expanded(
                // The least a piece takes, so that it can be seen.
                flex: math.max(20, 1000 * p.$1 ~/ total),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.$2,
                    borderRadius: BorderRadius.horizontal(
                      left: end(outer: i == 0),
                      right: end(outer: i == shown.length - 1),
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
