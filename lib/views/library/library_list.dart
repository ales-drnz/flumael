import 'dart:async';

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/shared/controllers/far_pages.dart';
import 'package:flumael/shared/controllers/paged_data_controller.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/library_cache.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/dialogs/create_playlist_dialog.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/dialogs/rename_playlist_dialog.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/cover_morph.dart';
import 'package:flumael/shared/widgets/library/genre_tiles.dart';
import 'package:flumael/shared/widgets/library/selectable_track_row.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/shared/widgets/states/sliver_paged.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/views/library/pages/downloaded_album_page.dart';
import 'package:flumael/views/library/providers/library_counts.dart';
import 'package:flumael/views/library/providers/library_filters.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flumael/views/library/utils/library_downloaded_source.dart';
import 'package:flumael/views/library/utils/library_playback_utils.dart';
import 'package:flumael/views/library/utils/picks_tracks.dart';
import 'package:flumael/views/library/widgets/letter_scroll.dart';
import 'package:flumael/views/library/widgets/list_controls.dart';
import 'package:flumael/views/library/widgets/nothing_chosen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart'
    as isp;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// One section of the Library: every album, artist, song, genre or playlist,
/// a page at a time, in the section's order and through its filters.
class LibraryList extends ConsumerStatefulWidget {
  final LibrarySortCategory category;

  const LibraryList({super.key, required this.category});

  @override
  ConsumerState<LibraryList> createState() => _LibraryListState();
}

class _LibraryListState extends ConsumerState<LibraryList> with PicksTracks {
  late final PagedDataController<MediaEntity> _pager;

  /// The head of the list, by which its scroll view is found.
  final _head = GlobalKey();

  final _morph = GlobalKey<CoverMorphState>();

  /// Another list is on its way, narrowed, in another order, or of everything
  /// after what was chosen: what is in both goes from its old place to the new
  /// one.
  bool _turning = false;

  /// Counts the lists asked for: the answer to one before the last turns
  /// nothing.
  int _reads = 0;

  /// The count last shown: it stays until the next one is known.
  int? _counted;

  /// Of the songs' sliver, for the thumb of the letters.
  final _songs = GlobalKey();

  late final FarPages<MediaEntity> _far;

  /// Whether the list went past what is read in order: it then has all its
  /// rows, and those not here yet are shapes.
  bool _jumped = false;

  /// Whether a failed page was already said, since the last jump.
  bool _told = false;

  LibrarySortCategory get _category => widget.category;
  Set<LibraryFilter> get _filters =>
      ref.read(libraryFiltersProvider(_category));
  String get _cacheKey => filteredCacheKey(_category.name, _filters);

  @override
  void initState() {
    super.initState();
    _pager = PagedDataController(
      cachedItems: ref.read(libraryScreenCacheProvider).get(_cacheKey),
      cacheKey: () => _cacheKey,
      onCacheUpdate: (key, items) {
        if (mounted) ref.read(libraryScreenCacheProvider).set(key, items);
      },
      // The downloaded list comes whole, in one "page".
      isLastPageCheck: (items) =>
          _filters.contains(LibraryFilter.downloaded) || items.length < 50,
      fetchPage: _page,
    );
    _far = FarPages(fetchPage: _fetch, onError: _farFailed)
      ..addListener(() => setState(() {}));
  }

  /// A page of the list; the first one after the Library has turned finds what
  /// is on screen taken, to go from there to its new place.
  Future<List<MediaEntity>> _page(int start) async {
    final read = _reads;
    final items = await _fetch(start);
    final frames = WidgetsBinding.instance;
    // What is taken is what is on screen: with the list back at its start.
    if (_turning && start == 0 && frames.hasScheduledFrame) {
      await frames.endOfFrame;
    }
    if (_turning && start == 0 && read == _reads && mounted) {
      _turning = false;
      if (!TickerMode.valuesOf(context).enabled) return items;
      _morph.currentState?.take(
        toGrid:
            ref.read(librarySortControllerProvider(_category)).viewMode ==
            LibraryViewMode.grid,
        ids: [for (final e in items) e.id],
      );
    }
    return items;
  }

  void _farFailed(Object error, StackTrace _) {
    if (!mounted || _told) return;
    _told = true;
    ErrorDialog.failure(
      context,
      AppLocalizations.of(context).commonAnErrorOccurred,
      error,
    );
  }

  @override
  bool get listsSongs => _category == LibrarySortCategory.songs;

  /// What is on screen of the pages read so far.
  List<MediaEntity> _shown = const [];

  @override
  Future<Iterable<(int, MediaEntity)>> everySong() async {
    final songs = await _pager.everyItem(
      (start, limit) => _fetch(start, limit: limit),
      shown: _shown,
    );
    // By chance, a server may give one twice.
    final ids = <String>{};
    return [
      for (final (i, song) in songs.indexed)
        if (ids.add(song.id)) (i, song),
    ];
  }

  Future<List<MediaEntity>> _fetch(int start, {int limit = 50}) async {
    final filters = _filters;
    final service = ref.read(musicServiceProvider);
    final sort = ref.read(librarySortControllerProvider(_category));
    if (filters.contains(LibraryFilter.downloaded)) {
      return start > 0
          ? const []
          : downloadedLibraryItems(ref, _category, filters, sort);
    }
    final sortBy = sort.fieldFor(_category, service.capabilities);
    final descending = sort.sortOrder.value;
    final favourites = filters.contains(LibraryFilter.favorites);
    final played = filters.contains(LibraryFilter.unplayed)
        ? PlayedFilter.unplayed
        : PlayedFilter.any;
    return switch (_category) {
      LibrarySortCategory.albums => service.getAlbums(
        startIndex: start,
        sortBy: sortBy,
        descending: descending,
        isFavorite: favourites,
        played: played,
      ),
      LibrarySortCategory.artists => service.getArtists(
        startIndex: start,
        sortBy: sortBy,
        descending: descending,
        isFavorite: favourites,
        played: played,
      ),
      LibrarySortCategory.genres => service.getGenres(startIndex: start),
      LibrarySortCategory.playlists => service.getPlaylists(
        startIndex: start,
        sortBy: sortBy,
        descending: descending,
        favoritesOnly: favourites,
      ),
      _ => service.getSongs(
        startIndex: start,
        limit: limit,
        sortBy: sortBy,
        descending: descending,
        isFavorite: favourites,
        played: played,
      ),
    };
  }

  @override
  void dispose() {
    _far.dispose();
    _pager.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.read(libraryScreenCacheProvider).clear(_cacheKey);
    ref.invalidate(libraryCountProvider(_category));
    if (_category == LibrarySortCategory.songs) {
      ref.invalidate(songLettersProvider);
    }
    _far.clear();
    _jumped = false;
    await _pager.refreshAndWait();
    if (mounted) await ref.read(libraryCountProvider(_category).future);
  }

  /// Another list than the one on screen: read from its start, seen from it.
  void _readAnother() {
    _turning = true;
    _reads++;
    picks.clear();
    final head = _head.currentContext;
    if (head != null) Scrollable.of(head).position.jumpTo(0);
    _refresh();
  }

  /// What is on screen: the pages read so far with this app's own changes
  /// over them — favourites, and playlists renamed here.
  List<MediaEntity> _overlaid(List<MediaEntity> loaded, bool favourites) {
    final type = switch (_category) {
      LibrarySortCategory.albums => MediaItemType.album,
      LibrarySortCategory.artists => MediaItemType.artist,
      LibrarySortCategory.playlists => MediaItemType.playlist,
      LibrarySortCategory.genres => null,
      _ => MediaItemType.song,
    };
    if (type == null) return loaded;
    final playlists = type == MediaItemType.playlist;
    final items = applyFavoriteOverlay(
      ref,
      loaded,
      filterToFavorites: favourites,
      mergeAdditionsOfType: favourites ? type : null,
    );
    if (!playlists) return items;
    final names = ref.watch(nameOverridesProvider);
    return [
      if (!favourites &&
          ref.watch(
            musicServiceProvider.select((s) => s.capabilities.favourites),
          ))
        favouriteSongsPlaylist(AppLocalizations.of(context).favouriteSongs),
      for (final p in items)
        if (names[p.id] case final name?) p.copyWith(name: name) else p,
    ];
  }

  /// The songs a Play or a Shuffle is waiting for: another press takes its
  /// place.
  RequestScope? _starting;
  bool _startingShuffle = false;

  Future<void> _play(List<MediaEntity> items, {required bool shuffle}) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final player = ref.read(playerControllerProvider.notifier);
    final service = ref.read(musicServiceProvider);
    final downloads = ref.read(downloadServiceProvider.notifier);
    final sort = ref.read(librarySortControllerProvider(_category));
    final filters = _filters;
    _starting?.cancel();
    final starting = RequestScope();
    final ask = player.askToPlay();
    setState(() {
      _starting = starting;
      _startingShuffle = shuffle;
    });
    try {
      final tracks = await starting.run(
        () => libraryTracksToPlay(
          service: service,
          downloads: downloads,
          category: _category,
          sort: sort,
          filters: filters,
          items: items,
          whole: filters.isNotEmpty && _pager.isLastPage,
          shuffle: shuffle,
        ),
      );
      if (starting.isCancelled) return;
      if (tracks.isEmpty) return;
      await (shuffle
          ? player.shufflePlay(tracks, unordered: true, ask: ask)
          : player.playAlbum(tracks, ask: ask));
    } catch (e, s) {
      if (starting.isCancelled || isRequestCancelled(e)) return;
      ErrorReporter.report(e, s, source: 'library-play');
      if (navigator.mounted) {
        unawaited(
          ErrorDialog.failure(
            navigator.context,
            l10n.menuPlayFailed('other'),
            e,
            onRetry: () {
              if (mounted) unawaited(_play(items, shuffle: shuffle));
            },
          ),
        );
      }
    } finally {
      if (mounted && identical(_starting, starting)) {
        setState(() => _starting = null);
      }
    }
  }

  /// The letters of the songs as they are listed, or null where they are not
  /// known: [known] by the library, or read off the names of a list that is
  /// all here. A server files "The" under the next word, and says nothing of
  /// it: names that are not in the order of their letters are not used.
  List<LetterRun>? _letters(
    List<MediaEntity> items,
    List<LetterRun>? known, {
    required int? total,
    required bool all,
    required bool descending,
  }) {
    if (total == null || total < LetterScroll.least) return null;
    if (known != null) {
      // The index is changing under the list.
      if (known.fold(0, (n, run) => n + run.count) != total) return null;
      return descending ? known.reversed.toList() : known;
    }
    if (!all) return null;
    final runs = letterRuns([for (final e in items) (e.name, 1)]);
    return {for (final run in runs) run.letter}.length == runs.length
        ? runs
        : null;
  }

  /// The list is about to go past what is read in order.
  void _jump() {
    _told = false;
    if (!_jumped) setState(() => _jumped = true);
  }

  /// The songs on both sides of [index] that are here, and where they start.
  (List<MediaEntity>, int) _around(int index, MediaEntity? Function(int) at) {
    var first = index;
    while (first > 0 && at(first - 1) != null) {
      first--;
    }
    final run = <MediaEntity>[];
    for (var i = first; ; i++) {
      final track = at(i);
      if (track == null) return (run, first);
      run.add(track);
    }
  }

  Widget _songRows(List<MediaEntity> items, List<LetterRun>? letters) {
    final total = _jumped && letters != null
        ? letters.fold(0, (n, run) => n + run.count)
        : items.length;
    MediaEntity? at(int i) => i < items.length
        ? items[i]
        : i < total
        ? _far.at(i)
        : null;
    return SliverRows(
      listKey: _songs,
      prototype: letters == null
          ? null
          : const LoadingSegments().row(RowPlace.of(0, 2), 0),
      itemCount: total,
      itemBuilder: (context, i, place) {
        final read = _pager.raw.value;
        if (i < items.length) {
          _pager.prefetchNear(i, items.length);
        } else if (i < items.length + _pager.pageSize &&
            read.error == null &&
            read.hasNextPage) {
          _pager.prefetchNear(items.length, items.length);
        } else {
          _far.want(i);
        }
        final track = at(i);
        if (track == null) {
          return ExcludeSemantics(child: const LoadingSegments().row(place, i));
        }
        void play() {
          final (tracks, first) = _around(i, at);
          ref
              .read(playerControllerProvider.notifier)
              .playAlbum(tracks, initialIndex: i - first);
        }

        final key = ValueKey(track.id);
        if (!_picks(context)) {
          return HostTrackDrag(
            key: key,
            track: track,
            child: TrackRow(track: track, place: place, onTap: play),
          );
        }
        return SelectableTrackRow(
          key: key,
          track: track,
          index: i,
          around: () {
            final (tracks, first) = _around(i, at);
            return tracks.indexed.map((e) => (first + e.$1, e.$2));
          },
          place: place,
          onPlay: play,
        );
      },
    );
  }

  void _newPlaylist() => CreatePlaylistDialog.show(context, ref);

  void _playlistMade() {
    if (_category != LibrarySortCategory.playlists) return;
    ref.read(libraryScreenCacheProvider).clear(_cacheKey);
    ref.invalidate(libraryCountProvider(_category));
    _pager.refresh();
  }

  void _playlistDeleted(String id) {
    ref.read(libraryScreenCacheProvider).removeEntity(id);
    ref.invalidate(libraryCountProvider(_category));
    ref.invalidate(playlistTracksProvider(id));
  }

  /// Twenty thousand is written 20.000.
  String _figure(AppLocalizations l10n, int n) =>
      NumberFormat.decimalPattern(l10n.localeName).format(n);

  String _countLabel(AppLocalizations l10n, int n) =>
      _countWords(l10n, n).replaceFirst('$n', _figure(l10n, n));

  String _countWords(AppLocalizations l10n, int n) => switch (_category) {
    LibrarySortCategory.albums => l10n.albumCount(n),
    LibrarySortCategory.artists => l10n.libraryArtistCount(n),
    LibrarySortCategory.genres => l10n.genreCount(n),
    LibrarySortCategory.playlists => l10n.libraryPlaylistCount(n),
    _ => l10n.songCount(n),
  };

  /// Only what is chosen is shown, and nothing is yet.
  bool get _nothingChosen =>
      ref.read(collectingProvider) &&
      ref.read(collectionProvider).pieces.isEmpty &&
      _category != LibrarySortCategory.playlists;

  PageMessage _empty(AppLocalizations l10n, {required bool creates}) {
    if (_nothingChosen) return nothingChosen(context, ref);
    if (creates && _filters.isEmpty) {
      return PageMessage(
        icon: AppIcons.queue_music,
        title: l10n.libraryNoPlaylists,
        message: l10n.libraryNoPlaylistsMessage,
        actionLabel: l10n.libraryNewPlaylist,
        onAction: _newPlaylist,
      );
    }
    final (icon, title) = switch (_category) {
      LibrarySortCategory.albums => (AppIcons.album, l10n.libraryNoAlbumsFound),
      LibrarySortCategory.artists => (
        AppIcons.person,
        l10n.libraryNoArtistsFound,
      ),
      LibrarySortCategory.genres => (AppIcons.sell, l10n.libraryNoGenresFound),
      LibrarySortCategory.playlists => (
        AppIcons.queue_music,
        l10n.commonNoPlaylistsFound,
      ),
      _ => (AppIcons.music_note, l10n.libraryNoSongsFound),
    };
    return PageMessage(
      icon: icon,
      title: title,
      message: _filters.isNotEmpty
          ? l10n.libraryNoMatchMessage
          : l10n.libraryEmptyMessage,
      onAction: _filters.isNotEmpty
          ? () => ref
                .read(libraryFiltersProvider(_category).notifier)
                .set(const {})
          : _refresh,
      actionLabel: _filters.isNotEmpty
          ? l10n.libraryRemoveFilters
          : l10n.refresh,
    );
  }

  /// Whether songs can be picked: on the user's own library.
  bool _picks(BuildContext context) =>
      _category == LibrarySortCategory.songs &&
      readHostLibrary(context, ref) == null;

  Widget _loading(bool grid) => switch (_category) {
    LibrarySortCategory.genres => const PageSliver(
      child: GenreTiles(genres: null),
    ),
    LibrarySortCategory.songs => const SliverToBoxAdapter(
      child: LoadingSegments(),
    ),
    _ => SliverEntities.loading(
      grid: grid,
      circle: _category == LibrarySortCategory.artists,
    ),
  };

  Widget _items(List<MediaEntity> items, bool grid, List<LetterRun>? letters) {
    void built(int i) => _pager.prefetchNear(i, items.length);
    return switch (_category) {
      LibrarySortCategory.songs => _songRows(items, letters),
      LibrarySortCategory.genres => SliverGenreTiles(
        genres: items,
        onBuilt: built,
      ),
      LibrarySortCategory.playlists => SliverEntities(
        items: items,
        grid: grid,
        onBuilt: built,
        onRenamePlaylist: (p) => RenamePlaylistDialog.show(context, ref, p),
        onFavoriteChanged: (updated, _) =>
            ref.read(libraryScreenCacheProvider).updateEntity(updated),
        onPlaylistDeleted: _playlistDeleted,
      ),
      _ => SliverEntities(
        items: items,
        grid: grid,
        onBuilt: built,
        // As it was saved, whatever the server is up to.
        onOpen: _filters.contains(LibraryFilter.downloaded)
            ? (e) => openPage(
                context,
                DownloadedAlbumPage(albumId: e.id),
                from: coverOf(context, e),
              )
            : null,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    listenLibraryRefresh(
      ref,
      _category,
      (change) => change == ListChange.contents ? _refresh() : _readAnother(),
    );
    ref.listen(libraryFiltersProvider(_category), (_, _) => _readAnother());
    ref.listen(libraryMutationSignalProvider, (_, _) => _playlistMade());
    ref.listen(collectionRevisionProvider, (_, _) {
      if (ref.read(collectingProvider)) _refresh();
    });
    // The list itself is read again as the library in use changes.
    ref.listen(collectingProvider, (_, _) => _turning = true);
    final service = ref.watch(musicServiceProvider);
    final filters = ref.watch(libraryFiltersProvider(_category));
    final filterable = _category.filtersFor(service);
    final total = ref.watch(libraryCountProvider(_category)).value;
    final grid = ref.watch(
      librarySortControllerProvider(
        _category,
      ).select((s) => s.viewMode == LibraryViewMode.grid),
    );
    ref.listen(
      librarySortControllerProvider(_category).select((s) => s.viewMode),
      (_, mode) => _morph.currentState?.take(
        toGrid: mode == LibraryViewMode.grid,
        ids: [for (final e in _pager.raw.value.items) e.id],
      ),
    );
    // By name and whole: the only list whose letters are known. Only on a
    // phone: with a pointer the scroll bar is there.
    final sort = ref.watch(librarySortControllerProvider(_category));
    final byLetter =
        _category == LibrarySortCategory.songs &&
        !context.isWide &&
        filters.isEmpty &&
        sort.fieldFor(_category, service.capabilities) == SortField.name;
    final known = byLetter && (total ?? 0) >= LetterScroll.least
        ? ref.watch(songLettersProvider)
        : null;
    // A room host's: nothing to pour whole into the room, and no list of
    // the user's own behind it.
    final host = watchHostLibrary(context, ref) != null;
    // Every playlist, or every genre, is not something anyone plays.
    final plays =
        !host &&
        _category != LibrarySortCategory.playlists &&
        _category != LibrarySortCategory.genres;
    final creates =
        _category == LibrarySortCategory.playlists &&
        !host &&
        service.capabilities.playlistEdit;

    return ValueListenableBuilder<isp.PagingState<int, MediaEntity>>(
      valueListenable: _pager.raw,
      builder: (context, state, _) {
        final items = _overlaid(
          state.items,
          filters.contains(LibraryFilter.favorites),
        );
        _shown = items;
        // The library's count while nothing narrows it; filtered, the
        // list's, once it is all here.
        final count = filters.isEmpty
            ? total
            : state.error == null && (_turning || !state.hasFetched)
            ? _counted
            : _pager.isLastPage
            ? items.length
            : null;
        _counted = count;
        // Nothing to play, to order or to count: only what narrows the list
        // stays, once the reading is over.
        final nothing =
            items.isEmpty && (state.hasFetched || state.error != null);
        final letters = known == null || known.isLoading
            ? null
            : _letters(
                items,
                known.value,
                total: total,
                all: _pager.isLastPage,
                descending: sort.sortOrder.value,
              );
        final paged = SliverPaged(
          key: ObjectKey(service),
          state: state,
          items: items,
          loading: _loading(grid),
          empty: _empty(l10n, creates: creates),
          onRetry: _refresh,
          builder: (context) => _items(items, grid, letters),
        );
        PageScroll page(Widget list) => PageScroll(
          onRefresh: _refresh,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            ListControls(
              key: _head,
              onPlay: plays && !nothing
                  ? () => unawaited(_play(items, shuffle: false))
                  : null,
              onShuffle: plays && !nothing
                  ? () => unawaited(_play(items, shuffle: true))
                  : null,
              enabled: items.isNotEmpty,
              starting: _starting == null
                  ? null
                  : _startingShuffle
                  ? LibraryStart.shuffle
                  : LibraryStart.play,
              count: count == null || count == 0 || nothing
                  ? null
                  : _countLabel(l10n, count),
              figure: count == null ? null : _figure(l10n, count),
              sort: _category == LibrarySortCategory.genres || nothing
                  ? null
                  : _category,
              // At the end of the sections' line.
              sortAbove: true,
              filters: [
                if (!nothing || filters.isNotEmpty)
                  for (final f in filterable)
                    LibraryFilterChip(category: _category, filter: f),
              ],
              onCreate: creates && !nothing ? _newPlaylist : null,
            ),
            list,
            // The favourites are always there: none of the user's own.
            if (_category == LibrarySortCategory.playlists &&
                filters.isEmpty &&
                items.isNotEmpty &&
                state.hasFetched &&
                state.error == null &&
                state.items.isEmpty)
              SliverPageMessage(child: _empty(l10n, creates: creates)),
          ],
        );
        // Songs are always rows: nothing to turn into.
        if (_category == LibrarySortCategory.songs) {
          return LetterScroll(
            letters: letters,
            list: _songs,
            onGo: _jump,
            child: page(paged),
          );
        }
        return CoverMorph(
          key: _morph,
          builder: (_, fade, list) => page(
            SliverFadeTransition(key: list, opacity: fade, sliver: paged),
          ),
        );
      },
    );
  }
}
