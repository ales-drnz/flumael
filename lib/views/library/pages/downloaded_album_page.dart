import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/shared/widgets/detail/detail_actions.dart';
import 'package:flumael/shared/widgets/detail/detail_page.dart';
import 'package:flumael/shared/widgets/detail/detail_words.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/views/library/providers/downloads_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// An album, a playlist or a mix as it was saved on this device: no server
/// needed. Tracks whose file is gone are greyed.
class DownloadedAlbumPage extends ConsumerWidget {
  final String albumId;

  /// Asks the server for it again, where this stands for its page.
  final RefreshCallback? onRefresh;

  const DownloadedAlbumPage({super.key, required this.albumId, this.onRefresh});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(downloadedAlbumProvider(albumId));
    final AlbumSnapshot? snapshot = async.value;
    if (snapshot == null) {
      return Scaffold(
        body: async.isLoading
            ? const PageScroll(
                slivers: [SliverToBoxAdapter(child: LoadingSegments())],
              )
            : PageScroll(
                slivers: [
                  SliverPageMessage(
                    child: PageMessage(
                      icon: AppIcons.download_done,
                      title: l10n.libraryAlbumNotOffline,
                      message: l10n.libraryAlbumNotOfflineMessage,
                    ),
                  ),
                ],
              ),
      );
    }
    // A track removed here greys at once.
    ref.watch(downloadServiceProvider.select((s) => s.contentRevision));
    final downloads = ref.read(downloadServiceProvider.notifier);
    final album = snapshot.album;
    // A playlist's rows keep their covers; an album's their numbers.
    final playlist = album.type == MediaItemType.playlist;
    final tracks = [
      for (final t in snapshot.tracks)
        if (downloads.isTrackDownloadedSync(t.id)) t,
    ];
    final playable = tracks.isEmpty ? null : tracks;
    // A mix saved here has no page to go back to.
    final from = album.id.startsWith(DownloadService.mixSnapshotPrefix)
        ? null
        : QueueSource.of(album);

    return DetailPage(
      onRefresh: onRefresh,
      artwork: DetailCover(album),
      cover: album.toArtworkRef(ref.watch(currentServerIdProvider)),
      title: album.name,
      subtitle: DetailArtist(name: album.artist, id: album.artistId),
      meta: detailMetaLine(
        l10n,
        year: entityYear(album),
        tracks: tracks.length,
        of: snapshot.tracks.length,
        duration: totalDuration(tracks),
      ),
      actions: [
        DetailPlayButton(tracks: playable, from: from),
        DetailShuffleButton(tracks: playable, from: from),
        DetailDownloadButton(collection: album, tracks: playable),
      ],
      slivers: [
        SliverRows(
          itemCount: snapshot.tracks.length,
          itemBuilder: (context, i, place) {
            final track = snapshot.tracks[i];
            final at = tracks.indexOf(track);
            return TrackRow(
              key: ValueKey(track.id),
              track: track,
              place: place,
              // What is not here is greyed.
              downloaded: false,
              number: playlist ? null : track.indexNumber ?? i + 1,
              omitArtist: album.artist,
              onTap: at < 0
                  ? null
                  : () => ref
                        .read(playerControllerProvider.notifier)
                        .playAlbum(
                          tracks,
                          initialIndex: at,
                          own: true,
                          from: from,
                        ),
            );
          },
        ),
      ],
    );
  }
}
