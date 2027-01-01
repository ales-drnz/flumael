import 'dart:async';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_controller.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/storage/cache_controller.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/dialogs/remove_download.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/storage/open_folder.dart';
import 'package:flumael/views/settings/pages/storage/widgets/offline_rows.dart';
import 'package:flumael/views/settings/pages/storage/widgets/storage_list_page.dart';
import 'package:flumael/views/settings/widgets/segments.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The songs downloaded from one server: its artists, their albums, and an
/// album's songs once its row is opened.
class OfflineTracksPage extends ConsumerStatefulWidget {
  final String serverId;
  final String serverName;

  const OfflineTracksPage({
    super.key,
    required this.serverId,
    required this.serverName,
  });

  @override
  ConsumerState<OfflineTracksPage> createState() => _OfflineTracksPageState();
}

class _OfflineTracksPageState extends ConsumerState<OfflineTracksPage> {
  /// The albums whose songs are shown.
  final _open = <String>{};

  // This server's list alone: the totals are walks over every server's
  // files.
  Future<void> _refresh() async {
    ref.invalidate(offlineSongsControllerProvider(widget.serverId));
    await ref.read(offlineSongsControllerProvider(widget.serverId).future);
  }

  Future<void> _deleteAll() async {
    final artists =
        ref.read(offlineSongsControllerProvider(widget.serverId)).value ??
        const <ArtistGroup>[];
    final ok = await confirmRemoveDownload(
      context,
      ref,
      count: [
        for (final artist in artists)
          for (final album in artist.albums) ...album.tracks,
      ].length,
      serverId: widget.serverId,
    );
    if (!ok || !mounted) return;
    await ref
        .read(cacheControllerProvider.notifier)
        .clearOfflineForServer(widget.serverId);
    if (mounted) {
      ref.invalidate(offlineSongsControllerProvider(widget.serverId));
    }
  }

  Future<void> _deleteAlbum(AlbumGroup album) async {
    final removal = await ref.read(downloadServiceProvider.notifier).removalOf(
      album.id,
      [for (final t in album.tracks) t.metadata.id],
      serverId: widget.serverId,
    );
    if (!mounted) return;
    final ok = await confirmRemoveDownload(
      context,
      ref,
      name: album.name,
      count: removal.going.length,
      serverId: widget.serverId,
      removal: removal,
    );
    if (!ok || !mounted) return;
    await ref
        .read(offlineSongsControllerProvider(widget.serverId).notifier)
        .remove(removal);
  }

  /// The list as builders, so only the rows on screen are made.
  List<Widget Function()> _rows(
    List<ArtistGroup> artists,
    void Function(String id) deleteTrack,
  ) => [
    for (final (i, artist) in artists.indexed) ...[
      () => Padding(
        padding: EdgeInsets.only(
          top: i == 0 ? 0 : FlumaelTokens.sectionGap,
          bottom: FlumaelTokens.titleGap,
        ),
        child: SectionHeader(artist.name),
      ),
      for (final (j, album) in artist.albums.indexed) ...[
        () => OfflineAlbumRow(
          key: ValueKey('album_${artist.name}_${album.id}'),
          album: album,
          place: segmentPlace(
            first: j == 0,
            last:
                j == artist.albums.length - 1 &&
                !_open.contains('${artist.name}/${album.id}'),
          ),
          expanded: _open.contains('${artist.name}/${album.id}'),
          onToggle: () => setState(() {
            final key = '${artist.name}/${album.id}';
            if (!_open.remove(key)) _open.add(key);
          }),
          onDelete: () => _deleteAlbum(album),
        ),
        if (_open.contains('${artist.name}/${album.id}'))
          for (final (k, track) in album.tracks.indexed)
            () => OfflineTrackRow(
              key: ValueKey('track_${track.metadata.id}'),
              track: track,
              serverId: widget.serverId,
              place: segmentPlace(
                first: false,
                last:
                    j == artist.albums.length - 1 &&
                    k == album.tracks.length - 1,
              ),
              onDelete: () => deleteTrack(track.metadata.id),
            ),
      ],
    ],
  ];

  @override
  Widget build(BuildContext context) {
    // A deletion said yes to goes on once the page is closed.
    final container = ProviderScope.containerOf(context, listen: false);
    final serverId = widget.serverId;
    void deleteTrack(String id) => unawaited(
      container
          .read(offlineSongsControllerProvider(serverId).notifier)
          .deleteTrack(id),
    );
    final l10n = AppLocalizations.of(context);
    return StorageListPage<ArtistGroup>(
      title: l10n.settingsStorageDownloadsPageTitle(widget.serverName),
      items: ref.watch(offlineSongsControllerProvider(widget.serverId)),
      onRefresh: _refresh,
      openFolderTooltip: l10n.settingsStorageOpenOfflineFolder,
      onOpenFolder: () => openFolder(
        context,
        ServerStoragePaths.songsDir(widget.serverId),
        l10n.settingsStorageOfflineFolderNotFound,
      ),
      deleteTooltip: l10n.settingsStorageDeleteDownloads,
      onDelete: _deleteAll,
      empty: PageMessage(
        icon: AppIcons.download,
        title: l10n.settingsStorageNoOfflineMusicTitle,
        message: l10n.settingsStorageNoOfflineMusicMessage,
      ),
      builder: (artists) {
        final rows = _rows(artists, deleteTrack);
        return SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
          sliver: SliverList.builder(
            itemCount: rows.length,
            itemBuilder: (context, i) => rows[i](),
          ),
        );
      },
    );
  }
}
