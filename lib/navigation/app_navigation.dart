import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/downloads/background_downloads.dart';
import 'package:flumael/infrastructure/downloads/kept_playlists.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/known_libraries.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/library_check_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_address_provider.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/infrastructure/storage/orphan_sweep.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/back_follow.dart';
import 'package:flumael/navigation/link_listener.dart';
import 'package:flumael/navigation/menu_bar.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/navigation/pane_focus.dart';
import 'package:flumael/navigation/pane_size.dart';
import 'package:flumael/navigation/player_drag.dart';
import 'package:flumael/navigation/router.dart'
    show branchNavigationChanges, branchNavigatorKeys, pageOnTopOf;
import 'package:flumael/navigation/shell_keys.dart';
import 'package:flumael/navigation/transitions/flumael_page_route.dart';
import 'package:flumael/navigation/widgets/bar_pill.dart';
import 'package:flumael/navigation/widgets/page_colours.dart';
import 'package:flumael/navigation/widgets/player_frame.dart';
import 'package:flumael/navigation/widgets/shell_bar.dart';
import 'package:flumael/navigation/widgets/shell_section.dart';
import 'package:flumael/navigation/widgets/sidebar.dart';
import 'package:flumael/navigation/widgets/sidebar_rail.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/providers/player_volume_provider.dart';
import 'package:flumael/player/providers/player_collapse_provider.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/providers/replaced_queue.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/player/widgets/player/open_player.dart';
import 'package:flumael/player/widgets/player/player_column.dart';
import 'package:flumael/player/widgets/player/player_rail.dart';
import 'package:flumael/player/widgets/player/player_strip.dart';
import 'package:flumael/player/widgets/player/player_surface.dart';
import 'package:flumael/shared/providers/discord_presence.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/live_library_updates.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/track_selection.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/message_place.dart';
import 'package:flumael/shared/widgets/flumael/page_pull.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/shared/widgets/shortcuts/shortcuts_sheet.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/feature_data_caches.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flumael/views/library/pages/artist_page.dart';
import 'package:flumael/views/library/pages/artist_tracks_page.dart';
import 'package:flumael/views/library/pages/favourite_songs_page.dart';
import 'package:flumael/views/library/pages/genre_page.dart';
import 'package:flumael/views/library/pages/playlist_page.dart';
import 'package:flumael/views/library/providers/library_place.dart';
import 'package:flumael/views/library/widgets/selection_bar.dart';
import 'package:flumael/views/notifications/notification_events.dart';
import 'package:flumael/views/room/room_library_switch_effects.dart';
import 'package:flumael/views/room/room_listener.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flumael/views/search/search_over.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The app's frame. A wide window ([twoPane]) has the navigation at the left
/// on the window's grey ground, and on it two panes: the page, and the player
/// in the playing cover's colour. A narrow one is all page, with the player
/// and the sections as pills floating over it ([PhoneDock]). Opened, the
/// player grows out of its place over the whole window.
///
/// A page lays itself out in the room its `MediaQuery` gives it. What the
/// dock covers is its bottom padding, which `PageEnd` leaves free.
class AppNavigation extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const AppNavigation({super.key, required this.navigationShell});

  /// The window width from which the navigation and the player stand beside
  /// the page, leaving it room enough.
  static const double twoPane = 1040;

  /// Under this window width the open sidebar would leave a page too little
  /// for its wide form: until the user says otherwise, it starts folded.
  static const double roomy = 1192;

  @override
  ConsumerState<AppNavigation> createState() => _AppNavigationState();
}

class _AppNavigationState extends ConsumerState<AppNavigation>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  /// 0 = the player in its place, 1 = over the whole window.
  late final AnimationController _expansion = AnimationController(
    vsync: this,
    value: 0,
  )..addListener(_onExpansion);
  late final PlayerDrag _drag = PlayerDrag(
    expansion: _expansion,
    settle: (target, velocity) => _animateTo(target, velocity: velocity),
  );

  /// Android's back gesture on the open player, and on a phone's sheet in it.
  late final BackFollow _follow;
  final PlayerBack _playerBack = PlayerBack();

  /// The one the gesture under way moves.
  BackFollow? _followed;

  /// The gesture took the player from the whole window: it is drawn smaller
  /// on its way ([BackFollow.drawnIn]).
  bool _drawsIn = false;

  /// The two columns of a wide window.
  late final PaneSize _sidebar = PaneSize(
    vsync: this,
    prefs: ref.read(sharedPreferencesProvider),
    id: 'sidebar',
    least: Sidebar.least,
    most: Sidebar.most,
  );
  late final PaneSize _column = PaneSize(
    vsync: this,
    prefs: ref.read(sharedPreferencesProvider),
    id: 'player',
    least: PlayerColumn.least,
    most: PlayerColumn.most,
    rail: PlayerRail.width,
  );

  PlayerView _view = PlayerView.cover;

  /// The page the wide window's column shows itself.
  PlayerView _paneView = PlayerView.cover;

  /// Past half way: what back, the keys and a screen reader act on.
  bool _open = false;

  /// Going to the whole window, or there.
  bool _opening = false;

  /// Over the pages, for the way back: from the moment it is asked for.
  bool get _over => _open || _opening;

  /// The open player exists while any of it shows.
  bool _mounted = false;

  /// The page is entirely under the open player.
  bool _covered = false;

  /// The player fades over the window instead of growing (reduce motion).
  bool _fades = false;

  /// The page was last scrolled down (see [PhoneDock.compact]).
  final ValueNotifier<bool> _compactDock = ValueNotifier(false);

  /// True while the player or the search is over the pages.
  final ValueNotifier<bool> _backBlocked = ValueNotifier(false);

  /// The parts of the window, for F6.
  final PaneFocus _parts = PaneFocus();

  /// The settings and the profile in the bars of a phone's pages.
  late final BarPills _barPills = BarPills(vsync: this, selected: _barPlace);

  /// The open player's controls.
  final FocusScopeNode _openFocus = FocusScopeNode(debugLabel: 'open player');

  /// The control the keyboard opened the player from.
  FocusNode? _openedFrom;

  @override
  void initState() {
    super.initState();
    _follow = BackFollow(
      vsync: this,
      value: _expansion,
      settle: (target, velocity) => _animateTo(target, velocity: velocity),
    );
    WidgetsBinding.instance.addObserver(this);
    ref.read(playerCollapseProvider).close = _close;
    playerViewRequests.addListener(_onViewRequest);
    _commands.take(_command);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width;
    // Narrower than two panes it is not there: what it was stays.
    if (width >= AppNavigation.twoPane) {
      _sidebar.narrow(context, narrow: width < AppNavigation.roomy);
    }
  }

  /// The section that the settings or the profile were opened from: back goes
  /// there.
  int _cameFrom = ShellSection.home.branch;

  static bool _isAside(int branch) =>
      branch == settingsBranch || branch == profileBranch;

  /// Whether back has somewhere to go: a page before, or the section before
  /// the settings.
  bool get _goesBack =>
      (_branch?.canPop() ?? false) ||
      _isAside(widget.navigationShell.currentIndex);

  @override
  void didUpdateWidget(AppNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    final was = oldWidget.navigationShell.currentIndex;
    if (!_isAside(was)) _cameFrom = was;
    if (was != widget.navigationShell.currentIndex) _fromPlayer = null;
    _barPills.ride.choose(_barPlace, still: FlumaelMotion.reduced(context));
  }

  /// The place of the page in sight in the pill of a phone's bar.
  int? get _barPlace => switch (widget.navigationShell.currentIndex) {
    settingsBranch => 0,
    profileBranch => 1,
    _ => null,
  };

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    playerViewRequests.removeListener(_onViewRequest);
    _commands.leave(_command);
    _parts.dispose();
    _openFocus.dispose();
    _follow.dispose();
    _expansion.dispose();
    _sidebar.dispose();
    _column.dispose();
    _backBlocked.dispose();
    _searchUnder.dispose();
    _compactDock.dispose();
    _barPills.dispose();
    super.dispose();
  }

  // ── the player ──

  void _onViewRequest() {
    final view = playerViewRequests.value;
    if (view == null || !mounted) return;
    _wide(context) && !_open ? _showInPane(view) : _openPlayer(view);
  }

  void _showInPane(PlayerView view) {
    if (_column.folded) _column.toggle(context);
    setState(() => _paneView = view);
  }

  void _openPlayer(PlayerView view) {
    // Under a phone's player the search stays where it is.
    if (_searchOpen && !_atFoot) _closeSearch();
    setState(() => _view = view);
    _animateTo(1);
  }

  void _close() => _animateTo(0);

  /// With the finger's [velocity], or the speed it already has: called back on
  /// its way it turns round, and never stops first.
  void _animateTo(double target, {double? velocity}) {
    _follow.drop();
    if (target == 1) _fromPlayer = null;
    if (_opening != (target == 1)) setState(() => _opening = target == 1);
    if (_drawsIn && _expansion.value == 1) setState(() => _drawsIn = false);
    final reduced = FlumaelMotion.reduced(context);
    // Under reduce motion a player at rest fades where it is going; one the
    // finger left halfway is there at once.
    final fades = reduced && (_expansion.value == 0 || _expansion.value == 1);
    if (fades != _fades) setState(() => _fades = fades);
    if (reduced) {
      fades
          ? _expansion.animateTo(target, duration: FlumaelMotion.micro)
          : _expansion.value = target;
      return;
    }
    _expansion.animateWith(
      _Settle(_expansion.value, target, velocity ?? _expansion.velocity),
    );
  }

  void _onExpansion() {
    final e = _expansion.value;
    final open = e > 0.5;
    final mounted = e > 0.001;
    final covered = e > 0.999;
    if (_drawsIn && !_follow.held && (e == 0 || e == 1)) {
      setState(() => _drawsIn = false);
    }
    if (open == _open && mounted == _mounted && covered == _covered) return;
    final was = _open;
    setState(() {
      _open = open;
      _mounted = mounted;
      _covered = covered;
    });
    if (open != was) _moveFocus(open);
  }

  /// The keyboard follows the player in and back out, to a control only when
  /// the keyboard opened it. After a click or a swipe it stays on no control,
  /// but inside the shell: what had it is out of reach now, and left to
  /// Flutter it would go above [ShellKeys], where no key is heard.
  void _moveFocus(bool open) {
    if (open) {
      final now = FocusManager.instance.primaryFocus;
      final byKeyboard = now != null && _parts.player.descendants.contains(now);
      _openedFrom = byKeyboard ? now : null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_open) return;
        byKeyboard ? _openFocus.nextFocus() : _openFocus.requestFocus();
      });
    } else {
      final from = _openedFrom;
      _openedFrom = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _open || _searchOpen) return;
        from?.context != null
            ? from!.requestFocus()
            : _branch?.focusNode.requestFocus();
      });
    }
  }

  // ── search, pages, back ──

  bool get _searchOpen => ref.read(globalSearchProvider).open;

  /// On a phone the search's field is in the dock.
  bool get _atFoot => !_wide(context);

  /// The dock rides over the keyboard: from the search's opening until the
  /// keyboard it brought is gone.
  bool _rides = false;

  void _openSearch({String? seed}) {
    if (_open) _close();
    if (_atFoot) _compactDock.value = false;
    _forgetSearch();
    ref.read(globalSearchProvider.notifier).open(seed: seed);
  }

  /// From a phone's dock: its page first. The keyboard would cover it, and
  /// comes with a press on the field, which is where the first press was.
  void _lookAround() {
    _compactDock.value = false;
    _forgetSearch();
    ref.read(globalSearchProvider.notifier).open(write: false);
  }

  /// The page opened from the search, which is found again under it.
  Route<void>? _fromSearch;

  /// The same, until it has gone: on its way it is over the search.
  Route<void>? _overSearch;
  final ValueNotifier<PageOverSearch> _searchUnder = ValueNotifier(
    PageOverSearch.none,
  );

  /// The page opened from the open player, which rises again as it was when
  /// that page goes back. One goes elsewhere another way, and it is forgotten.
  ({Route<void> page, PlayerView view})? _fromPlayer;

  void _backToPlayer(Route<void> page) {
    final from = _fromPlayer;
    if (!mounted || from == null || from.page != page) return;
    _fromPlayer = null;
    if (ref.read(currentTrackProvider).value != null) _openPlayer(from.view);
  }

  void _forgetSearch() {
    _fromPlayer = null;
    _fromSearch = _overSearch = null;
    _searchUnder.value = PageOverSearch.none;
  }

  /// The field had the keyboard, and goes: left to Flutter it would go above
  /// [ShellKeys], unless what was opened took it.
  void _keepKeys() => WidgetsBinding.instance.addPostFrameCallback((_) async {
    // The focus moves after the frame that took the field away.
    await null;
    if (!mounted || _open || _searchOpen) return;
    final at = FocusManager.instance.primaryFocus?.context;
    if (at?.findAncestorWidgetOfExactType<ShellKeys>() != null) return;
    // A sheet over the shell keeps it.
    if (ModalRoute.of(context)?.isCurrent == false) return;
    _branch?.focusNode.requestFocus();
  });

  void _closeSearch() {
    _forgetSearch();
    ref.read(globalSearchProvider.notifier).close();
  }

  NavigatorState? get _branch =>
      branchNavigatorKeys[widget.navigationShell.currentIndex].currentState;

  void _clearTheWay() {
    _closeSearch();
    if (_open) _close();
  }

  /// A page asked for from anywhere opens in the section the user is in.
  void _openPage(Widget page) => _push(page, null);

  /// From its cover, which goes with it.
  void _openFrom(Widget page, CoverStart from) =>
      _push(page, _carries(from) ? from : null);

  /// Only a cover in sight: on the page or in the search, or round them, and
  /// never from under the player.
  bool _carries(CoverStart from) =>
      !_open &&
      from.inSight &&
      (from.navigator == _branch
          ? !_searchOpen
          : from.route == ModalRoute.of(context));

  void _push(Widget page, CoverStart? from) {
    _compactDock.value = false;
    // It comes over the search as over a page, and never over the one that
    // the search hides.
    final search = _searchOpen && !_open;
    final route = FlumaelPageRoute<void>.page(
      page,
      settings: RouteSettings(arguments: page),
      from: from,
      search: search
          ? UnderSearch(
              seen: () => _searchUnder.value != PageOverSearch.none,
              holdsCover:
                  from != null &&
                  from.navigator != _branch &&
                  from.isIn<SearchOver>(),
            )
          : null,
    );
    if (search) {
      _fromSearch = _overSearch = route;
      _searchUnder.value = PageOverSearch.moving;
      ref.read(globalSearchProvider.notifier).leave();
      unawaited(route.popped.then((_) => _backToSearch(route)));
      unawaited(
        route.completed.then(
          (_) => _pageOverSearch(route, AnimationStatus.dismissed),
        ),
      );
    } else {
      if (_searchOpen) _closeSearch();
      if (_over) {
        _close();
        _fromPlayer = (page: route, view: _view);
        unawaited(route.popped.then((_) => _backToPlayer(route)));
      }
    }
    _branch?.push(route);
    if (search) {
      route.animation?.addStatusListener((s) => _pageOverSearch(route, s));
    }
  }

  void _pageOverSearch(Route<void> route, AnimationStatus status) {
    if (!mounted || _overSearch != route) return;
    if (status.isDismissed) _overSearch = null;
    _searchUnder.value = switch (status) {
      AnimationStatus.dismissed => PageOverSearch.none,
      AnimationStatus.completed => PageOverSearch.still,
      _ => PageOverSearch.moving,
    };
  }

  void _backToSearch(Route<void> route) {
    if (!mounted || _fromSearch != route) return;
    _fromSearch = null;
    ref.read(globalSearchProvider.notifier).comeBack();
  }

  void _go(String location) {
    _clearTheWay();
    GoRouter.of(context).go(location);
  }

  /// Back from anywhere — Esc, Alt+← / ⌘[, the mouse's back button,
  /// Android's back: a menu, else a phone's sheet, else the player, else what
  /// is picked in a list, else the search, else the section's page.
  /// Whether something went back.
  bool _back() {
    if (AppMenu.closeOpen()) return true;
    if (_over) {
      _sheetUp ? setState(() => _view = PlayerView.cover) : _close();
      return true;
    }
    if (ref.read(trackSelectionProvider.notifier).clear()) return true;
    if (_searchOpen) {
      final search = ref.read(globalSearchProvider);
      // On a phone the search's own page is behind its results.
      _atFoot && search.query.isNotEmpty
          ? ref.read(globalSearchProvider.notifier).setQuery('')
          : _closeSearch();
      return true;
    }
    final branch = _branch;
    if (branch != null && branch.canPop()) {
      branch.maybePop();
      return true;
    }
    if (!_goesBack) return false;
    _goBranch(_cameFrom);
    return true;
  }

  /// A phone's sheet is over the cover, which is what back shows first.
  bool get _sheetUp => !_wide(context) && _view != PlayerView.cover;

  /// Nothing of the root navigator is over the shell.
  bool get _onTop => ModalRoute.of(context)?.isCurrent ?? true;

  // A button is no gesture: declined, it comes as a plain back.
  @override
  bool handleStartBackGesture(PredictiveBackEvent event) {
    _followed = null;
    if (event.isButtonEvent || !_opening || !_onTop || AppMenu.isOpen) {
      return false;
    }
    final followed = _sheetUp ? _playerBack.sheet : _follow;
    if (followed == null) return false;
    final follows = !FlumaelMotion.reduced(context);
    if (followed == _follow && follows && _expansion.value == 1) {
      setState(() => _drawsIn = true);
    }
    _followed = followed..start(follows: follows);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent event) =>
      _followed?.to(event.progress);

  @override
  void handleCommitBackGesture() => _followed?.commit();

  @override
  void handleCancelBackGesture() => _followed?.cancel();

  /// The album or playlist whose page is on screen, in any section.
  String? get _item => switch (pageOnTopOf(_branch)) {
    PlaylistPage(:final id) || AlbumPage(:final id) => id,
    FavouriteSongsPage() => favouriteSongsId,
    _ => null,
  };

  /// The page on top of the Library; null in another section.
  Widget? get _page =>
      widget.navigationShell.currentIndex == ShellSection.library.branch
      ? pageOnTopOf(_branch)
      : null;

  /// The Library's section the page on screen belongs to, whichever one it
  /// was opened from; null: the section itself is on screen.
  int? get _pageSection => switch (_page) {
    AlbumPage() => libraryTabIndex('albums'),
    ArtistPage() || ArtistTracksPage() => libraryTabIndex('artists'),
    GenrePage() => libraryTabIndex('genres'),
    PlaylistPage() || FavouriteSongsPage() => libraryTabIndex('playlists'),
    _ => null,
  };

  /// The Library at its first page, then what [then] does there.
  void _atLibrary(VoidCallback then) {
    _clearTheWay();
    final branch = ShellSection.library.branch;
    branchNavigatorKeys[branch].currentState?.popUntil((r) => r.isFirst);
    widget.navigationShell.goBranch(branch);
    // A branch never shown is built by going to it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) then();
    });
  }

  /// The page of the last pinned item opened from the sidebar.
  Route<void>? _pinRoute;

  /// A pinned item opens where the user is, and back goes to what was there.
  /// The next one takes its place.
  void _openPin(MediaEntity item, [CoverStart? cover]) {
    if (_item == item.id) {
      _clearTheWay();
      return;
    }
    final branch = _branch;
    if (branch == null) return;
    final settled = _searchOpen;
    final page = detailPageFor(item)!;
    final route = FlumaelPageRoute<void>.page(
      page,
      settings: RouteSettings(arguments: page),
      settled: settled,
      from: cover != null && !settled && _carries(cover) ? cover : null,
    );
    _clearTheWay();
    final last = _pinRoute;
    _pinRoute = route;
    last != null && last.isCurrent && last.navigator == branch
        ? branch.pushReplacement(route)
        : branch.push(route);
  }

  void _openLibrary(int tab) {
    if (widget.navigationShell.currentIndex == ShellSection.library.branch &&
        ref.read(libraryTabProvider) == tab) {
      _topAsked();
    }
    ref.read(libraryTabProvider.notifier).show(tab);
    _atLibrary(() {});
  }

  /// Whether songs are picked in the list on screen.
  bool get _picking => !ref.read(trackSelectionProvider).isEmpty;

  /// What they can do takes the place of a phone's dock, which stays whole
  /// for it, and of the keyboard under a search.
  void _onPicking(bool picking) {
    if (!picking || !_atFoot) return;
    _compactDock.value = false;
    if (isEditingText()) _branch?.focusNode.requestFocus();
  }

  bool _pickAll() {
    final list = ref.read(trackSelectionProvider.notifier).onScreen();
    if (list == null || readHostLibrary(list.context, ref) != null) {
      return false;
    }
    unawaited(_readAll());
    return true;
  }

  Future<void> _readAll() async {
    try {
      await ref.read(trackSelectionProvider.notifier).pickAll();
    } catch (e, s) {
      if (isRequestCancelled(e)) return;
      ErrorReporter.report(e, s, source: 'library', context: 'pick all');
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      unawaited(ErrorDialog.failure(context, l10n.librarySelectAllFailed, e));
    }
  }

  bool _onPageScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    // What is picked is acted on from there, however far it is read.
    if (_picking) return false;
    // The field stays as it is while its results are read.
    if (_atFoot && _searchOpen) return false;
    if (n is ScrollUpdateNotification && n.metrics.extentBefore == 0) {
      // At its top, also when no finger brought it there.
      _compactDock.value = false;
    } else if (n is UserScrollNotification) {
      _barPills.land();
      switch (n.direction) {
        case ScrollDirection.reverse:
          _compactDock.value = true;
        case ScrollDirection.forward:
          _compactDock.value = false;
        case ScrollDirection.idle:
      }
    }
    return false;
  }

  late final MenuCommands _commands = ref.read(menuCommandsProvider.notifier);

  /// A command of the Mac's menu bar, which is there over anything: what is
  /// over the shell goes, unless only the playhead moves.
  void _command(MenuCommand command) {
    if (command == MenuCommand.seekForward) return _seekBy(shellSeekStep);
    if (command == MenuCommand.seekBack) return _seekBy(-shellSeekStep);
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((r) => r == ModalRoute.of(context) || r.isFirst);
    switch (command) {
      case MenuCommand.settings:
        _goBranch(settingsBranch);
      case MenuCommand.home:
        _goBranch(ShellSection.home.branch);
      case MenuCommand.library:
        _goBranch(ShellSection.library.branch);
      case MenuCommand.downloads:
        _goBranch(ShellSection.downloads.branch);
      case MenuCommand.friends:
        _goBranch(ShellSection.friends.branch);
      case MenuCommand.search:
        _openSearch();
      case MenuCommand.lyrics:
        _showPlayerPage(PlayerView.lyrics);
      case MenuCommand.queue:
        _showPlayerPage(PlayerView.queue);
      case MenuCommand.player:
        _open ? _close() : _openPlayer(PlayerView.cover);
      case MenuCommand.refresh:
        PageRefresh.ask();
      case MenuCommand.selectAll:
        _pickAll();
      case MenuCommand.seekForward || MenuCommand.seekBack:
        break;
      case MenuCommand.shortcuts:
        unawaited(showShortcuts(context));
    }
  }

  void _showPlayerPage(PlayerView view) =>
      _wide(context) && !_open ? _showInPane(view) : _openPlayer(view);

  /// The section one is in was pressed: from its first page, to its top.
  void _topAsked() {
    if (!_searchOpen && _branch?.canPop() == false) PageTop.ask();
  }

  /// A section chosen again goes back to its first page, as it was left, and
  /// from there to the top of it.
  void _goBranch(int branch) {
    _compactDock.value = false;
    final shell = widget.navigationShell;
    if (branch == shell.currentIndex) _topAsked();
    _closeSearch();
    if (branch != shell.currentIndex) {
      if (!FlumaelMotion.reduced(context)) _barPills.leave();
      shell.goBranch(branch);
      return;
    }
    _branch?.popUntil((r) => r.isFirst);
    shell.goBranch(branch, initialLocation: true);
  }

  void _playPause() {
    if (ref.read(currentTrackProvider).value == null) return;
    final player = ref.read(playerControllerProvider.notifier);
    final playing =
        ref.read(playerControllerProvider).value?.playWhenReady ?? false;
    playing ? player.pause() : player.play();
  }

  void _seekBy(Duration delta) {
    final track = ref.read(currentTrackProvider).value;
    if (track == null) return;
    final position = ref.read(playerPositionProvider).value ?? Duration.zero;
    var to = position + delta;
    if (to < Duration.zero) to = Duration.zero;
    final duration = track.duration ?? Duration.zero;
    if (duration > Duration.zero && to > duration) to = duration;
    ref.read(playerControllerProvider.notifier).seek(to);
  }

  /// What the shell keeps running whatever page is shown.
  void _listen() {
    // Riverpod pauses a provider nobody listens to, kept alive or not, and a
    // phone's player at rest shows no position: the seek keys read it.
    ref.listen(playerPositionProvider, (_, _) {});
    // The index was rewritten under the same service: every list may point
    // at rows that no longer exist.
    ref.listen(
      localIndexingProvider.select((s) => s.revision),
      (_, _) => invalidateAllMusicDataCaches(ref.invalidate),
    );
    ref.watch(libraryCheckProvider);
    ref.watch(keptPlaylistsProvider);
    ref.listen(backgroundDownloadsProvider, (_, _) {});
    ref.watch(serverAddressCheckProvider);
    ref.watch(knownLibrariesCheckProvider);
    ref.watch(orphanServerDirSweepProvider);
    ref.watch(liveLibraryUpdatesProvider);
    ref.watch(favouritesFollowServerProvider);
    ref.watch(collectionListsProvider);
    // Read before a menu asks whether something is pinned.
    ref.listen(pinsProvider, (_, _) {});
    ref.watch(roomLibrarySwitchEffectsProvider);
    // A page of the other library would ask this one's server for its ids.
    ref.listen(activeRoomLibraryProvider.select((b) => b?.serverId), (
      previous,
      next,
    ) {
      if (previous == next) return;
      _fromSearch = _fromPlayer = null;
      for (final branch in [
        ShellSection.home.branch,
        ShellSection.library.branch,
        searchBranch,
        ShellSection.friends.branch,
        profileBranch,
      ]) {
        branchNavigatorKeys[branch].currentState?.popUntil((r) => r.isFirst);
      }
    });
    ref.listen(globalSearchProvider.select((s) => s.open), (_, open) {
      if (!open) _keepKeys();
    });
    ref.listen(
      trackSelectionProvider.select((s) => !s.isEmpty),
      (_, picking) => _onPicking(picking),
    );
    ref.listen(replacedQueueProvider, (_, queue) {
      if (queue == null) return;
      ref.read(replacedQueueProvider.notifier).said();
      final player = ref.read(playerControllerProvider.notifier);
      showAppMessage(
        ScaffoldMessenger.maybeOf(context),
        AppLocalizations.of(context).queueReplaced,
        onUndo: () => unawaited(player.putBackQueue(queue)),
      );
    });
    // The page of the ways into a room goes, and its field with it.
    ref.listen(
      roomControlsProvider.select((c) => c.inRoom),
      (_, _) => _keepKeys(),
    );
  }

  @override
  Widget build(BuildContext context) {
    _listen();
    final searchOpen = ref.watch(globalSearchProvider.select((s) => s.open));
    final picking = ref.watch(trackSelectionProvider.select((s) => !s.isEmpty));
    // Android's gesture lets go of them first; a swipe from the edge closes
    // the page with them.
    _backBlocked.value =
        _over ||
        searchOpen ||
        picking && defaultTargetPlatform == TargetPlatform.android;
    final columns = _columns();
    return ListenableBuilder(
      listenable: branchNavigationChanges,
      builder: (context, child) => PopScope(
        // The system asks whether anything goes back before it says so: also
        // for a section's page, or it would leave the app with one open.
        canPop: !_over && !searchOpen && !picking && !_goesBack,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: child!,
      ),
      // go_router hands Android's back to the current branch navigator
      // first, which would pop the page under what is open. What is over the
      // shell itself, a sheet, is go_router's.
      child: BackButtonListener(
        onBackButtonPressed: () async =>
            _onTop &&
            (AppMenu.closeOpen() ||
                (_searchOpen || _over || _picking) && _back()),
        child: ShellKeys(
          searchOpen: () => _searchOpen && !_open,
          playerOpen: () => _open,
          onBack: _back,
          onPlayPause: _playPause,
          onSeekBy: _seekBy,
          onTrack: (by) {
            final player = ref.read(playerControllerProvider.notifier);
            by < 0 ? player.skipToPrevious() : player.skipToNext();
          },
          onVolume: (by) => ref.read(playerVolumeProvider.notifier).turn(by),
          onShortcuts: () => unawaited(showShortcuts(context)),
          onPane: _parts.go,
          onRefresh: PageRefresh.ask,
          onSelectAll: _pickAll,
          onSettings: () => _goBranch(settingsBranch),
          onSection: (s) => _goBranch(s.branch),
          onSearch: (seed) => _openSearch(seed: seed),
          onType: (c) => ref.read(globalSearchProvider.notifier).type(c),
          child: PageOpener(
            open: _openPage,
            openFrom: _openFrom,
            go: _go,
            sidebar: _wide(context),
            child: NotificationEvents(
              child: DiscordPresenceSync(
                child: RoomListener(
                  child: LinkListener(
                    child: ListenableBuilder(
                      listenable: Listenable.merge([_sidebar, _column]),
                      builder: (context, body) {
                        final (:place, :inset) = _messagePlace(context);
                        return MessagePlace(
                          place: place,
                          inset: inset,
                          player: _expansion,
                          child: Scaffold(
                            // The frame fills it ([_WindowGround]).
                            backgroundColor: Colors.transparent,
                            resizeToAvoidBottomInset: false,
                            body: body,
                          ),
                        );
                      },
                      // Only the messages have that theme: the pages keep the
                      // window's, or each would build again with a column's
                      // width and with the player.
                      child: Theme(
                        data: Theme.of(context),
                        child: LayoutBuilder(
                          builder: (context, c) => ListenableBuilder(
                            listenable: Listenable.merge([_sidebar, _column]),
                            builder: (context, _) =>
                                _frame(context, c.biggest, searchOpen, columns),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// How wide a message is beside the sidebar, where the page has the room.
  static const double _message = 400;

  /// A message stands over the page and in the middle of it, clear of the
  /// sidebar and the player; over the open player it is in the middle of the
  /// window, above its transport. On a phone it stands over the dock. The
  /// colours of a page are its own ([PageColours]): in here a step of the
  /// album's colour would reach every page there is.
  ({Object place, EdgeInsets inset}) _messagePlace(BuildContext context) {
    if (_wide(context)) {
      final window = MediaQuery.sizeOf(context);
      final over = _open ? Offset.zero & window : _panes(context, window).page;
      final width = math.min(_message, over.width - 2 * FlumaelTokens.itemGap);
      return (
        place: (wide: true, open: _open, raised: _picking),
        inset: EdgeInsets.fromLTRB(
          over.center.dx - width / 2,
          0,
          window.width - over.center.dx - width / 2,
          _open
              ? OpenPlayer.wideFoot(context)
              : window.height -
                    over.bottom +
                    (_picking ? SelectionBar.room : 0) +
                    FlumaelTokens.itemGap,
        ),
      );
    }
    // The Scaffold keeps a message clear of the system's own bar by itself.
    // Over the open player it stands on the sheet's edge: the transport, just
    // above, stays in reach.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final search = !_open && keyboard > 0 && _searchOpen;
    final bottom = _open
        ? FlumaelTokens.controlGap
        // The search's field, which rides on the keyboard.
        : search
        ? keyboard +
              PhoneDock.bar +
              2 * PhoneDock.gap -
              MediaQuery.viewPaddingOf(context).bottom
        : PhoneDock.heightFor(context) -
              MediaQuery.viewPaddingOf(context).bottom +
              PhoneDock.gap;
    return (
      place: (wide: false, open: _open, raised: search),
      inset: EdgeInsets.fromLTRB(16, 0, 16, bottom),
    );
  }

  static bool _wide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= AppNavigation.twoPane;

  /// Where the panes of a wide window are, and the page and the player of a
  /// phone.
  ({
    double sidebarOpen,
    double sidebar,
    double columnOpen,
    double column,
    Rect docked,
    Rect page,
  })
  _panes(BuildContext context, Size window) {
    final mq = MediaQuery.of(context);
    final wide = _wide(context);
    const gap = FlumaelTokens.paneGap;
    // Panes stand clear of a tablet's own bars.
    final top = math.max(gap, mq.viewPadding.top);
    final bottom = window.height - math.max(gap, mq.viewPadding.bottom);
    // The page keeps its room: the sidebar has what it leaves first, then the
    // player.
    final free = window.width - PaneSize.page - 2 * gap;
    final sidebarOpen = _sidebar.open(
      rest: Sidebar.width,
      room: free - _column.at(PlayerColumn.least),
    );
    final sidebar = _sidebar.at(sidebarOpen);
    final columnOpen = _column.open(
      rest: PlayerColumn.widthFor(window.width),
      room: free - sidebar,
    );
    final column = _column.at(columnOpen);
    final docked = wide
        ? Rect.fromLTRB(
            window.width - gap - column,
            top,
            window.width - gap,
            bottom,
          )
        : PhoneDock.playerRect(context, window);
    final page = wide
        ? Rect.fromLTRB(sidebar, top, docked.left - gap, bottom)
        : Offset.zero & window;
    return (
      sidebarOpen: sidebarOpen,
      sidebar: sidebar,
      columnOpen: columnOpen,
      column: column,
      docked: docked,
      page: page,
    );
  }

  /// What the two columns hold, open and folded. Built with the shell and not
  /// with its panes: one that moves places them, and builds none again.
  ({Widget sidebar, Widget sidebarRail, Widget player, Widget playerRail})
  _columns() {
    final branch = widget.navigationShell.currentIndex;
    return (
      sidebar: ListenableBuilder(
        listenable: branchNavigationChanges,
        builder: (context, _) => Sidebar(
          branch: branch,
          canPop: _branch?.canPop() ?? false,
          item: _item,
          pageSection: _pageSection,
          onBack: _back,
          onBranch: _goBranch,
          onLibrary: _openLibrary,
          onPin: _openPin,
        ),
      ),
      sidebarRail: ListenableBuilder(
        listenable: branchNavigationChanges,
        builder: (context, _) => SidebarRail(
          branch: branch,
          canPop: _branch?.canPop() ?? false,
          item: _item,
          onBack: _back,
          onBranch: _goBranch,
          onPin: _openPin,
        ),
      ),
      player: PlayerColumn(
        onOpen: _openPlayer,
        view: _paneView,
        onView: (v) {
          infoTrack.value = null;
          setState(() => _paneView = v);
          _keepKeys();
        },
      ),
      playerRail: PlayerRail(onOpen: _openPlayer, onView: _showInPane),
    );
  }

  /// It reads no colour: what stands on one is built once, and only the
  /// grounds follow the album ([_WindowGround], [_SidebarScope],
  /// [_PagesGround]).
  Widget _frame(
    BuildContext context,
    Size window,
    bool searchOpen,
    ({Widget sidebar, Widget sidebarRail, Widget player, Widget playerRail})
    columns,
  ) {
    final mq = MediaQuery.of(context);
    final wide = _wide(context);
    final branch = widget.navigationShell.currentIndex;
    const gap = FlumaelTokens.paneGap;
    final panes = _panes(context, window);
    final (:sidebarOpen, :sidebar, :columnOpen, :column, docked: _, :page) =
        panes;
    final up = mq.viewInsets.bottom;
    if (!wide && searchOpen) {
      _rides = true;
    } else if (up == 0) {
      _rides = false;
    }
    final sections = wide ? Rect.zero : PhoneDock.sectionsRect(context, window);
    // As far from the keyboard as the two pills are from each other.
    final lift = _rides
        ? math.max(0.0, up + PhoneDock.gap - (window.height - sections.bottom))
        : 0.0;
    // The player gives its room to the results.
    final pill = 1 - (lift / PhoneDock.pill).clamp(0.0, 1.0);
    final docked = panes.docked.translate(0, -lift);
    _drag.travel = math.max(1, wide ? window.height : docked.top);

    // Out of reach under the open player, and still once it covers it. Nor is
    // it drawn there: each frame of the player would draw all of it again.
    Widget under(Widget child) => ExcludeFocus(
      excluding: _open,
      child: ExcludeSemantics(
        excluding: _open,
        child: TickerMode(
          enabled: !_covered,
          child: Visibility.maintain(visible: !_covered, child: child),
        ),
      ),
    );

    // What the keyboard takes of the page, and the dock, where the keyboard
    // is not over it.
    final keyboard = math.max(
      0.0,
      mq.viewInsets.bottom - (window.height - page.bottom),
    );
    final rest = !wide
        ? PhoneDock.heightFor(context)
        : _picking
        ? SelectionBar.room
        : 0.0;
    // Under the search what it takes is over the keyboard.
    final dock = lift == 0
        ? rest
        : keyboard +
              2 * PhoneDock.gap +
              PhoneDock.bar +
              (PhoneDock.pill + PhoneDock.gap) * pill;

    return PageGround(
      phone: !wide,
      child: FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: Stack(
          children: [
            const Positioned.fill(child: _WindowGround()),
            if (wide)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: sidebar,
                child: under(
                  _SidebarScope(
                    child: _Part(
                      order: 0,
                      focusNode: _parts.sidebar,
                      child: FoldingPane(
                        size: _sidebar,
                        open: sidebarOpen,
                        side: Alignment.centerLeft,
                        rail: columns.sidebarRail,
                        child: columns.sidebar,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned.fromRect(
              key: const ValueKey('page'),
              rect: page,
              child: under(
                ClipRRect(
                  borderRadius: BorderRadius.circular(
                    wide ? FlumaelShape.pane : 0,
                  ),
                  clipBehavior: wide ? Clip.antiAlias : Clip.none,
                  child: _PagesGround(
                    bar: wide
                        ? Positioned(
                            left: SelectionBar.edge,
                            right: SelectionBar.edge,
                            bottom: keyboard + SelectionBar.edge,
                            child: _Part(
                              order: 1.5,
                              focusNode: _parts.picked,
                              child: const SelectionBar(hug: true),
                            ),
                          )
                        : null,
                    child: MediaQuery(
                      // A page sees the room it has as its window, and what
                      // the keyboard and the dock take of it.
                      data: mq.copyWith(
                        size: page.size,
                        padding: mq.padding.copyWith(
                          top: wide ? 0 : null,
                          bottom: math.max(0, dock - keyboard),
                        ),
                        viewPadding: mq.viewPadding.copyWith(
                          top: wide ? 0 : null,
                          bottom: rest,
                        ),
                        viewInsets: mq.viewInsets.copyWith(bottom: keyboard),
                      ),
                      child: _Part(
                        order: 1,
                        focusNode: _parts.page,
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _onPageScroll,
                          child: _pages(wide),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (!wide)
              Positioned.fill(child: under(BarPillOver(pills: _barPills))),
            if (wide) ...[
              Positioned(
                left: page.left - PaneEdge.room / 2,
                width: PaneEdge.room,
                top: 0,
                bottom: 0,
                child: PaneEdge(
                  key: const ValueKey('sidebar edge'),
                  size: _sidebar,
                  label: (l10n, {required folded}) =>
                      folded ? l10n.sidebarExpand : l10n.sidebarCollapse,
                  width: () => sidebar,
                  widthAt: (x) => x,
                ),
              ),
              Positioned(
                left: docked.left - PaneEdge.room,
                width: PaneEdge.room,
                top: 0,
                bottom: 0,
                child: PaneEdge(
                  key: const ValueKey('player edge'),
                  size: _column,
                  label: (l10n, {required folded}) =>
                      folded ? l10n.playerUnfold : l10n.playerFold,
                  width: () => column,
                  widthAt: (x) => window.width - gap - x,
                ),
              ),
            ],
            if (!wide)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: lift == 0
                    ? DockFade.heightFor(context)
                    : up + DockFade.heightOver(pill),
                child: Builder(
                  builder: (context) => DockFade(
                    ground: PageGround.tokensOf(context).ground,
                    player: pill,
                  ),
                ),
              ),
            if (!wide)
              Positioned.fromRect(
                rect: sections.translate(0, -lift),
                child: under(
                  _Part(
                    // At the foot, under the player.
                    order: 3,
                    focusNode: _parts.sidebar,
                    child: PhoneDock(
                      expansion: _expansion,
                      section: sectionOf(branch),
                      searching: searchOpen,
                      picking: _picking,
                      compact: _compactDock,
                      onSection: (s) => _goBranch(s.branch),
                      onSearch: _lookAround,
                      onBack: _closeSearch,
                      onLibrary: _openLibrary,
                      onPlaylist: _openPin,
                    ),
                  ),
                ),
              ),
            PlayerSurface(
              key: const ValueKey('player'),
              child: PlayerFrame(
                expansion: _expansion,
                fades: _fades,
                drawsIn: _drawsIn,
                docked: docked,
                window: window,
                wide: wide,
                drag: _drag,
                compact: _compactDock,
                open: _open,
                shown: pill,
                dockedChild: _Part(
                  order: 2,
                  focusNode: _parts.player,
                  child: wide
                      ? FoldingPane(
                          size: _column,
                          open: columnOpen,
                          side: Alignment.centerRight,
                          rail: columns.playerRail,
                          child: columns.player,
                        )
                      : PlayerStrip(
                          onOpen: () => _openPlayer(PlayerView.cover),
                        ),
                ),
                openChild: _mounted
                    ? FocusScope(
                        node: _openFocus,
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _drag.onScroll,
                          child: PlayerScrollScope(
                            drag: _drag,
                            child: OpenPlayer(
                              view: _view,
                              wide: wide,
                              onView: (v) {
                                infoTrack.value = null;
                                setState(() => _view = v);
                              },
                              onClose: _close,
                              back: _playerBack,
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// What a page starts with beside the sidebar.
  static Widget _air(BuildContext context) =>
      const SizedBox(height: PageBar.air);

  /// What a page starts with on a phone: its own bar, for the section it is
  /// in, whichever the shell shows.
  Widget _bar(BuildContext context) {
    final navigator = Navigator.of(context);
    var branch = branchNavigatorKeys.indexWhere(
      (k) => k.currentState == navigator,
    );
    if (branch < 0) branch = widget.navigationShell.currentIndex;
    return ShellBar(
      pills: _barPills,
      section: sectionOf(branch),
      settings: branch == settingsBranch,
      profile: branch == profileBranch,
      canPop: !(ModalRoute.of(context)?.isFirst ?? true),
      onBack: () => _branch?.maybePop(),
      onSettings: () => _goBranch(settingsBranch),
      onProfile: () => _goBranch(profileBranch),
    );
  }

  /// What the search's own page starts with on a phone.
  Widget _searchBar(BuildContext context) => ShellBar(
    name: AppLocalizations.of(context).navSearch,
    section: null,
    settings: false,
    profile: false,
    canPop: false,
    onBack: _back,
    onSettings: () => _goBranch(settingsBranch),
    onProfile: () => _goBranch(profileBranch),
  );

  Widget _pages(bool wide) => PageBar(
    builder: wide ? _air : _bar,
    bare: wide,
    child: SearchOver(
      // The rail has no room for it.
      field: wide && _sidebar.folded,
      atFoot: !wide,
      bar: _searchBar,
      page: _searchUnder,
      child: ShellBackScope(
        blocked: _backBlocked,
        child: widget.navigationShell,
      ),
    ),
  );
}

/// What the window is painted with under its panes, and a phone's page.
class _WindowGround extends StatelessWidget {
  const _WindowGround();

  @override
  Widget build(BuildContext context) {
    final t = PageGround.tokensOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemOverlayFor(t),
      child: ColoredBox(
        color: _AppNavigationState._wide(context)
            ? FlumaelTokens.frame(context).surfaceContainer
            : t.ground,
      ),
    );
  }
}

/// The sidebar stands on the window's own ground.
class _SidebarScope extends StatelessWidget {
  final Widget child;

  const _SidebarScope({required this.child});

  @override
  Widget build(BuildContext context) =>
      TokenScope(tokens: FlumaelTokens.frame(context), child: child);
}

/// What is over every page: their ground, and the colours of what the shell
/// itself draws on it. Each page has its own ([PageColours]).
class _PagesGround extends StatelessWidget {
  /// What stands over them, at their foot.
  final Widget? bar;
  final Widget child;

  const _PagesGround({required this.bar, required this.child});

  @override
  Widget build(BuildContext context) {
    final t = PageGround.tokensOf(context);
    return ColoredBox(
      color: t.ground,
      child: TokenScope(
        tokens: t,
        child: Stack(fit: StackFit.expand, children: [child, ?bar]),
      ),
    );
  }
}

/// The player settling at an end, from where the finger left it, over as it
/// first gets there: both ways it comes to rest without a bounce, and does not
/// stop short. Its controls answer from half way, long before.
class _Settle extends Simulation {
  final ArrivingSpring _spring;

  _Settle(double from, double to, double velocity)
    : _spring = ArrivingSpring(
        FlumaelSprings.surface,
        from: from,
        to: to,
        velocity: velocity,
        still: 0.0008,
      );

  @override
  double x(double time) => isDone(time) ? _spring.to : _spring.x(time);

  @override
  double dx(double time) => isDone(time) ? 0 : _spring.dx(time);

  @override
  bool isDone(double time) =>
      _spring.isDone(time) ||
      (_spring.to == 1 ? _spring.x(time) >= 0.999 : _spring.x(time) <= 0.0005);
}

/// A part of the window, for the keyboard: Tab goes through all of it before
/// the next in [order], and F6 finds it by its [focusNode].
class _Part extends StatelessWidget {
  final double order;
  final FocusNode focusNode;
  final Widget child;

  const _Part({
    required this.order,
    required this.focusNode,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => FocusTraversalOrder(
    order: NumericFocusOrder(order),
    child: FocusTraversalGroup(
      child: Focus(focusNode: focusNode, child: child),
    ),
  );
}
