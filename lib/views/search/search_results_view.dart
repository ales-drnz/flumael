import 'dart:async';

import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_handler.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/detail/detail_page.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/flumael/shelf.dart';
import 'package:flumael/shared/widgets/flumael/touch_room.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/shared/widgets/library/genre_tiles.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/library/section_frame.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/shared/widgets/rows/list_segments.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/library/utils/picks_tracks.dart';
import 'package:flumael/views/search/found_song.dart';
import 'package:flumael/views/search/recent_found.dart';
import 'package:flumael/views/search/recent_searches.dart';
import 'package:flumael/views/search/search_category_page.dart';
import 'package:flumael/views/search/search_suggestions.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A kind that came back with at least this many results was probably cut
/// short by the search; only then is "Show more" offered.
const _pageHint = 8;

/// How many genres a search asks for. Genres are matched by name, on the
/// server's genre list (`getGenres(searchTerm:)`): `search()` returns none.
const _genreLimit = 12;

/// What stands where the results go.
enum _Stage { nothing, shapes, results, message }

/// What is shown of the results.
enum _Filter { all, artists, albums, songs, playlists, genres }

/// What the search field asks of the results: Enter opens (or plays) the
/// best match, ↓ moves the keyboard into them. The field and the results
/// are far apart in the tree; this is the wire.
class SearchResultsActions {
  Future<void> Function()? _openBest;
  bool Function()? _focusResults;

  /// Opens the best match's page, or plays it when it is a song. Waits for
  /// the results of the current query first if they are still on their
  /// way.
  Future<void> openBest() => _openBest?.call() ?? Future<void>.value();

  /// Moves focus to the first result. False when there is none to take it.
  bool focusResults() => _focusResults?.call() ?? false;
}

final searchResultsActionsProvider = Provider((_) => SearchResultsActions());

/// The results of a global search (see `global_search.dart`) for [query]:
/// everything at once, or one kind of it, chosen in place.
///
/// It searches as the query changes, debounced, and again when the library
/// being browsed does; a response that arrives after either moved on is
/// ignored. While a newer search runs the previous
/// results stay, dimmed. A search that fails says so in place.
class SearchResultsView extends ConsumerStatefulWidget {
  final String query;

  /// The room above them, which scrolls with them.
  final double top;

  /// Told when there is something to show in the place of what was there
  /// before: until then nothing is drawn.
  final ValueNotifier<bool>? ready;

  const SearchResultsView({
    super.key,
    required this.query,
    this.top = 0,
    this.ready,
  });

  @override
  ConsumerState<SearchResultsView> createState() => _SearchResultsViewState();
}

class _SearchResultsViewState extends ConsumerState<SearchResultsView>
    with SingleTickerProviderStateMixin, PicksTracks {
  Map<String, List<MediaEntity>> _results = {};

  bool _busy = false;
  String _shown = '';
  String _pending = '';
  Future<void>? _inflight;

  /// The running search's requests. A newer query, an emptied field or closing
  /// the search cancels them: Jellyfin sends four searches and a genre list per
  /// typing pause.
  RequestScope? _requests;
  Timer? _debounce;
  _Filter _filter = _Filter.all;

  /// The failure of the latest search, and the query it was for.
  Object? _error;
  String? _failedQuery;

  /// The first answer is slow: its shapes are shown in the meantime.
  bool _late = false;
  bool _waiting = false;
  Timer? _patience;
  static const Duration _patient = Duration(milliseconds: 400);

  /// What a chip brought fades in under the chips.
  late final AnimationController _arrived = AnimationController(
    vsync: this,
    duration: FlumaelMotion.state,
    value: 1,
  );
  final ScrollController _scroll = ScrollController();

  void _show(_Filter filter) {
    if (filter == _filter) return;
    setState(() => _filter = filter);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _arrived
      ..duration = FlumaelMotion.swap(context, FlumaelMotion.state)
      ..forward(from: 0);
  }

  /// The first answer is waited for, and how long.
  void _wait() {
    // Typed on: still the same wait, and shapes that are there stay.
    if (_waiting) return;
    _late = false;
    if (_results.values.any((l) => l.isNotEmpty)) return;
    _waiting = true;
    _patience = Timer(_patient, () {
      setState(() => _late = true);
      widget.ready?.value = true;
    });
  }

  void _answered() {
    _waiting = false;
    _patience?.cancel();
    widget.ready?.value = true;
  }

  /// Holds the results' focus nodes, so ↓ in the field can find the first.
  /// Never focused itself.
  final _resultsFocus = FocusNode(
    debugLabel: 'search results',
    skipTraversal: true,
    canRequestFocus: false,
  );

  late final _actions = ref.read(searchResultsActionsProvider);

  @override
  void initState() {
    super.initState();
    _actions
      .._openBest = _openBest
      .._focusResults = _focusFirst;
    if (widget.query.isNotEmpty) _search(widget.query);
  }

  @override
  void didUpdateWidget(SearchResultsView old) {
    super.didUpdateWidget(old);
    if (widget.query == old.query) return;
    _debounce?.cancel();
    if (widget.query.isEmpty) {
      _requests?.cancel();
      _pending = '';
      setState(() {
        _results = {};
        _shown = '';
        _busy = false;
        _error = null;
      });
      return;
    }
    _debounce = Timer(
      const Duration(milliseconds: 300),
      () => _search(widget.query),
    );
  }

  @override
  void dispose() {
    // The next search's results may already have taken their place.
    if (_actions._openBest == _openBest) {
      _actions
        .._openBest = null
        .._focusResults = null;
    }
    _debounce?.cancel();
    _requests?.cancel();
    _patience?.cancel();
    _arrived.dispose();
    _scroll.dispose();
    _resultsFocus.dispose();
    super.dispose();
  }

  /// What was found belongs to a library no longer browsed: its ids name
  /// nothing here, so nothing of it stays while the new one is asked.
  void _onLibrary() {
    _debounce?.cancel();
    setState(() {
      _results = {};
      _shown = '';
      _error = null;
      // Nothing is left to stay dimmed: its shapes at once.
      _late = _waiting = true;
    });
    if (widget.query.isNotEmpty) unawaited(_search(widget.query));
  }

  Future<void> _search(String query) {
    _pending = query;
    _requests?.cancel();
    final scope = _requests = RequestScope();
    return _inflight = _run(query, scope);
  }

  Future<void> _run(String query, RequestScope scope) async {
    setState(() => _busy = true);
    _wait();
    final service = ref.read(catalogueServiceProvider);
    // Best effort: a genre list that cannot be read must not fail the
    // search it rides along with.
    final genresFuture = scope
        .run(
          () => service.getGenres(
            searchTerm: query,
            limit: _genreLimit,
            enrich: false,
          ),
        )
        .catchError((Object _) => const <MediaEntity>[]);
    try {
      // One's own come first, and are asked for by themselves: among a great
      // many the server's own few might leave them out.
      final own = ref.read(collectingProvider)
          ? await scope.run(() => ref.read(musicServiceProvider).search(query))
          : null;
      final all = (await scope.run(() => service.search(query))).toMap();
      final mine = own?.toMap() ?? const <String, List<MediaEntity>>{};
      final results = {
        for (final MapEntry(key: kind, value: items) in all.entries)
          kind: {
            for (final e in [...?mine[kind], ...items]) e.id: e,
          }.values.toList(),
      };
      final genres = await genresFuture;
      if (!mounted || scope.isCancelled) return;
      setState(() {
        _results = {...results, 'genres': genres};
        _shown = query;
        _busy = false;
        _error = null;
      });
      followPicks(_of('songs'));
      _answered();
      _announceCount();
    } catch (e, s) {
      // Overtaken by a newer query (or the search closed): not a failure.
      if (isRequestCancelled(e) || scope.isCancelled) return;
      ErrorReporter.report(e, s, source: 'search', context: 'search');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e;
        _failedQuery = query;
      });
      _answered();
    }
  }

  List<MediaEntity> _of(String key) => _results[key] ?? const [];

  /// How many songs are shown among all the results.
  static const int _firstSongs = 4;

  /// The first songs that are not the [best] match, which is above them, each
  /// with its place among all that were found.
  List<(int, MediaEntity)> _besideMatch(MediaEntity? best) => [
    for (final (i, s) in _of('songs').indexed)
      if (!identical(s, best)) (i, s),
  ].take(_firstSongs).toList();

  /// Those in sight as a list: the first few among all the results.
  @override
  Future<Iterable<(int, MediaEntity)>> everySong() async =>
      switch (_shownKind) {
        _Filter.songs => _of('songs').indexed,
        _Filter.all => _besideMatch(_bestMatch()),
        _ => const [],
      };

  /// A kind that vanished with the new query falls back to all of them.
  _Filter get _shownKind => _of(_filter.name).isEmpty ? _Filter.all : _filter;

  /// Tells a screen reader how many results arrived: the focus stays in the
  /// field while the user types, so results rising below it say nothing by
  /// themselves. "No results" and a failure announce themselves (a live region,
  /// see [build]).
  void _announceCount() {
    final total = _results.values.fold<int>(0, (n, l) => n + l.length);
    if (total == 0) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      AppLocalizations.of(context).searchResultsCount(total),
      Directionality.of(context),
    );
  }

  /// Opens [e]'s page in the section the user is in; a song plays, with
  /// the found songs as the queue from that song on — like a row of the
  /// songs list, not a queue of one.
  void _open(MediaEntity e) {
    if (e.type != MediaItemType.song) {
      rememberFound(ref, e, widget.query);
      openEntity(context, e);
      return;
    }
    rememberFound(ref, e, widget.query);
    final songs = _of('songs');
    final at = songs.indexWhere((s) => s.id == e.id);
    final player = ref.read(playerControllerProvider.notifier);
    if (at < 0) {
      player.playTrack(e);
    } else {
      player.playAlbum(songs, initialIndex: at);
    }
  }

  Future<void> _openBest() async {
    final query = widget.query;
    if (query.isEmpty) return;
    if (_shown != query) {
      _debounce?.cancel();
      final inflight = _inflight;
      await (_pending == query && inflight != null ? inflight : _search(query));
    }
    if (!mounted || _shown != query) return;
    final best = _bestMatch();
    if (best != null) _open(best);
  }

  /// Focuses the first result in reading order: the best match under
  /// "All", else the first item of the chosen kind.
  bool _focusFirst() {
    final nodes = _resultsFocus.traversalDescendants
        .where((n) => n.canRequestFocus && n.context != null)
        .toList();
    if (nodes.isEmpty) return false;
    nodes.sort((a, b) {
      final ra = a.rect;
      final rb = b.rect;
      final dy = ra.top.compareTo(rb.top);
      return dy != 0 ? dy : ra.left.compareTo(rb.left);
    });
    nodes.first.requestFocus();
    return true;
  }

  void _more(String type) =>
      openPage(context, SearchCategoryPage(query: _shown, type: type));

  @override
  Widget build(BuildContext context) {
    ref.listen(currentServerIdProvider, (_, _) => _onLibrary());
    final found = _results.values.any((l) => l.isNotEmpty);
    // Asked again after nothing was found, or a failure: that stays until
    // there is an answer, as the results of the query before do.
    final stage = found
        ? _Stage.results
        : _busy && _late
        ? _Stage.shapes
        : _shown.isEmpty && _error == null
        ? _Stage.nothing
        : _Stage.message;
    return OpenedScope(
      onOpen: (item) => rememberFound(ref, item, widget.query),
      child: AnimatedSwitcher(
        // Another library's results go at once.
        key: ValueKey(ref.watch(currentServerIdProvider)),
        duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
        reverseDuration: FlumaelMotion.swap(context, FlumaelMotion.state),
        switchInCurve: FlumaelMotion.fadeCurve,
        layoutBuilder: (child, old) =>
            Stack(fit: StackFit.expand, children: [...old, ?child]),
        child: KeyedSubtree(
          key: ValueKey(stage),
          child: switch (stage) {
            _Stage.nothing => const SizedBox.shrink(),
            _Stage.shapes => _ResultShapes(top: widget.top),
            // In the place of their shapes they do not move.
            _Stage.results => _Rise(
              from: _late ? 0 : 8,
              child: _content(context),
            ),
            _Stage.message => _content(context),
          },
        ),
      ),
    );
  }

  /// What is said in the place of the results, in the middle of what a
  /// phone's dock and its keyboard leave.
  Widget _middle(BuildContext context, Widget child) => Padding(
    padding: EdgeInsets.only(
      bottom:
          MediaQuery.paddingOf(context).bottom +
          MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Center(
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.only(top: widget.top),
        child: child,
      ),
    ),
  );

  Widget _content(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The latest search for what is typed failed and nothing newer is on
    // its way. A live region: the focus is in the field, and a screen
    // reader would not otherwise hear it.
    final error = _error;
    if (error != null && _failedQuery == widget.query) {
      return _middle(
        context,
        Semantics(
          liveRegion: true,
          child: PageMessage(
            icon: AppIcons.error,
            title: l10n.searchFailedTitle,
            message: l10n.searchFailedMessage,
            // A connection failure gets the "no connection" wording; anything
            // else keeps ours rather than a raw exception.
            error: isNetworkFailure(error) ? error : null,
            onAction: () => _search(widget.query),
          ),
        ),
      );
    }
    if (_results.values.every((l) => l.isEmpty)) {
      final before = [
        for (final q in ref.watch(recentSearchesProvider))
          if (q.toLowerCase() != _shown.toLowerCase()) q,
      ];
      return _middle(
        context,
        Column(
          children: [
            Semantics(
              liveRegion: true,
              child: PageMessage(
                icon: AppIcons.search_off,
                title: l10n.searchNoResultsMessage(_shown),
                message: l10n.searchNoResultsHint,
              ),
            ),
            if (before.isNotEmpty) RecentLine(before),
          ],
        ),
      );
    }

    final kinds = [
      (_Filter.artists, l10n.commonArtists, _of('artists')),
      (_Filter.albums, l10n.commonAlbums, _of('albums')),
      (_Filter.songs, l10n.commonSongs, _of('songs')),
      (_Filter.playlists, l10n.commonPlaylists, _of('playlists')),
      (_Filter.genres, l10n.commonGenres, _of('genres')),
    ].where((k) => k.$3.isNotEmpty).toList();
    final filter = _shownKind;

    return AnimatedOpacity(
      // A newer search is running: keep these, a little dimmed.
      opacity: _busy ? 0.55 : 1,
      duration: FlumaelMotion.state,
      child: CustomScrollView(
        controller: _scroll,
        // Scrolling the results puts the keyboard away.
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(child: SizedBox(height: widget.top)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(
                bottom: FlumaelTokens.sectionGapDense,
              ),
              child: TouchRoom(
                above: 0,
                under: 8,
                // On the page's line, where their shapes were.
                child: ChipLine(
                  children: [
                    for (final (f, label) in [
                      (_Filter.all, l10n.commonAll),
                      for (final (f, label, _) in kinds) (f, label),
                    ])
                      FlumaelChip(
                        label: label,
                        selected: f == filter,
                        onTap: () => _show(f),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // Not a box: an inherited scope holding the results' focus nodes
          // (see [_focusFirst]).
          Focus(
            focusNode: _resultsFocus,
            includeSemantics: false,
            child: SliverFadeTransition(
              opacity: _arrived,
              sliver: SliverMainAxisGroup(
                slivers: filter == _Filter.all
                    ? _all(l10n)
                    : _only(l10n, filter),
              ),
            ),
          ),
          const PageEnd(),
        ],
      ),
    );
  }

  Widget _songs(List<(int, MediaEntity)> shown) => PageInset(
    inset: 0,
    child: Column(
      children: [
        for (final (at, (i, s)) in shown.indexed)
          FoundSong(
            key: ValueKey(s.id),
            songs: _of('songs'),
            index: i,
            place: RowPlace.of(at, shown.length),
            onPlay: () => _open(s),
          ),
      ],
    ),
  );

  /// One kind, all that was found of it.
  List<Widget> _only(AppLocalizations l10n, _Filter filter) {
    final type = filter.name;
    final items = _of(type);
    return [
      switch (filter) {
        _Filter.songs => PageSliver(child: _songs(items.indexed.toList())),
        _Filter.genres => SliverGenreTiles(genres: items),
        _ => SliverEntities(
          items: items,
          grid: true,
          sign: (_) => SignShow.adding,
        ),
      },
      if (filter != _Filter.genres && items.length >= _pageHint)
        PageSliver(
          child: Padding(
            padding: const EdgeInsets.only(top: FlumaelTokens.itemGap),
            child: Center(
              child: FlumaelButton(
                label: l10n.searchShowMore,
                style: FlumaelButtonStyle.soft,
                onTap: () => _more(type),
              ),
            ),
          ),
        ),
    ];
  }

  /// The best match and the first songs, then a row of each other kind: what is
  /// the best match is not said again.
  List<Widget> _all(AppLocalizations l10n) {
    final genres = _of('genres');
    final best = _bestMatch();
    final songs = _besideMatch(best);
    final moreSongs =
        _of('songs').length >
        songs.length + (_of('songs').contains(best) ? 1 : 0);

    // [tall], beside the songs, it is as tall as they are.
    Widget? match({bool tall = false}) {
      if (best == null) return null;
      final card = _BestMatch(
        entity: best,
        tall: tall,
        onOpen: () => _open(best),
        onPlay: () => rememberFound(ref, best, widget.query),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(l10n.searchBestMatch),
          const SizedBox(height: FlumaelTokens.titleGap),
          if (tall) Expanded(child: card) else card,
        ],
      );
    }

    // The first few, but a tap plays every song found from there.
    final Widget? found = songs.isEmpty
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                l10n.commonSongs,
                action: moreSongs ? l10n.commonAll : null,
                onAction: moreSongs ? () => _show(_Filter.songs) : null,
              ),
              const SizedBox(height: FlumaelTokens.titleGap),
              _songs(songs),
            ],
          );

    return [
      if (best != null || found != null)
        PageSliver(
          child: LayoutBuilder(
            builder: (context, c) =>
                c.maxWidth >= kWideBreakpoint && best != null && found != null
                ? _Beside(match: match(tall: true)!, songs: found)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: FlumaelTokens.sectionGap,
                    children: [?match(), ?found],
                  ),
          ),
        ),
      for (final (f, label) in [
        (_Filter.artists, l10n.commonArtists),
        (_Filter.albums, l10n.commonAlbums),
        (_Filter.playlists, l10n.commonPlaylists),
      ])
        if (_of(f.name) case final all)
          if ([
                for (final e in all)
                  if (!identical(e, best)) e,
              ]
              case final items when items.isNotEmpty)
            // A full answer may have been cut short.
            _shelf(
              label,
              items,
              action: all.length >= _pageHint ? l10n.commonAll : null,
              onAction: all.length >= _pageHint ? () => _show(f) : null,
            ),
      if (genres.isNotEmpty)
        SliverLayoutBuilder(
          builder: (context, c) {
            final shown = GenreTiles.fitting(
              c.crossAxisExtent - 2 * PageInset.of(context),
              genres.length,
              most: 6,
            );
            return SliverMainAxisGroup(
              slivers: [
                _header(
                  l10n,
                  l10n.commonGenres,
                  genres.length > shown ? () => _show(_Filter.genres) : null,
                ),
                SliverGenreTiles(genres: genres.take(shown).toList()),
              ],
            );
          },
        ),
    ];
  }

  Widget _shelf(
    String title,
    List<MediaEntity> items, {
    String? action,
    VoidCallback? onAction,
  }) => SliverToBoxAdapter(
    child: ShelfScope(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              PageInset.of(context),
              FlumaelTokens.sectionGap,
              PageInset.of(context),
              FlumaelTokens.titleGap,
            ),
            child: ShelfHeader(title, action: action, onAction: onAction),
          ),
          CoverRail(
            itemCount: items.length.clamp(0, 10),
            itemBuilder: (context, i) => CoverCard(
              key: ValueKey(items[i].id),
              entity: items[i],
              sign: SignShow.adding,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _header(AppLocalizations l10n, String title, VoidCallback? onAll) =>
      PageSliver(
        child: Padding(
          padding: const EdgeInsets.only(
            top: FlumaelTokens.sectionGap,
            bottom: FlumaelTokens.titleGap,
          ),
          child: SectionHeader(
            title,
            action: onAll == null ? null : l10n.commonAll,
            onAction: onAll,
          ),
        ),
      );

  /// The first result of each kind, the closest to the query winning
  /// (exact > starts with > contains). Results arrive sorted by relevance.
  MediaEntity? _bestMatch() {
    final candidates = [
      for (final kind in const ['artists', 'albums', 'songs', 'playlists'])
        ?_of(kind).firstOrNull,
    ];
    if (candidates.isEmpty) return null;
    final q = _shown.toLowerCase();
    int rank(MediaEntity e) {
      final n = e.name.toLowerCase();
      if (n == q) return 0;
      if (n.startsWith(q)) return 1;
      return 2;
    }

    candidates.sort((a, b) => rank(a).compareTo(rank(b)));
    return candidates.first;
  }
}

/// Its child comes up from [from] points under its place, once.
class _Rise extends StatelessWidget {
  final double from;
  final Widget child;

  const _Rise({required this.from, required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: from, end: 0),
    duration: FlumaelMotion.move(context, FlumaelMotion.swapIn),
    curve: FlumaelMotion.curve,
    builder: (context, y, child) =>
        Transform.translate(offset: Offset(0, y), child: child),
    child: child,
  );
}

/// The results on their way: the chips, the best match with the songs beside
/// or under it, and a row of covers, where they will be.
class _ResultShapes extends StatelessWidget {
  final double top;

  const _ResultShapes({required this.top});

  /// The best match's height.
  static double _best(bool beside) => beside ? 246 : 120;

  @override
  Widget build(BuildContext context) {
    final inset = PageInset.of(context);
    Widget title(double width) => SizedBox(
      height: FlumaelTokens.controlS,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: LoadingBlock(width: width, height: 20),
      ),
    );
    final songs = PageInset(
      inset: 0,
      child: Column(
        children: [
          for (var i = 0; i < 4; i++)
            RowFrame(
              place: RowPlace.of(i, 4),
              child: Segment(
                place: RowPlace.of(i, 4),
                child: const LoadingRows(count: 1),
              ),
            ),
        ],
      ),
    );
    Widget part(double heading, Widget child) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: FlumaelTokens.titleGap,
      children: [title(heading), child],
    );
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(inset, top + 4, inset, 4),
            child: Wrap(
              spacing: FlumaelTokens.inlineGap,
              clipBehavior: Clip.hardEdge,
              children: [
                for (final width in const [62.0, 73.0, 75.0, 67.0])
                  LoadingBlock(
                    width: width,
                    height: FlumaelTokens.controlS,
                    radius: FlumaelShape.m,
                  ),
              ],
            ),
          ),
          const SizedBox(height: FlumaelTokens.sectionGapDense),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: inset),
            child: LayoutBuilder(
              builder: (context, c) => c.maxWidth >= kWideBreakpoint
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: FlumaelTokens.sectionGap,
                      children: [
                        Expanded(
                          flex: 5,
                          child: part(
                            160,
                            LoadingBlock(
                              height: _best(true),
                              radius: _BestMatch._corner(true),
                            ),
                          ),
                        ),
                        Expanded(flex: 7, child: part(56, songs)),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: FlumaelTokens.sectionGap,
                      children: [
                        part(
                          160,
                          LoadingBlock(
                            height: _best(false),
                            radius: _BestMatch._corner(false),
                          ),
                        ),
                        part(56, songs),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: FlumaelTokens.sectionGap),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: inset),
            child: title(64),
          ),
          const SizedBox(height: FlumaelTokens.titleGap),
          CoverRail(itemCount: 8, itemBuilder: (_, _) => const LoadingCover()),
        ],
      ),
    );
  }
}

/// The best match at the left of the songs and as tall as they are, or as a
/// card can be where there are few.
class _Beside extends StatelessWidget {
  final Widget match;
  final Widget songs;

  const _Beside({required this.match, required this.songs});

  static const double _least = 276;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final side = (c.maxWidth - FlumaelTokens.sectionGap) * 5 / 12;
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _least),
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: side + FlumaelTokens.sectionGap,
              ),
              child: songs,
            ),
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: side,
              child: match,
            ),
          ],
        ),
      );
    },
  );
}

/// What was most likely searched for, on its cover's own surface: its cover,
/// its name, what it is, and Play. [tall], the words are under the cover, all
/// in the middle; else beside it.
class _BestMatch extends ConsumerWidget {
  final MediaEntity entity;
  final bool tall;
  final VoidCallback onOpen;

  /// It is played, without its page.
  final VoidCallback onPlay;

  const _BestMatch({
    required this.entity,
    required this.tall,
    required this.onOpen,
    required this.onPlay,
  });

  static const double _cover = 96;

  static double _pad(bool tall) =>
      tall ? FlumaelTokens.itemGap : FlumaelTokens.controlGap;

  /// Concentric with its cover's.
  static double _corner(bool tall) => FlumaelShape.cover + _pad(tall);

  Widget _sign(ControlStates states) => CollectionSign.place(
    circle: entity.type == MediaItemType.artist,
    child: CollectionSign(
      entity: entity,
      show: SignShow.adding,
      active: states.hovered || states.focused,
      circle: entity.type == MediaItemType.artist,
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final circle = entity.type == MediaItemType.artist;
    void play() {
      if (entity.type == MediaItemType.song) return onOpen();
      onPlay();
      unawaited(
        EntityMenuHandler.handleAction(
          context: context,
          ref: ref,
          entity: entity,
          action: 'play',
          isFavorite: entity.isFavorite ?? false,
        ),
      );
    }

    return AppMenuRegion(
      contextMenuBuilder: (context) =>
          EntityMenu.buildItems(context: context, ref: ref, entity: entity),
      child: CoverScope.surface(
        artwork: entity.toArtworkRef(ref.watch(currentServerIdProvider)),
        child: Builder(
          builder: (context) {
            final t = FlumaelTokens.of(context);
            final words = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: tall
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                TitleText(
                  entity.name,
                  role: TitleRole.section,
                  maxLines: 2,
                  wholeWords: true,
                  textAlign: tall ? TextAlign.center : null,
                ),
                const SizedBox(height: 2),
                Text(
                  entitySubtitle(AppLocalizations.of(context), entity),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FlumaelTokens.body(color: t.inkMuted),
                ),
              ],
            );
            Widget button(double size) => FlumaelIconButton(
              icon: AppIcons.play_arrow,
              filled: true,
              size: size,
              tooltip: AppLocalizations.of(context).play,
              onTap: play,
            );
            return Pressable(
              onTap: onOpen,
              fill: t.ground,
              overlayColor: t.ink,
              pressedScale: FlumaelTokens.pressLarge,
              // Half a circle round an artist's picture beside its words.
              shape: circle && !tall
                  ? const ControlShape.pill()
                  : ControlShape.rounded(_corner(tall)),
              builder: (context, states) => Padding(
                padding: EdgeInsets.all(_pad(tall)),
                child: tall
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Flexible(
                            child: Center(
                              child: AspectRatio(
                                aspectRatio: 1,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    LayoutBuilder(
                                      builder: (context, c) =>
                                          DetailCover(entity, size: c.maxWidth),
                                    ),
                                    _sign(states),
                                    PositionedDirectional(
                                      end: circle ? 0 : FlumaelTokens.inlineGap,
                                      bottom: circle
                                          ? 0
                                          : FlumaelTokens.inlineGap,
                                      child: HoverPlay(
                                        shown: states.hovered,
                                        child: button(FlumaelTokens.controlM),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: FlumaelTokens.controlGap),
                          words,
                        ],
                      )
                    : Row(
                        children: [
                          SizedBox.square(
                            dimension: _cover,
                            child: Stack(
                              fit: StackFit.expand,
                              clipBehavior: Clip.none,
                              children: [
                                DetailCover(entity, size: _cover),
                                _sign(states),
                              ],
                            ),
                          ),
                          const SizedBox(width: FlumaelTokens.itemGap),
                          Expanded(child: words),
                          const SizedBox(width: FlumaelTokens.controlGap),
                          Padding(
                            // As far from the pill's end as from its sides.
                            padding: EdgeInsetsDirectional.only(
                              end: circle ? 24 : FlumaelTokens.inlineGap,
                            ),
                            child: button(FlumaelTokens.controlL),
                          ),
                        ],
                      ),
              ),
            );
          },
        ),
      ),
    );
  }
}
