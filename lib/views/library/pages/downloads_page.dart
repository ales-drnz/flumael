import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/shared/providers/track_selection.dart';
import 'package:flumael/shared/utils/format_bytes.dart';
import 'package:flumael/shared/widgets/dialogs/remove_download.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/on_edge.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/search_pill.dart';
import 'package:flumael/shared/widgets/flumael/section_change.dart';
import 'package:flumael/shared/widgets/flumael/section_tabs.dart';
import 'package:flumael/shared/widgets/flumael/touch_room.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/shared/widgets/library/selectable_track_row.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/library/pages/downloaded_album_page.dart';
import 'package:flumael/views/library/providers/downloads_providers.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flumael/views/library/utils/picks_tracks.dart';
import 'package:flumael/views/library/widgets/list_controls.dart';
import 'package:flumael/views/settings/pages/storage/providers/storage_picker_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What of the downloads is listed.
enum DownloadsFacet { albums, songs, playlists }

/// Everything of the server in use that is on this device: the room it
/// takes, what is on its way while something is, then the albums, songs or
/// playlists.
class DownloadsPage extends ConsumerStatefulWidget {
  const DownloadsPage({super.key});

  @override
  ConsumerState<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends ConsumerState<DownloadsPage>
    with PicksTracks {
  static const _sort = LibrarySortCategory.other;
  DownloadsFacet _facet = DownloadsFacet.albums;

  /// What the songs are searched for.
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// The songs whose name, artist or album has every word of the search, in
  /// the page's order.
  List<MediaEntity> _found(List<MediaEntity> songs, LibrarySortSettings sort) {
    final words = nameKey(_query.text).split(' ').where((w) => w.isNotEmpty);
    if (words.isEmpty) return _sorted(songs, sort);
    return _sorted([
      for (final s in songs)
        if (nameKey(
              [s.name, ...s.artistNames, s.artist, s.album].nonNulls.join(' '),
            )
            case final names when words.every(names.contains))
          s,
    ], sort);
  }

  @override
  bool get onDevice => true;

  @override
  Future<Iterable<(int, MediaEntity)>> everySong() async =>
      _facet != DownloadsFacet.songs
      ? const []
      : _found(
          ref.read(downloadedTracksProvider),
          ref.read(librarySortControllerProvider(_sort)),
        ).indexed;

  @override
  PickRemoval get removal => (
    label: AppLocalizations.of(context).menuRemoveDownload,
    icon: AppIcons.delete,
    run: (tracks) => unawaited(_remove(tracks)),
  );

  /// Takes the picked songs off this device, once it is sure.
  Future<void> _remove(List<MediaEntity> picked) async {
    final downloads = ref.read(downloadServiceProvider.notifier);
    if (await confirmRemoveDownload(context, ref, count: picked.length)) {
      await downloads.deleteTracks(picked);
    }
  }

  static List<MediaEntity> _sorted(
    List<MediaEntity> items,
    LibrarySortSettings sort,
  ) {
    final list = [...items]
      ..sort(
        (a, b) => sort.sortBy == LibrarySortBy.year
            ? (a.productionYear ?? 0).compareTo(b.productionYear ?? 0)
            : a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    return sort.sortOrder == LibrarySortOrder.descending
        ? list.reversed.toList()
        : list;
  }

  void _play(List<MediaEntity> tracks, {required bool shuffle}) {
    if (tracks.isEmpty) return;
    final player = ref.read(playerControllerProvider.notifier);
    unawaited(
      shuffle
          ? player.shufflePlay(tracks, own: true)
          : player.playAlbum(tracks, own: true),
    );
  }

  Future<void> _refresh() async {
    ref.invalidate(downloadedAlbumsProvider);
    ref.invalidate(downloadedTracksProvider);
    await ref.read(downloadedAlbumsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final downloads = ref.read(downloadServiceProvider.notifier);
    final async = ref.watch(downloadedAlbumsProvider);
    final everySong = ref.watch(downloadedTracksProvider);
    final sort = ref.watch(librarySortControllerProvider(_sort));
    final isSongs = _facet == DownloadsFacet.songs;
    final songs = isSongs ? _found(everySong, sort) : everySong;
    if (isSongs) scheduleMicrotask(() => followPicks(songs));
    final snapshots = {
      for (final s in async.value ?? const <AlbumSnapshot>[])
        if ((s.album.type == MediaItemType.playlist) ==
            (_facet == DownloadsFacet.playlists))
          s.album.id: s,
    };
    final collections = _sorted([
      for (final s in snapshots.values) s.album,
    ], sort);
    final count = isSongs ? songs.length : collections.length;

    // What Play plays: what is on disk, in the order shown. A snapshot
    // lists tracks that are not downloaded as well.
    List<MediaEntity> queue() => isSongs
        ? songs
        : [
            for (final c in collections)
              for (final t in snapshots[c.id]!.tracks)
                if (downloads.isTrackDownloadedSync(t.id)) t,
          ];

    return Scaffold(
      body: PageScroll(
        onRefresh: _refresh,
        slivers: [
          // Elsewhere the bar over the page says it.
          if (PageOpener.hasSidebar(context))
            PageSliver(child: PageTitle(l10n.libraryFilterDownloaded)),
          const PageSliver(child: _Room()),
          const PageSliver(child: _OnTheirWay()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(
                top: FlumaelTokens.sectionGapDense,
                bottom: FlumaelTokens.inlineGap,
              ),
              child: TouchRoom(
                child: SectionTabs(
                  labels: [
                    for (final f in DownloadsFacet.values)
                      switch (f) {
                        DownloadsFacet.albums => l10n.commonAlbums,
                        DownloadsFacet.songs => l10n.commonSongs,
                        DownloadsFacet.playlists => l10n.commonPlaylists,
                      },
                  ],
                  selected: _facet.index,
                  onSelected: (i) {
                    picks.clear();
                    setState(() => _facet = DownloadsFacet.values[i]);
                  },
                ),
              ),
            ),
          ),
          SectionChange.slivers(
            of: _facet,
            place: _facet.index,
            slivers: [
              if (isSongs && everySong.isNotEmpty)
                PageSliver(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: SearchPill(
                        controller: _query,
                        hint: l10n.libraryAddTracksHint,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ),
                ),
              if (count > 0) ...[
                ListControls(
                  onPlay: () => _play(queue(), shuffle: false),
                  onShuffle: () => _play(queue(), shuffle: true),
                  count: switch (_facet) {
                    DownloadsFacet.albums => l10n.albumCount(count),
                    DownloadsFacet.songs => l10n.songCount(count),
                    DownloadsFacet.playlists => l10n.libraryPlaylistCount(
                      count,
                    ),
                  },
                  figure: '$count',
                  sort: _sort,
                  // Songs are always rows.
                  views: !isSongs,
                ),
                if (isSongs)
                  SliverRows(
                    itemCount: songs.length,
                    itemBuilder: (context, i, place) => SelectableTrackRow(
                      key: ValueKey(songs[i].id),
                      track: songs[i],
                      index: i,
                      around: () => songs.indexed,
                      place: place,
                      onPlay: () => ref
                          .read(playerControllerProvider.notifier)
                          .playAlbum(songs, initialIndex: i, own: true),
                      row:
                          ({
                            required chosen,
                            required onSelect,
                            required onTap,
                          }) => TrackRow(
                            track: songs[i],
                            place: place,
                            // Every one of them is.
                            downloaded: false,
                            chosen: chosen,
                            onSelect: onSelect,
                            onTap: onTap,
                          ),
                    ),
                  )
                else
                  SliverEntities(
                    items: collections,
                    grid: sort.viewMode == LibraryViewMode.grid,
                    // As it was saved, whatever the server is up to.
                    onOpen: (e) => openPage(
                      context,
                      DownloadedAlbumPage(albumId: e.id),
                      from: coverOf(context, e),
                    ),
                  ),
              ] else if (isSongs && everySong.isNotEmpty)
                SliverPageMessage(
                  child: PageMessage(
                    icon: AppIcons.search_off,
                    title: l10n.searchNoResultsMessage(_query.text),
                  ),
                )
              else if (!async.isLoading || isSongs)
                SliverPageMessage(child: _empty(l10n)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _empty(AppLocalizations l10n) {
    final (title, message) = switch (_facet) {
      DownloadsFacet.albums => (
        l10n.libraryNoDownloadsYet,
        l10n.libraryNoDownloadsMessage,
      ),
      DownloadsFacet.songs => (
        l10n.downloadsNoSongs,
        l10n.downloadsNoSongsMessage,
      ),
      DownloadsFacet.playlists => (
        l10n.downloadsNoPlaylists,
        l10n.downloadsNoPlaylistsMessage,
      ),
    };
    return PageMessage(
      icon: AppIcons.download_done,
      title: title,
      message: message,
      // Downloads start from the Library.
      actionLabel: l10n.downloadsBrowseLibrary,
      onAction: () => context.go('/library'),
    );
  }
}

/// The room this server's downloads take.
class _Room extends ConsumerWidget {
  const _Room();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final serverId = ref.watch(ownServerIdProvider);
    final server = ref.watch(
      musicServiceControllerProvider.select(
        (s) => s.value?.currentServer?.name,
      ),
    );
    // This server from the index, at once; the others from the scan, which
    // catches up a few seconds after a batch ends.
    final tracks = ref.watch(downloadedTracksProvider);
    final indexed =
        ref
            .read(downloadServiceProvider.notifier)
            .downloadedBytesSync(tracks.map((e) => e.id)) /
        (1024 * 1024);
    var scannedHere = 0.0;
    final scan = ref.watch(offlineSizesByServerProvider).value;
    for (final u in scan ?? const <ServerStorageUsage>[]) {
      if (u.serverId == serverId) scannedHere += u.sizeMb;
    }
    final here = indexed > 0 ? indexed : scannedHere;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                [
                  // "2.93 GB, from Home Plex".
                  formatMegabytes(here, locale: locale),
                  if (server != null) l10n.downloadsFromServer(server),
                ].join(', '),
                style: FlumaelTokens.bodyL(color: t.inkMuted),
              ),
            ),
            const SizedBox(width: FlumaelTokens.controlGap),
            FlumaelButton(
              label: l10n.settingsStorageTitle,
              style: FlumaelButtonStyle.soft,
              onTap: () => context.go('/settings?tab=storage'),
            ),
          ],
        ),
      ],
    );
  }
}

/// The album or playlist being downloaded, with its Stop, and how many wait
/// after it. Nothing while nothing is: it opens and closes its own space.
class _OnTheirWay extends ConsumerWidget {
  const _OnTheirWay();

  /// The width from which the bar stands beside the words, not under them.
  static const double _barFrom = 480;

  static const double _barWidth = 90;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (id, name, far, waiting, wait) = ref.watch(
      downloadServiceProvider.select((s) {
        final id = s.batches.keys.firstOrNull;
        return (
          id,
          s.batchNames[id],
          id == null ? null : s.collectionProgress(id),
          s.batches.length - 1,
          s.waiting,
        );
      }),
    );
    if (id == null || far == null) return const HeightFollow(child: null);

    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final downloads = ref.read(downloadServiceProvider.notifier);
    final title = name ?? l10n.downloadsBatchUnnamed(far.total);
    // Saved as the download starts; an artist's or a genre's has none.
    final entity = ref.watch(
      downloadedAlbumsProvider.select(
        (s) => s.value?.where((s) => s.album.id == id).firstOrNull?.album,
      ),
    );
    final serverId = ref.watch(ownServerIdProvider);

    final words = RowWords(
      title,
      subtitle: switch (wait) {
        null => l10n.downloadsBatchProgress(
          math.min(far.done + 1, far.total),
          far.total,
        ),
        DownloadWait.network => l10n.downloadsWaitNetwork,
        DownloadWait.wifi => l10n.downloadsWaitWifi,
        DownloadWait.server => l10n.downloadsWaitServer,
        DownloadWait.room => l10n.downloadsWaitSpace,
      },
    );
    final bar = ExcludeSemantics(
      // Its figures are written beside it.
      child: LinearProgressIndicator(
        value: far.percent / 100,
        color: t.primary,
        backgroundColor: t.secondaryContainer,
        stopIndicatorColor: t.primary,
      ),
    );
    return HeightFollow(
      child: Padding(
        padding: const EdgeInsets.only(top: FlumaelTokens.itemGap),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: t.surfaceContainer,
            borderRadius: BorderRadius.circular(FlumaelShape.l),
          ),
          child: Padding(
            padding: const EdgeInsets.all(FlumaelTokens.rowInset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, c) => Row(
                    children: [
                      CommonImage(
                        artwork: entity?.toArtworkRef(serverId),
                        placeholderIcon: AppIcons.download,
                        width: EntityRow.coverSize,
                        height: EntityRow.coverSize,
                      ),
                      const SizedBox(width: FlumaelTokens.controlGap),
                      if (c.maxWidth < _barFrom)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              words,
                              const SizedBox(height: FlumaelTokens.inlineGap),
                              bar,
                            ],
                          ),
                        )
                      else ...[
                        Expanded(child: words),
                        const SizedBox(width: FlumaelTokens.controlGap),
                        SizedBox(width: _barWidth, child: bar),
                      ],
                      const SizedBox(width: FlumaelTokens.controlGap),
                      Tooltip(
                        message: l10n.downloadsStopBatch(title),
                        child: FlumaelButton(
                          label: l10n.downloadsStop,
                          style: FlumaelButtonStyle.soft,
                          onTap: () => downloads.cancelBatch(id),
                        ),
                      ),
                    ],
                  ),
                ),
                if (waiting > 0)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.downloadsWaiting(waiting),
                          style: FlumaelTokens.meta(color: t.inkMuted),
                        ),
                      ),
                      OnEdge.button(
                        child: FlumaelButton(
                          label: l10n.downloadsStopAll,
                          style: FlumaelButtonStyle.plain,
                          onTap: downloads.cancelAllBatches,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
