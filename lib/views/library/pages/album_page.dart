import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/route_settled.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/friends_together.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/shared/controllers/live_track_list.dart';
import 'package:flumael/shared/controllers/paged_data_controller.dart';
import 'package:flumael/shared/providers/library_cache.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/collection/suggestion_shelf.dart';
import 'package:flumael/shared/widgets/detail/detail_actions.dart';
import 'package:flumael/shared/widgets/detail/detail_page.dart';
import 'package:flumael/shared/widgets/detail/detail_words.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/selectable_track_row.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/shared/widgets/states/sliver_paged.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/listening_friends.dart';
import 'package:flumael/views/home/providers/home_providers.dart';
import 'package:flumael/views/library/pages/downloaded_album_page.dart';
import 'package:flumael/views/library/utils/picks_tracks.dart';
import 'package:flumael/views/library/utils/pin_gone.dart';
import 'package:flumael/views/library/utils/saved_copy.dart';
import 'package:flutter/foundation.dart' show mergeSort;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart'
    as isp;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class AlbumPage extends ConsumerStatefulWidget {
  final String id;

  /// What is known of it already, shown until the server answers.
  final MediaEntity? album;

  const AlbumPage({super.key, required this.id, this.album});

  @override
  ConsumerState<AlbumPage> createState() => _AlbumPageState();
}

class _AlbumPageState extends ConsumerState<AlbumPage>
    with SavedCopy<AlbumPage>, PicksTracks<AlbumPage> {
  late final PagedDataController<MediaEntity> _pager;
  late final LiveTrackList _live;
  List<MediaEntity> _tracks = const [];

  /// Disc, then track number. Songs without a number keep the order
  /// they came in, which [List.sort] does not promise.
  static List<MediaEntity> _inAlbumOrder(List<MediaEntity> tracks) {
    final ordered = [...tracks];
    mergeSort(
      ordered,
      compare: (a, b) {
        final disc = (a.parentIndexNumber ?? 1).compareTo(
          b.parentIndexNumber ?? 1,
        );
        return disc != 0
            ? disc
            : (a.indexNumber ?? 0).compareTo(b.indexNumber ?? 0);
      },
    );
    return ordered;
  }

  @override
  void initState() {
    super.initState();
    final cache = ref.read(libraryScreenCacheProvider);
    final key = 'album_tracks_${widget.id}';
    final cached = cache.get(key);
    if (cached != null) _tracks = cached;
    _pager = PagedDataController(
      holdFirstPageUntil: () => routeSettled(context),
      cachedItems: cached,
      onItemsUpdated: (items) {
        cache.set(key, items);
        if (mounted) setState(() {});
      },
      // The whole album is one request.
      isLastPageCheck: (_) => true,
      fetchPage: (_) async {
        final tracks = _inAlbumOrder(await _read());
        followPicks(tracks);
        return _tracks = tracks;
      },
    );
    // A change on the server to this album or one of its tracks swaps the
    // list in place; the header follows `serverItemProvider` on its own.
    _live = LiveTrackList(
      itemId: widget.id,
      trackIds: () => _tracks.map((t) => t.id),
      invalidate: () => ref.invalidate(albumTracksProvider(widget.id)),
      fetch: () => _read(orSaved: false),
      onFresh: (tracks) {
        _tracks = _inAlbumOrder(tracks);
        followPicks(_tracks);
        _pager.replaceItems(_tracks);
      },
    )..listen(ref);
  }

  @override
  void dispose() {
    _live.dispose();
    _pager.dispose();
    super.dispose();
  }

  Future<List<MediaEntity>> _read({bool orSaved = true}) {
    final tracks = albumTracksProvider(widget.id);
    return readTracks(widget.id, tracks, tracks.future, orSaved: orSaved);
  }

  Future<void> _refresh() {
    ref.invalidate(albumTracksProvider(widget.id));
    ref.invalidate(serverItemProvider(widget.id));
    return _pager.refreshAndWait();
  }

  @override
  Future<Iterable<(int, MediaEntity)>> everySong() async =>
      savedCopy ? const [] : _tracks.indexed;

  /// Who the album is by when it does not say: its tracks' artists.
  String? _artistsOfTracks(AppLocalizations l10n) {
    if (_tracks.isEmpty) return null;
    final names = {
      for (final t in _tracks)
        if (t.artist case final a? when a.isNotEmpty) a,
    };
    return names.isEmpty || names.length > 3
        ? l10n.variousArtists
        : names.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    if (savedCopy) {
      return DownloadedAlbumPage(albumId: widget.id, onRefresh: _refresh);
    }
    final l10n = AppLocalizations.of(context);
    final details = ref.watch(itemEntityProvider(widget.id));
    final album = details.value ?? widget.album;
    // Friends who listen to it, matched by name: ids mean nothing across
    // libraries.
    final together = ref.watch(friendsTogetherProvider);
    final friends = album == null
        ? FriendMatches.none
        : ref.watch(
            friendsControllerProvider.select(
              (s) => albumFriendMatches(
                s,
                artist: album.artist,
                album: album.name,
                together: together,
              ),
            ),
          );
    final marks = album == null
        ? TrackFriendMarks.none
        : ref.watch(
            friendsControllerProvider.select(
              (s) => albumTrackFriendMarks(
                s,
                artist: album.artist,
                album: album.name,
                together: together,
              ),
            ),
          );
    final entity =
        album ??
        MediaEntity(id: widget.id, name: '', type: MediaItemType.album);
    final artist = album?.artist;
    final unsigned =
        artist == null || artist.isEmpty || artist == 'Unknown Artist';
    final tracks = _tracks.isEmpty ? null : _tracks;
    // All of it in, there is nothing to say of each song.
    final sign =
        ref.watch(collectingProvider) &&
            ref.watch(collectionProvider.select((c) => !c.holds(entity)))
        ? SignShow.quiet
        : null;
    // A room host's album is only played.
    final host = watchHostLibrary(context, ref) != null;
    final gone = watchPinGone(context, ref, entity, details);

    return DetailPage(
      artwork: DetailCover(entity),
      cover: entity.toArtworkRef(ref.watch(currentServerIdProvider)),
      title: album?.name,
      subtitle: unsigned
          ? DetailArtist(name: _artistsOfTracks(l10n))
          : DetailArtist(name: artist, id: album?.artistId),
      meta: detailMetaLine(
        l10n,
        year: entityYear(entity),
        tracks: tracks?.length,
        duration: totalDuration(_tracks),
      ),
      genres: entity.genres,
      actions: [
        DetailPlayButton(tracks: tracks, entity: entity),
        DetailFavouriteButton(
          entity: entity,
          enabled: details.hasValue,
          onChanged: () => ref.invalidate(favoriteAlbumsProvider),
        ),
        DetailShuffleButton(tracks: tracks, from: QueueSource.of(entity)),
        // On a phone it is in the ⋯: the line is Play's.
        if (context.isWide)
          DetailDownloadButton(collection: entity, tracks: tracks),
      ],
      menu: DetailMenuButton(entity: entity, currentPageId: widget.id),
      onRefresh: _refresh,
      slivers: gone != null
          ? [gone]
          : [
              ValueListenableBuilder<isp.PagingState<int, MediaEntity>>(
                valueListenable: _pager.raw,
                builder: (context, state, _) => SliverPaged(
                  state: state,
                  items: state.items,
                  loading: const SliverToBoxAdapter(
                    child: LoadingSegments(lead: false, subtitle: false),
                  ),
                  empty: PageMessage(
                    icon: AppIcons.music_note,
                    title: l10n.libraryNoTracksFound,
                    message: l10n.libraryNoTracksInAlbumMessage,
                    onAction: _refresh,
                    actionLabel: l10n.refresh,
                  ),
                  onRetry: _refresh,
                  builder: (context) => _rows(
                    l10n,
                    entity,
                    state.items,
                    unsigned ? null : artist,
                    marks,
                    sign: sign,
                    host: host,
                  ),
                ),
              ),
              if (tracks != null && !friends.isEmpty)
                DetailAside(child: ListeningFriends(matches: friends)),
              if (tracks != null) _ReleaseDate(album: entity),
              if (tracks != null) SliverOtherAlbums(album: entity),
              if (tracks != null) SliverSimilar(entity: entity),
            ],
    );
  }

  Widget _rows(
    AppLocalizations l10n,
    MediaEntity album,
    List<MediaEntity> tracks,
    String? artist,
    TrackFriendMarks marks, {
    required SignShow? sign,
    required bool host,
  }) {
    // In playing order; of several discs, each a list under its heading.
    final discs = <(int disc, int start, int count)>[];
    for (final (i, t) in tracks.indexed) {
      final disc = t.parentIndexNumber ?? 1;
      if (discs.lastOrNull case (
        final last,
        final start,
        final count,
      ) when last == disc) {
        discs.last = (disc, start, count + 1);
      } else {
        discs.add((disc, i, 1));
      }
    }
    return SliverMainAxisGroup(
      slivers: [
        for (final (i, (disc, start, count)) in discs.indexed) ...[
          if (discs.length > 1)
            _Disc(l10n.libraryDiscNumber(disc), first: i == 0),
          SliverRows(
            itemCount: count,
            itemBuilder: (context, i, place) {
              final index = start + i;
              final track = tracks[index];
              final mark = marks[track.name];
              void play() => ref
                  .read(playerControllerProvider.notifier)
                  .playAlbum(
                    tracks,
                    initialIndex: index,
                    from: QueueSource.of(album),
                  );
              TrackRow row({
                required bool chosen,
                required VoidCallback? onSelect,
                required VoidCallback onTap,
              }) => TrackRow(
                key: ValueKey(track.id),
                track: track,
                place: place,
                number: track.indexNumber ?? index + 1,
                omitArtist: artist,
                excludeAlbumId: widget.id,
                sign: sign,
                mark: mark == null ? null : TrackFriendMarkView(mark: mark),
                chosen: chosen,
                onSelect: onSelect,
                onTap: onTap,
              );
              if (host) {
                return HostTrackDrag(
                  track: track,
                  child: row(chosen: false, onSelect: null, onTap: play),
                );
              }
              return SelectableTrackRow(
                key: ValueKey(track.id),
                track: track,
                index: index,
                around: () => tracks.indexed,
                place: place,
                onPlay: play,
                row: row,
              );
            },
          ),
        ],
      ],
    );
  }
}

/// Where a disc of several starts.
class _Disc extends StatelessWidget {
  final String label;
  final bool first;

  const _Disc(this.label, {required this.first});

  @override
  Widget build(BuildContext context) => PageSliver(
    child: Padding(
      padding: EdgeInsets.only(
        top: first ? 0 : FlumaelTokens.sectionGapDense,
        bottom: FlumaelTokens.controlGap,
      ),
      child: Semantics(
        header: true,
        child: TitleText(label, role: TitleRole.group),
      ),
    ),
  );
}

/// The day an album came out, in the middle under its tracks.
class _ReleaseDate extends StatelessWidget {
  final MediaEntity album;

  const _ReleaseDate({required this.album});

  @override
  Widget build(BuildContext context) {
    final date = DateTime.tryParse(album.releaseDate ?? '');
    if (date == null) return const SliverToBoxAdapter();
    return PageSliver(
      child: Padding(
        padding: const EdgeInsets.only(top: FlumaelTokens.itemGap),
        child: Text(
          DateFormat.yMMMMd(
            Localizations.localeOf(context).toString(),
          ).format(date),
          textAlign: TextAlign.center,
          style: FlumaelTokens.meta(color: FlumaelTokens.of(context).inkMuted),
        ),
      ),
    );
  }
}
