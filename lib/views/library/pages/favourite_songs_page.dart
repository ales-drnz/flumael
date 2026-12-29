import 'dart:async';

import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/favourite_songs_provider.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/detail/detail_actions.dart';
import 'package:flumael/shared/widgets/detail/detail_page.dart';
import 'package:flumael/shared/widgets/detail/detail_words.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/leaving_rows.dart';
import 'package:flumael/shared/widgets/library/selectable_track_row.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/views/library/pages/downloaded_album_page.dart';
import 'package:flumael/views/library/utils/picks_tracks.dart';
import 'package:flumael/views/library/utils/saved_copy.dart';
import 'package:flumael/views/library/widgets/selection_actions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The favourite songs, the last added first: a playlist that a heart fills. A
/// song that is no longer a favourite folds away.
class FavouriteSongsPage extends ConsumerStatefulWidget {
  const FavouriteSongsPage({super.key});

  @override
  ConsumerState<FavouriteSongsPage> createState() => _FavouriteSongsPageState();
}

class _FavouriteSongsPageState extends ConsumerState<FavouriteSongsPage>
    with SavedCopy<FavouriteSongsPage>, PicksTracks<FavouriteSongsPage> {
  late final LeavingRows<MediaEntity> _leaving = LeavingRows<MediaEntity>(() {
    if (mounted) setState(() {});
  });

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  @override
  void dispose() {
    _leaving.dispose();
    super.dispose();
  }

  /// Reads them with the copy saved on this device behind. What goes wrong is
  /// the provider's to say, on the page.
  Future<void> _read() async {
    try {
      await readTracks(
        favouriteSongsId,
        favouriteSongsProvider,
        favouriteSongsProvider.future,
      );
    } catch (_) {
      // Shown where the songs would be.
    }
  }

  Future<void> _refresh() {
    ref.invalidate(favouriteSongsProvider);
    return _read();
  }

  Future<void> _takeOut(List<MediaEntity> picked) async {
    final l10n = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    for (final track in picked) {
      try {
        await toggleFavoriteIn(container, track.copyWith(isFavorite: true));
      } catch (e, s) {
        ErrorReporter.report(e, s, source: 'favourites');
        if (mounted) {
          unawaited(ErrorDialog.failure(context, l10n.menuFavoriteFailed, e));
        }
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (savedCopy) {
      return DownloadedAlbumPage(
        albumId: favouriteSongsId,
        onRefresh: _refresh,
      );
    }
    final l10n = AppLocalizations.of(context);
    final entity = favouriteSongsPlaylist(l10n.favouriteSongs);
    final from = QueueSource.of(entity);
    final read = ref.watch(favouriteSongsProvider);
    final songs = !read.hasValue
        ? null
        : latestFavoritesFirst(
            ref.watch(favoritesRepositoryProvider),
            applyFavoriteOverlay(
              ref,
              read.requireValue,
              filterToFavorites: true,
              mergeAdditionsOfType: MediaItemType.song,
            ),
          );
    if (songs != null) scheduleMicrotask(() => followPicks(songs));
    final tracks = songs == null || songs.isEmpty ? null : songs;

    return DetailPage(
      artwork: DetailCover(entity),
      title: entity.name,
      subtitle: DetailArtist(
        name: playlistArtistsLine(l10n, songs ?? const []),
      ),
      meta: detailMetaLine(
        l10n,
        tracks: tracks?.length,
        duration: totalDuration(songs ?? const []),
      ),
      actions: [
        DetailPlayButton(tracks: tracks, from: from),
        DetailShuffleButton(tracks: tracks, from: from),
        // On a phone it is in the ⋯: the line is Play's.
        if (context.isWide)
          DetailDownloadButton(collection: entity, tracks: tracks),
      ],
      menu: DetailMenuButton(entity: entity, currentPageId: favouriteSongsId),
      onRefresh: _refresh,
      foot: watchPicking()
          ? SelectionActions(
              onRemove: _takeOut,
              removeLabel: l10n.playerRemoveFromFavorites,
              removeIcon: AppIcons.favorite,
            )
          : null,
      slivers: [_list(l10n, read, songs, from)],
    );
  }

  Widget _list(
    AppLocalizations l10n,
    AsyncValue<List<MediaEntity>> read,
    List<MediaEntity>? songs,
    QueueSource? from,
  ) {
    if (songs == null) {
      return read.hasError
          ? SliverPageMessage(
              child: PageMessage(
                icon: AppIcons.cloud_off,
                title: l10n.commonAnErrorOccurred,
                error: read.error,
                onAction: () => unawaited(_refresh()),
              ),
            )
          : const SliverToBoxAdapter(child: LoadingSegments());
    }
    final shown = _leaving.arrange(context, [
      for (final t in songs) ValueKey(t.id),
    ], songs);
    if (shown.isEmpty) {
      return SliverPageMessage(
        child: PageMessage(
          icon: AppIcons.favorite,
          title: l10n.favouriteSongsEmpty,
          message: l10n.favouriteSongsEmptyBody,
        ),
      );
    }
    final player = ref.read(playerControllerProvider.notifier);
    return SliverRows(
      itemCount: shown.length,
      itemBuilder: (context, at, place) {
        final entry = shown[at];
        if (entry is LeavingItem<MediaEntity>) {
          return _leaving.row(
            entry,
            TrackRow(track: entry.item, place: place, onTap: () {}),
          );
        }
        final i = entry as int;
        return SelectableTrackRow(
          key: ValueKey(songs[i].id),
          track: songs[i],
          index: i,
          around: () => songs.indexed,
          place: place,
          onPlay: () => player.playAlbum(songs, initialIndex: i, from: from),
        );
      },
    );
  }
}
