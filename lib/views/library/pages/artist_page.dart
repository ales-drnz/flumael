import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/navigation/route_settled.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/friends_together.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/shared/controllers/paged_data_controller.dart';
import 'package:flumael/shared/providers/library_cache.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/collection/suggestion_shelf.dart';
import 'package:flumael/shared/widgets/detail/detail_actions.dart';
import 'package:flumael/shared/widgets/detail/detail_page.dart';
import 'package:flumael/shared/widgets/detail/detail_words.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/shared/widgets/states/sliver_paged.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/listening_friends.dart';
import 'package:flumael/views/library/pages/artist_singles.dart';
import 'package:flumael/views/library/pages/artist_tracks_page.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flumael/views/library/utils/detail_tracks.dart';
import 'package:flumael/views/library/utils/library_playback_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart'
    as isp;
import 'package:material_ui/material_ui.dart';

/// An artist: five of their tracks, the most played first, then their albums
/// from the newest. The tracks are read once and whole, which Play needs.
class ArtistPage extends ConsumerStatefulWidget {
  final String id;

  /// What is known of them already, shown until the server answers.
  final MediaEntity? artist;

  const ArtistPage({super.key, required this.id, this.artist});

  @override
  ConsumerState<ArtistPage> createState() => _ArtistPageState();
}

class _ArtistPageState extends ConsumerState<ArtistPage> with DetailTracks {
  late final PagedDataController<MediaEntity> _pager;

  String get _cacheKey => 'artist_albums_${widget.id}';

  /// What was in the collection as the page opened: an album added here stays
  /// where it was pressed.
  late final Collection _before = ref.read(collectionProvider);

  @override
  void initState() {
    super.initState();
    final cache = ref.read(libraryScreenCacheProvider);
    _pager = PagedDataController(
      holdFirstPageUntil: () => routeSettled(context),
      cachedItems: cache.get(_cacheKey),
      onItemsUpdated: (items) {
        if (mounted) cache.set(_cacheKey, items);
      },
      fetchPage: (start) {
        final service = ref.read(catalogueServiceProvider);
        final byYear = _newestFirst(service);
        return service.getArtistAlbums(
          widget.id,
          startIndex: start,
          sortBy: byYear ? SortField.year : SortField.name,
          descending: byYear,
        );
      },
    );
    fetchTracks();
  }

  /// Whether the library can order an artist's albums by year; if not, they
  /// come by name.
  static bool _newestFirst(MusicService service) =>
      service.capabilities.sortsBy(SortScope.artistAlbums, SortField.year);

  /// The albums, and the singles and EPs.
  (List<MediaEntity>, List<MediaEntity>) _split(List<MediaEntity> all) {
    final long = <MediaEntity>[];
    final short = <MediaEntity>[];
    for (final a in all) {
      ((isShortRelease(a, tracks) ?? false) ? short : long).add(a);
    }
    return (long, short);
  }

  @override
  String get tracksSource => 'artist-detail';

  @override
  Future<List<MediaEntity>> readTracks(MusicService service) =>
      readArtistTracks(service, widget.id);

  Future<void> _refresh() async {
    ref.invalidate(serverItemProvider(widget.id));
    ref.read(libraryScreenCacheProvider).clear(_cacheKey);
    await Future.wait([_pager.refreshAndWait(), fetchTracks()]);
  }

  /// The albums alone: the tracks have their own way to be read again.
  void _retryAlbums() {
    ref.read(libraryScreenCacheProvider).clear(_cacheKey);
    _pager.refresh();
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    listenLibraryRefresh(
      ref,
      LibrarySortCategory.artistDetail,
      (_) => _refresh(),
      catalogue: true,
    );
    final newestFirst = _newestFirst(ref.watch(catalogueServiceProvider));
    final details = ref.watch(itemEntityProvider(widget.id));
    final artist = details.value ?? widget.artist;
    final entity =
        artist ??
        MediaEntity(id: widget.id, name: '', type: MediaItemType.artist);
    final together = ref.watch(friendsTogetherProvider);
    final friends = artist == null
        ? FriendMatches.none
        : ref.watch(
            friendsControllerProvider.select(
              (s) => artistFriendMatches(
                s,
                artist: artist.name,
                together: together,
              ),
            ),
          );

    return ValueListenableBuilder<isp.PagingState<int, MediaEntity>>(
      valueListenable: _pager.raw,
      builder: (context, state, _) {
        // Of an artist with some albums in the collection, those first and
        // their songs alone. Of one with none, everything there is.
        final collecting = ref.watch(collectingProvider);
        final chosen = [
          for (final a in state.items)
            if (_before.holds(a)) a,
        ];
        final single = this.tracks?.where(_before.holds).toList();
        final some =
            collecting && (chosen.isNotEmpty || (single?.isNotEmpty ?? false));
        final here = some ? chosen : state.items;
        final others = [
          if (some)
            for (final a in state.items)
              if (!_before.holds(a)) a,
        ];
        final tracks = some ? single : this.tracks;
        final (long, short) = _split(here);
        // Which are singles is not known before the songs are: a cover never
        // goes from one group to the other in sight.
        final sorting =
            this.tracks == null &&
            !tracksFailed &&
            here.any((a) => isShortRelease(a, null) == null);
        // With nothing but singles they are the page's covers.
        final onlyShort = long.isEmpty && short.isNotEmpty;
        // Neither the songs nor the albums: said once for both.
        final nothing =
            tracksFailed && state.error != null && state.items.isEmpty;
        final reading = !state.hasFetched && state.error == null;
        SliverEntities covers(List<MediaEntity> items) => SliverEntities(
          items: items,
          grid: true,
          omitArtist: artist?.name,
          sign: (a) => _before.holds(a) ? null : SignShow.adding,
          onBuilt: (i) => _pager.prefetchNear(i, items.length),
        );
        return DetailPage(
          artwork: DetailCover(entity),
          cover: entity.toArtworkRef(ref.watch(currentServerIdProvider)),
          title: artist?.name,
          meta: detailMetaLine(
            l10n,
            albums: some
                ? here.length
                : albumCountFor(entity, state, lastPage: _pager.isLastPage),
            tracks: tracks?.length,
          ),
          genres: entity.genres,
          actions: [
            DetailPlayButton(tracks: tracks, entity: entity),
            DetailFavouriteButton(entity: entity, enabled: details.hasValue),
            DetailShuffleButton(tracks: tracks, from: QueueSource.of(entity)),
          ],
          menu: DetailMenuButton(entity: entity, currentPageId: widget.id),
          onRefresh: _refresh,
          slivers: [
            if (nothing)
              SliverPageMessage(
                child: PageMessage(
                  icon: AppIcons.cloud_off,
                  title: l10n.artistFailed,
                  error: state.error,
                  onAction: () => unawaited(_refresh()),
                ),
              ),
            if (!nothing && (tracks?.isNotEmpty ?? true))
              _Tracks(
                artist: entity,
                tracks: tracks,
                failed: tracksFailed && !reading,
                retrying: tracksRetrying,
                onRetry: fetchTracks,
              ),
            if (!nothing && !friends.isEmpty)
              DetailAside(
                child: ListeningFriends(matches: friends, artistPage: true),
              ),
            if (!nothing && (here.isNotEmpty || !some))
              _Header(
                first: (tracks?.isEmpty ?? false) && friends.isEmpty,
                child: SectionHeader(
                  onlyShort ? l10n.artistSingles : l10n.commonAlbums,
                  note: newestFirst ? l10n.artistNewestFirst : null,
                ),
              ),
            if (!nothing && (here.isNotEmpty || !some))
              SliverPaged(
                state: state,
                items: state.items,
                loading: SliverEntities.loading(grid: true),
                empty: PageMessage(
                  icon: AppIcons.album,
                  title: l10n.libraryNoAlbumsFound,
                  message: l10n.libraryNoAlbumsInArtistMessage,
                  onAction: _retryAlbums,
                  actionLabel: l10n.refresh,
                ),
                onRetry: _retryAlbums,
                builder: (context) => sorting
                    ? SliverEntities.loading(grid: true)
                    : covers(onlyShort ? short : long),
              ),
            // After the last of the albums, which would push it down.
            if (!onlyShort &&
                !sorting &&
                short.isNotEmpty &&
                (_pager.isLastPage || state.error != null))
              SliverPadding(
                padding: const EdgeInsets.only(top: FlumaelTokens.sectionGap),
                sliver: SliverToBoxAdapter(
                  child: ArtistSingles(
                    artist: entity,
                    items: short,
                    sign: (a) => _before.holds(a) ? null : SignShow.adding,
                  ),
                ),
              ),
            if (others.isNotEmpty) ...[
              _Header(
                first: false,
                child: SectionHeader(
                  AppLocalizations.of(context).collectionOtherAlbums,
                ),
              ),
              covers(others),
            ],
            if (state.items.isNotEmpty) SliverSimilar(entity: entity),
          ],
        );
      },
    );
  }
}

/// A section's title on the page's inset.
class _Header extends StatelessWidget {
  /// It stands right under the page's header.
  final bool first;
  final SectionHeader child;

  const _Header({required this.first, required this.child});

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: EdgeInsets.fromLTRB(
      PageInset.of(context),
      first ? 0 : FlumaelTokens.sectionGap,
      PageInset.of(context),
      FlumaelTokens.controlGap,
    ),
    sliver: SliverToBoxAdapter(child: child),
  );
}

/// The first five of an artist's tracks, and the way to the rest. Their room
/// is there from the first frame, and stays when they cannot be read.
class _Tracks extends ConsumerWidget {
  static const _shown = 5;

  final MediaEntity artist;

  /// All of them; null until they are read.
  final List<MediaEntity>? tracks;
  final bool failed;

  /// While they are asked for again after a failure.
  final bool retrying;
  final VoidCallback onRetry;

  const _Tracks({
    required this.artist,
    required this.tracks,
    required this.failed,
    required this.retrying,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final all = tracks;
    final more = all != null && all.length > _shown;
    return SliverMainAxisGroup(
      slivers: [
        _Header(
          first: true,
          child: SectionHeader(
            l10n.commonSongs,
            action: more ? l10n.artistAllTracks(all.length) : null,
            onAction: more
                ? () => openPage(
                    context,
                    ArtistTracksPage(artist: artist, tracks: all),
                  )
                : null,
          ),
        ),
        if (all != null)
          SliverRows(
            itemCount: math.min(all.length, _shown),
            itemBuilder: (context, i, place) => TrackRow(
              key: ValueKey(all[i].id),
              track: all[i],
              place: place,
              omitArtist: artist.name,
              ofArtist: true,
              onTap: () => ref
                  .read(playerControllerProvider.notifier)
                  .playAlbum(
                    all,
                    initialIndex: i,
                    from: QueueSource.of(artist),
                  ),
            ),
          )
        else if (failed)
          SliverToBoxAdapter(
            child: Stack(
              children: [
                // Keeps the rows' room, unsaid too.
                const Visibility(
                  visible: false,
                  maintainState: true,
                  maintainAnimation: true,
                  maintainSize: true,
                  child: _LoadingTracks(),
                ),
                PositionedDirectional(
                  top: 0,
                  start: PageInset.of(context),
                  end: PageInset.of(context),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          l10n.detailTracksFailed,
                          style: FlumaelTokens.body(
                            color: FlumaelTokens.of(context).inkMuted,
                          ),
                        ),
                      ),
                      FlumaelButton(
                        label: l10n.commonTryAgain,
                        style: FlumaelButtonStyle.plain,
                        loading: retrying,
                        onTap: onRetry,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          const SliverToBoxAdapter(child: _LoadingTracks()),
      ],
    );
  }
}

/// The five rows on their way, each as tall as the [TrackRow] that takes its
/// place, at any text size.
class _LoadingTracks extends StatelessWidget {
  const _LoadingTracks();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => LoadingSegments(
      count: _Tracks._shown,
      // With room for the album's column a row has one line.
      subtitle:
          c.maxWidth - 2 * PageInset.of(context) - 2 * FlumaelTokens.rowInset <
          TrackRow.albumFrom,
    ),
  );
}
