import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart'
    as isp;
import 'package:material_ui/material_ui.dart';

/// Wraps [isp.PagingController] boilerplate: [_isLastPage] tracking,
/// initial-fetch scheduling, and a [refreshAndWait] utility.
///
/// **A fetch that a [refresh] overtook writes nothing.** The paging controller
/// drops its page, but this wrapper has side effects of its own: a page of the
/// *old* sort or filter, landing after the list was reset, would set
/// [isLastPage] and be handed to [onItemsUpdated], which would store it in the
/// screen cache under the key of the *new* list. So each fetch carries the
/// generation it started in; one from an older generation is ignored, and the
/// cache key is the one read when the fetch started ([cacheKey]).
///
/// **And its requests are cancelled.** Each generation's fetches run in a
/// [RequestScope] that [refresh] and [dispose] cancel, so a page of a sort
/// the user already left — or of a page they closed — stops downloading
/// (Plex's per-artist and per-playlist enrichments are up to 50 requests a
/// page). The cancelled fetch's error is dropped like its page: no error
/// state, nothing reported.
///
/// Instantiate inside [State.initState]; call [dispose] from [State.dispose].
class PagedDataController<T> {
  final int pageSize;
  bool _isLastPage = false;
  late final isp.PagingController<int, T> raw;
  final void Function(List<T> items)? _onItemsUpdated;

  /// Bumped by [refresh] and [dispose]; a fetch from an older one is stale.
  int _generation = 0;

  /// The requests of the current generation; cancelled with it.
  RequestScope _scope = RequestScope();

  /// Starts a new generation: the old one's fetches write nothing, and
  /// their requests are cancelled.
  void _nextGeneration() {
    _generation++;
    _scope.cancel();
    _scope = RequestScope();
  }

  /// [cachedItems]: if non-empty, pre-populates the list immediately without
  /// hitting the server. The next page will only be fetched when the user
  /// scrolls near the end, or on explicit [refresh].
  ///
  /// [onItemsUpdated]: called after every successful page fetch with the full
  /// accumulated list so far. Use this to persist data into a keepAlive
  /// provider and restore it the next time the widget is created.
  PagedDataController({
    required Future<List<T>> Function(int startIndex) fetchPage,
    this.pageSize = 50,
    List<T>? cachedItems,
    void Function(List<T> items)? onItemsUpdated,

    /// The cache entry the list is kept under, read when a fetch starts
    /// and handed with the accumulated list to [onCacheUpdate]. A key read
    /// when the page lands names whatever list is on screen by then.
    String Function()? cacheKey,
    void Function(String key, List<T> items)? onCacheUpdate,

    /// Optional override for last-page detection. Useful when [fetchPage]
    /// filters items after fetching, making [items.length < pageSize] unreliable.
    bool Function(List<T> items)? isLastPageCheck,

    /// Holds the *first* page, once fetched, until this completes — pass
    /// `() => routeSettled(context)` so data never lands in the middle of
    /// the page's opening transition. The fetch starts at once regardless.
    Future<void> Function()? holdFirstPageUntil,
  }) : _onItemsUpdated = onItemsUpdated {
    final hasCached = cachedItems != null && cachedItems.isNotEmpty;
    raw = isp.PagingController<int, T>(
      value: hasCached
          ? isp.PagingState<int, T>(
              // Treat the entire cached list as a single "page 0" so that
              // getNextPageKey returns cachedItems.length as the next offset.
              keys: const [0],
              pages: [cachedItems],
            )
          : isp.PagingState<int, T>(),
      getNextPageKey: (state) => _isLastPage ? null : state.items.length,
      fetchPage: (key) async {
        final generation = _generation;
        final scope = _scope;
        final entry = cacheKey?.call();
        final List<T> items;
        try {
          items = await scope.run(() => fetchPage(key));
        } catch (_) {
          // Cancelled (or failed) after the list moved on: nobody is
          // waiting for this page, and the controller drops it anyway.
          if (generation != _generation) return <T>[];
          rethrow;
        }
        if (key == 0 && holdFirstPageUntil != null) {
          await holdFirstPageUntil();
        }
        // Overtaken by a refresh (or disposed): the controller drops the
        // page, and nothing of it may land here either.
        if (generation != _generation) return items;
        _isLastPage = isLastPageCheck != null
            ? isLastPageCheck(items)
            : items.length < pageSize;
        if (onItemsUpdated != null || onCacheUpdate != null) {
          final all = [...raw.value.items, ...items];
          onItemsUpdated?.call(all);
          if (entry != null) onCacheUpdate?.call(entry, all);
        }
        return items;
      },
    );
    // Only schedule initial fetch when there is no cached data to show.
    if (!hasCached) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!raw.value.hasFetched && raw.value.error == null) {
          raw.fetchNextPage();
        }
      });
    }
  }

  /// Whether the last page has arrived. Set before the page reaches
  /// [raw]'s listeners, so a builder rebuilt by that page reads it right.
  bool get isLastPage => _isLastPage;

  /// The most [everyItem] gathers, and how many it asks for at a time.
  static const int everyItemMost = 5000;
  static const int _everyItemPage = 500;

  /// The whole list, or its first [everyItemMost]: what was read so far and
  /// then what [read] brings, without putting it on screen. [shown] is the part
  /// that was read, where it is drawn otherwise than it came.
  Future<List<T>> everyItem(
    Future<List<T>> Function(int startIndex, int limit) read, {
    List<T>? shown,
  }) async {
    final generation = _generation;
    final scope = _scope;
    var start = raw.value.items.length;
    final items = [...shown ?? raw.value.items];
    var last = _isLastPage;
    while (!last && items.length < everyItemMost) {
      final page = await scope.run(() => read(start, _everyItemPage));
      // It is another list by now.
      if (generation != _generation) return const [];
      items.addAll(page);
      start += page.length;
      last = page.length < _everyItemPage;
    }
    return items;
  }

  /// Resets to page 0 and fires the first fetch. Fire-and-forget.
  void refresh() {
    _nextGeneration();
    _isLastPage = false;
    raw.refresh();
    raw.fetchNextPage();
  }

  /// Like [refresh] but waits until the first page has loaded or errored.
  Future<void> refreshAndWait() async {
    _nextGeneration();
    _isLastPage = false;
    raw.refresh();
    raw.fetchNextPage();
    while (!raw.value.hasFetched && raw.value.error == null) {
      await Future.delayed(const Duration(milliseconds: 10));
    }
  }

  /// Puts [items] on screen in place of the whole list, as one page —
  /// without going through the loading state: the rows on screen are
  /// swapped for the new ones in one frame, no skeleton, no scroll jump.
  /// A fetch in flight is overtaken (its page writes nothing, its requests
  /// are cancelled), and [onItemsUpdated] hears of the new list.
  ///
  /// For a page that holds its whole list and learns it changed — an open
  /// album or playlist hearing of a live library change (`LiveTrackList`).
  void replaceItems(List<T> items) {
    _nextGeneration();
    _isLastPage = true;
    raw.cancel();
    raw.value = isp.PagingState<int, T>(
      keys: const [0],
      pages: [items],
      hasNextPage: false,
    );
    _onItemsUpdated?.call(items);
  }

  /// For a lazy list's item builder: asks for the next page once an item
  /// near the end of the [length] on screen is built.
  void prefetchNear(int index, int length) {
    final state = raw.value;
    if (index >= length - 10 &&
        state.hasNextPage &&
        !state.isLoading &&
        state.error == null) {
      Future.microtask(raw.fetchNextPage);
    }
  }

  void dispose() {
    _nextGeneration();
    raw.dispose();
  }
}
