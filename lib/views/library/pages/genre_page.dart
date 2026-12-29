import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/route_settled.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/shared/controllers/paged_data_controller.dart';
import 'package:flumael/shared/providers/library_cache.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/detail/detail_actions.dart';
import 'package:flumael/shared/widgets/detail/detail_page.dart';
import 'package:flumael/shared/widgets/detail/detail_words.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flumael/views/library/utils/detail_tracks.dart';
import 'package:flumael/views/library/utils/library_playback_utils.dart';
import 'package:flumael/views/library/widgets/detail_lists.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart'
    as isp;
import 'package:material_ui/material_ui.dart';

/// A genre: its most played tracks, its artists, its albums. It asks for its
/// tracks once, which Play needs, and for its albums page by page; the most
/// played and the artists are drawn from those.
class GenrePage extends ConsumerStatefulWidget {
  final String id;
  final MediaEntity? genre;

  const GenrePage({super.key, required this.id, this.genre});

  @override
  ConsumerState<GenrePage> createState() => _GenrePageState();
}

class _GenrePageState extends ConsumerState<GenrePage> with DetailTracks {
  static const _category = LibrarySortCategory.genreDetail;
  late final PagedDataController<MediaEntity> _pager;
  List<MediaEntity> _artists = const [];

  String get _cacheKey => 'genre_albums_${widget.id}';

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
        final sort = ref.read(librarySortControllerProvider(_category));
        return service.getGenreAlbums(
          widget.id,
          startIndex: start,
          sortBy: sort.fieldFor(_category, service.capabilities),
          descending: sort.sortOrder.value,
        );
      },
    );
    fetchTracks();
  }

  @override
  String get tracksSource => 'genre-detail';

  @override
  Future<List<MediaEntity>> readTracks(MusicService service) =>
      service.getGenreTracks(widget.id, limit: kLibraryPlayLimit);

  Future<void> _refresh() async {
    ref.read(libraryScreenCacheProvider).clear(_cacheKey);
    await Future.wait([_pager.refreshAndWait(), fetchTracks()]);
  }

  /// Another order is the albums' alone.
  void _changed(ListChange change) {
    if (change != ListChange.order) {
      _refresh();
      return;
    }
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
    listenLibraryRefresh(ref, _category, _changed, catalogue: true);
    final genre =
        ref.watch(itemEntityProvider(widget.id)).value ?? widget.genre;
    final entity =
        genre ??
        MediaEntity(id: widget.id, name: '', type: MediaItemType.genre);
    final popular =
        popularTracks(tracks ?? const []).isNotEmpty || tracksFailed;

    return ValueListenableBuilder<isp.PagingState<int, MediaEntity>>(
      valueListenable: _pager.raw,
      builder: (context, state, _) {
        // The ones shown stay while the albums are read again.
        if (state.hasFetched) _artists = genreArtists(state.items);
        final artists = _artists;
        return DetailPage(
          artwork: DetailCover(entity),
          cover: entity.toArtworkRef(ref.watch(currentServerIdProvider)),
          title: genre?.name,
          meta: detailMetaLine(
            l10n,
            albums: albumCountFor(entity, state, lastPage: _pager.isLastPage),
            tracks: genreTrackCount(tracks),
          ),
          actions: [
            DetailPlayButton(tracks: tracks, entity: entity),
            DetailShuffleButton(tracks: tracks, from: QueueSource.of(entity)),
          ],
          menu: DetailMenuButton(entity: entity, currentPageId: widget.id),
          onRefresh: _refresh,
          slivers: [
            PopularTracks(
              failed: tracksFailed,
              retrying: tracksRetrying,
              onRetry: fetchTracks,
              tracks: tracks,
              from: QueueSource.of(entity),
            ),
            if (artists.isNotEmpty) ...[
              DetailSection(l10n.detailArtistsSection, first: !popular),
              SliverToBoxAdapter(
                child: CoverRail(
                  nameOnly: true,
                  itemCount: artists.length,
                  itemBuilder: (context, i) => CoverCard(
                    entity: artists[i],
                    nameOnly: true,
                    sign: SignShow.quiet,
                  ),
                ),
              ),
            ],
            AlbumsPart(
              category: _category,
              pager: _pager,
              state: state,
              onRefresh: _refresh,
              first: !popular && artists.isEmpty,
            ),
          ],
        );
      },
    );
  }
}

/// How many tracks a genre has: what Play fetched, only when that is all of
/// them (it takes at most [kLibraryPlayLimit]).
int? genreTrackCount(List<MediaEntity>? tracks) =>
    tracks == null || tracks.isEmpty || tracks.length >= kLibraryPlayLimit
    ? null
    : tracks.length;

/// The artists of a genre's [albums], most albums first. An album without an
/// artist's id, or by an unknown artist, adds nobody.
List<MediaEntity> genreArtists(List<MediaEntity> albums, {int limit = 24}) {
  final names = <String, String>{};
  final counts = <String, int>{};
  for (final a in albums) {
    final id = a.artistId;
    final name = a.artist;
    if (id == null || id.isEmpty || name == null || name.isEmpty) continue;
    // Written by the indexers, never localized.
    if (name == 'Unknown Artist') continue;
    names.putIfAbsent(id, () => name);
    counts[id] = (counts[id] ?? 0) + 1;
  }
  final ids = names.keys.toList()
    ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  return [
    for (final id in ids.take(limit))
      MediaEntity(id: id, name: names[id]!, type: MediaItemType.artist),
  ];
}
