import 'dart:async';

import 'package:flumael/infrastructure/collection/collection_finder.dart'
    show foldedName;
import 'package:flumael/infrastructure/domain/library_changes.dart';
import 'package:flumael/infrastructure/domain/m3u.dart';
import 'package:flumael/infrastructure/downloads/kept_playlists.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/route_settled.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/shared/controllers/live_track_list.dart';
import 'package:flumael/shared/controllers/paged_data_controller.dart';
import 'package:flumael/shared/providers/library_cache.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/providers/live_library_updates.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/detail/detail_actions.dart';
import 'package:flumael/shared/widgets/detail/detail_page.dart';
import 'package:flumael/shared/widgets/detail/detail_words.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/dialogs/rename_playlist_dialog.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/search_pill.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/leaving_rows.dart';
import 'package:flumael/shared/widgets/library/selectable_track_row.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/shared/widgets/states/sliver_paged.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/library/pages/downloaded_album_page.dart';
import 'package:flumael/views/library/providers/library_counts.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flumael/views/library/providers/playlist_entity.dart';
import 'package:flumael/views/library/sheets/add_tracks_sheet.dart';
import 'package:flumael/views/library/utils/picks_tracks.dart';
import 'package:flumael/views/library/utils/pin_gone.dart';
import 'package:flumael/views/library/utils/put_back.dart';
import 'package:flumael/views/library/utils/saved_copy.dart';
import 'package:flumael/views/library/widgets/download_questions.dart';
import 'package:flumael/views/library/widgets/reorderable_track_list.dart';
import 'package:flumael/views/library/widgets/selection_actions.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart'
    as isp;
import 'package:material_ui/material_ui.dart';

class PlaylistPage extends ConsumerStatefulWidget {
  final String id;

  /// What is known of it already, shown until the server answers.
  final MediaEntity? playlist;

  const PlaylistPage({super.key, required this.id, this.playlist});

  @override
  ConsumerState<PlaylistPage> createState() => _PlaylistPageState();
}

class _PlaylistPageState extends ConsumerState<PlaylistPage>
    with SavedCopy<PlaylistPage>, PicksTracks<PlaylistPage> {
  late final PagedDataController<MediaEntity> _pager;
  late final LiveTrackList _live;
  List<MediaEntity> _tracks = const [];

  /// Entries just taken out, folding away.
  late final LeavingRows<MediaEntity> _leaving = LeavingRows<MediaEntity>(() {
    if (!mounted) return;
    setState(() {
      if (_leaving.isEmpty) _last = const [];
    });
  });

  /// The last entry of all while it folds: the list is not empty before.
  List<MediaEntity> _last = const [];

  /// From how many songs on there is a field to find one.
  static const int _findOver = 50;

  final TextEditingController _find = TextEditingController();

  /// What is looked for, as [foldedName] writes it; empty for nothing.
  String _wanted = '';

  /// Drops the list kept for the next time, also once the page is closed.
  late final VoidCallback _forget;

  String get _cacheKey => 'playlist_tracks_${widget.id}';

  @override
  void initState() {
    super.initState();
    final cache = ref.read(libraryScreenCacheProvider);
    final key = _cacheKey;
    _forget = () => cache.clear(key);
    final cached = cache.get(key);
    if (cached != null) _tracks = cached;
    _pager = PagedDataController(
      holdFirstPageUntil: () => routeSettled(context),
      cachedItems: cached,
      onItemsUpdated: (items) {
        cache.set(_cacheKey, items);
        if (mounted) setState(() {});
      },
      // The whole playlist is one request.
      isLastPageCheck: (_) => true,
      fetchPage: (_) async {
        final tracks = await _read();
        followPicks(tracks);
        return _tracks = tracks;
      },
    );
    // A change on the server to this playlist or one of its tracks swaps the
    // list in place.
    _live = LiveTrackList(
      itemId: widget.id,
      trackIds: () => _tracks.map((t) => t.id),
      invalidate: () => ref.invalidate(playlistTracksProvider(widget.id)),
      fetch: () => _read(orSaved: false),
      onFresh: (tracks) {
        // The same list lets an entry taken out here go on folding.
        const keys = ReorderableTrackList.keysOf;
        if (!listEquals(keys(tracks), keys(_tracks))) _leaving.nextAtOnce();
        _tracks = tracks;
        followPicks(tracks);
        _pager.replaceItems(tracks);
      },
    )..listen(ref);
  }

  @override
  void dispose() {
    _find.dispose();
    _leaving.dispose();
    _live.dispose();
    _pager.dispose();
    super.dispose();
  }

  /// The server took [gone] out: only their rows leave, and the playlist is
  /// read again behind them.
  void _removed(List<MediaEntity> gone) {
    if (!mounted) return _forget();
    final before = _tracks;
    final places = [
      for (final (i, t) in before.indexed)
        if (gone.any(
          (g) => g.playlistItemId == null
              ? t.id == g.id
              : t.playlistItemId == g.playlistItemId,
        ))
          i,
    ];
    if (places.isNotEmpty) {
      _sayRemoved(before, places);
      final out = places.toSet();
      final left = [
        for (final (i, t) in before.indexed)
          if (!out.contains(i)) t,
      ];
      _last = left.isEmpty && !FlumaelMotion.reduced(context)
          ? _tracks
          : const [];
      _tracks = left;
      followPicks(left);
      _pager.replaceItems(left);
    }
    ref.invalidate(serverItemProvider(widget.id));
    unawaited(_live.refresh());
  }

  /// Says it, with the way back only where the server can put a song in its
  /// old place.
  void _sayRemoved(List<MediaEntity> before, List<int> places) {
    final l10n = AppLocalizations.of(context);
    final service = ref.read(catalogueServiceProvider);
    final count = places.length;
    VoidCallback? undo;
    if (service.capabilities.playlistReorder) {
      final back = PutBack(
        service: service,
        playlistId: widget.id,
        before: before,
        gone: places,
      );
      // The page may be gone by then.
      final container = ProviderScope.containerOf(context, listen: false);
      final navigator = Navigator.of(context, rootNavigator: true);
      final id = widget.id;
      Future<void> run() async {
        try {
          await back.run();
        } catch (e, s) {
          ErrorReporter.report(e, s, source: 'playlist-restore');
          if (navigator.mounted) {
            unawaited(
              ErrorDialog.failure(
                navigator.context,
                back.added
                    ? l10n.playlistMoveFailed
                    : l10n.playlistRestoreFailed(count),
                e,
                onRetry: () => unawaited(run()),
              ),
            );
          }
        }
        container.invalidate(playlistTracksProvider(id));
        container.invalidate(serverItemProvider(id));
        container.read(keptPlaylistsProvider).changed(id);
        container.read(libraryScreenCacheProvider).clear('playlist_tracks_$id');
        container
            .read(libraryLiveChangesProvider.notifier)
            .publish(LibraryChange(updated: {id}));
      }

      undo = () => unawaited(run());
    }
    showAppMessage(
      ScaffoldMessenger.maybeOf(context),
      l10n.playlistRemoved(count, before[places.first].name),
      onUndo: undo,
    );
  }

  Future<void> _takeOut(List<MediaEntity> picked) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(catalogueServiceProvider)
          .removeFromPlaylist(widget.id, picked);
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'playlist-remove');
      if (!mounted) return;
      // Some may have gone.
      unawaited(_live.refresh());
      await ErrorDialog.failure(
        context,
        l10n.menuRemoveFromPlaylistFailed(picked.length),
        e,
        onRetry: () => unawaited(_takeOut(picked)),
      );
      return;
    }
    _removed(picked);
  }

  void _onFind(String words) {
    // A line of signs alone looks for nothing.
    final wanted = words.trim().isEmpty ? '' : foldedName(words);
    if (wanted == _wanted) return;
    // Rows that are not shown have not left.
    _leaving.nextAtOnce();
    setState(() => _wanted = wanted);
  }

  static bool _matches(MediaEntity t, String wanted) => [
    t.name,
    ...t.artistNames,
    ?t.artist,
    ?t.album,
  ].any((words) => foldedName(words).contains(wanted));

  Future<List<MediaEntity>> _read({bool orSaved = true}) {
    final tracks = playlistTracksProvider(widget.id);
    return readTracks(widget.id, tracks, tracks.future, orSaved: orSaved);
  }

  Future<void> _refresh() {
    ref.invalidate(playlistTracksProvider(widget.id));
    ref.invalidate(serverItemProvider(widget.id));
    return _pager.refreshAndWait();
  }

  /// Reads the playlist again after its tracks changed here.
  void _reload() {
    _tracks = const [];
    ref.invalidate(libraryCountProvider(LibrarySortCategory.playlists));
    ref.read(keptPlaylistsProvider).changed(widget.id);
    unawaited(_refresh());
  }

  Future<void> _addTracks(MediaEntity playlist) async {
    await AddTracksSheet.show(context, playlist: playlist);
    // Whatever closed the sheet: a track added before still has to show.
    if (mounted) _reload();
  }

  void _deleted(String id) {
    ref.read(libraryScreenCacheProvider).removeEntity(id);
    ref.invalidate(libraryCountProvider(LibrarySortCategory.playlists));
    ref.invalidate(playlistTracksProvider(id));
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    if (savedCopy) {
      return DownloadedAlbumPage(albumId: widget.id, onRefresh: _refresh);
    }
    final l10n = AppLocalizations.of(context);
    final details = ref.watch(playlistEntityProvider(widget.id));
    final playlist = details.value ?? widget.playlist;
    final entity =
        playlist ??
        MediaEntity(id: widget.id, name: '', type: MediaItemType.playlist);
    // A room host's playlist is read only.
    final host = watchHostLibrary(context, ref) != null;
    final tracks = _tracks.isEmpty ? null : _tracks;
    final picking = watchPicking() && !host;
    final gone = watchPinGone(context, ref, entity, details);

    final linkAlign = context.isWide ? null : TextAlign.center;
    final linkStyle = FlumaelTokens.meta(
      color: FlumaelTokens.of(context).onSurfaceVariant,
    );

    return DetailPage(
      artwork: DetailCover(entity),
      cover: entity.toArtworkRef(ref.watch(currentServerIdProvider)),
      title: playlist?.name,
      subtitle: DetailArtist(name: playlistArtistsLine(l10n, _tracks)),
      meta: detailMetaLine(
        l10n,
        tracks: tracks?.length,
        duration: totalDuration(_tracks),
      ),
      links: entity.smart
          ? Text(
              M3u.isFile(widget.id)
                  ? l10n.playlistFromFile
                  : l10n.playlistSmart,
              textAlign: linkAlign,
              style: linkStyle,
            )
          : host
          ? null
          : LeftOutLine(widget.id, textAlign: linkAlign, style: linkStyle),
      actions: [
        DetailPlayButton(tracks: tracks, entity: entity),
        DetailFavouriteButton(entity: entity),
        DetailShuffleButton(tracks: tracks, from: QueueSource.of(entity)),
        // On a phone it is in the ⋯: the line is Play's.
        if (context.isWide)
          DetailDownloadButton(collection: entity, tracks: tracks),
      ],
      menu: DetailMenuButton(
        entity: entity,
        currentPageId: widget.id,
        onRenamePlaylist: () => RenamePlaylistDialog.show(context, ref, entity),
        onAddTracks: () => _addTracks(entity),
        onPlaylistDeleted: _deleted,
      ),
      onRefresh: _refresh,
      foot: picking
          ? SelectionActions(onRemove: entity.smart ? null : _takeOut)
          : null,
      slivers: gone != null
          ? [gone]
          : [
              if (_tracks.length > _findOver || _wanted.isNotEmpty)
                PageSliver(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      bottom: FlumaelTokens.itemGap,
                    ),
                    child: SearchPill(
                      controller: _find,
                      hint: l10n.playlistFind(entity.name),
                      onChanged: _onFind,
                    ),
                  ),
                ),
              ValueListenableBuilder<isp.PagingState<int, MediaEntity>>(
                valueListenable: _pager.raw,
                builder: (context, state, _) => SliverPaged(
                  state: state,
                  items: state.items.isEmpty ? _last : state.items,
                  loading: const SliverToBoxAdapter(child: LoadingSegments()),
                  empty: PageMessage(
                    icon: AppIcons.queue_music,
                    title: l10n.libraryNoTracksYet,
                    message: l10n.libraryNoTracksInPlaylistMessage,
                    onAction: host || entity.smart
                        ? null
                        : () => _addTracks(entity),
                    actionLabel: l10n.libraryAddTracks,
                  ),
                  onRetry: _reload,
                  builder: (context) => _wanted.isEmpty
                      ? _rows(entity, state.items, host: host)
                      : _found(entity, state.items, host: host),
                ),
              ),
            ],
    );
  }

  Widget _rows(
    MediaEntity playlist,
    List<MediaEntity> tracks, {
    required bool host,
  }) {
    final from = QueueSource.of(playlist);
    final player = ref.read(playerControllerProvider.notifier);
    final service = ref.watch(catalogueServiceProvider);
    if (!host && !playlist.smart && service.capabilities.playlistReorder) {
      return ReorderableTrackList(
        tracks: tracks,
        playlistId: widget.id,
        leaving: _leaving,
        onRemoved: (track) => _removed([track]),
        onOrder: followPicks,
        onPlay: (order, i) =>
            player.playAlbum(order, initialIndex: i, from: from),
        onMove: (track, to, after) =>
            service.movePlaylistItem(widget.id, track, to, after: after),
        onMoved: (order) {
          // One was taken out while the move was on its way.
          if (order.length != _tracks.length) {
            unawaited(_live.refresh());
            return;
          }
          setState(() => _tracks = order);
          ref.read(libraryScreenCacheProvider).set(_cacheKey, order);
          ref.invalidate(playlistTracksProvider(widget.id));
        },
      );
    }
    final shown = _leaving.arrange(
      context,
      ReorderableTrackList.keysOf(tracks),
      tracks,
    );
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
        return _row(
          tracks,
          i,
          place,
          () => tracks.indexed,
          host: host,
          fixed: playlist.smart,
          onPlay: () => player.playAlbum(tracks, initialIndex: i, from: from),
        );
      },
    );
  }

  /// The songs that match what is looked for, in their order, which cannot be
  /// changed meanwhile. One that is pressed plays the playlist from there.
  Widget _found(
    MediaEntity playlist,
    List<MediaEntity> tracks, {
    required bool host,
  }) {
    final found = [
      for (final (i, t) in tracks.indexed)
        if (_matches(t, _wanted)) (i, t),
    ];
    if (found.isEmpty) {
      return SliverToBoxAdapter(
        child: PageMessage(
          icon: AppIcons.search,
          title: AppLocalizations.of(
            context,
          ).libraryAddTracksNone(_find.text.trim()),
        ),
      );
    }
    return SliverRows(
      itemCount: found.length,
      itemBuilder: (context, at, place) => _row(
        tracks,
        found[at].$1,
        place,
        () => found,
        host: host,
        fixed: playlist.smart,
        onPlay: () => ref
            .read(playerControllerProvider.notifier)
            .playAlbum(
              tracks,
              initialIndex: found[at].$1,
              from: QueueSource.of(playlist),
            ),
      ),
    );
  }

  /// A row that stays where it is: [i] is its place in the playlist, [around]
  /// what is shown round it. A [fixed] playlist's songs stay in it.
  Widget _row(
    List<MediaEntity> tracks,
    int i,
    RowPlace place,
    Iterable<(int, MediaEntity)> Function() around, {
    required bool host,
    required bool fixed,
    required VoidCallback onPlay,
  }) {
    final track = tracks[i];
    if (host) {
      return TrackRow(track: track, place: place, onTap: onPlay);
    }
    return SelectableTrackRow(
      track: track,
      index: i,
      around: around,
      place: place,
      onPlay: onPlay,
      row: ({required chosen, required onSelect, required onTap}) => TrackRow(
        track: track,
        place: place,
        playlistId: fixed ? null : widget.id,
        onRemovedFromPlaylist: fixed ? null : (_) => _removed([track]),
        chosen: chosen,
        onSelect: onSelect,
        onTap: onTap,
      ),
    );
  }
}
