// The sidebar in the real shell: what is pinned in it, going back, what it
// marks as shown, and the friends it draws.

import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/pins/pin_store.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/app_navigation.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/navigation/router.dart'
    show BranchObserver, branchNavigatorKeys;
import 'package:flumael/navigation/transitions/flumael_page_route.dart';
import 'package:flumael/navigation/widgets/player_frame.dart';
import 'package:flumael/navigation/widgets/sidebar.dart';
import 'package:flumael/navigation/widgets/sidebar_pins.dart';
import 'package:flumael/navigation/widgets/sidebar_rail.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/app_notifications.dart'
    show notificationBackendProvider;
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/track_selection.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/flumael/dock_lines.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/dock_place.dart';
import 'package:flumael/shared/widgets/flumael/dock_ride.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/image/cover_source.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/pin_drag.dart';
import 'package:flumael/shared/widgets/library/selectable_track_row.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flumael/views/library/pages/favourite_songs_page.dart';
import 'package:flumael/views/library/pages/playlist_page.dart';
import 'package:flumael/views/library/utils/picks_tracks.dart';
import 'package:flumael/views/library/widgets/selection_bar.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flumael/views/search/search_field.dart';
import 'package:flumael/views/search/search_over.dart';
import 'package:flumael/views/search/search_results_view.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../friends/friend_fakes.dart';
import '../helpers/memory_database.dart';
import '../notifications/notifications_test.dart' show FakeBackend;
import '../player/player_harness.dart';

class _Servers extends MusicServiceController {
  @override
  Future<MusicServiceControllerState> build() async =>
      const MusicServiceControllerState();
  @override
  MusicService? get service => null;
}

class _Library extends PlayerLibrary {
  _Library(this.edits);

  final bool edits;
  bool refuse = false;

  @override
  Future<SearchResults> search(String query) async =>
      const SearchResults(albums: [_album]);

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) async => const [];

  List<MediaEntity> listed = _playlists;
  final added = <(String, List<String>)>[];

  @override
  Future<void> addToPlaylist(String playlistId, List<String> itemIds) async {
    if (refuse) throw const SocketException('refused');
    added.add((playlistId, itemIds));
  }

  @override
  ServiceCapabilities get capabilities =>
      ServiceCapabilities(playlistEdit: edits);

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) async {
    return startIndex > 0 ? const [] : listed;
  }

  @override
  Future<List<MediaEntity>> getPlaylistTracks(
    String playlistId, {
    int? startIndex,
    int? limit,
  }) async => const [];
}

const _playlists = [
  MediaEntity(id: 'p1', name: 'Dinner', type: MediaItemType.playlist),
  MediaEntity(id: 'p2', name: 'Running', type: MediaItemType.playlist),
  MediaEntity(id: 'p3', name: 'Night', type: MediaItemType.playlist),
];

const _favourites = MediaEntity(
  id: favouriteSongsId,
  name: '',
  type: MediaItemType.playlist,
);

const _album = MediaEntity(
  id: 'a1',
  name: 'Blue Hour',
  type: MediaItemType.album,
);

const _song = MediaEntity(id: 't1', name: 'T', type: MediaItemType.song);

/// A list of songs, one of them.
final Widget _songs = SelectableTrackRow(
  track: _song,
  index: 0,
  around: () => const [(0, _song)],
  place: RowPlace.only,
  onPlay: () {},
);

Future<void> _fold(WidgetTester tester) async {
  await tester.drag(
    find.byKey(const ValueKey('sidebar edge')),
    const Offset(-400, 0),
  );
  await tester.pumpAndSettle();
}

/// What is pinned, as it is shown and as it is kept.
List<String> _pins(PlayerHarness h) => [
  for (final p in h.container.read(pinsProvider)!) p.id,
];

/// Where what is dragged would go.
final _line = find.descendant(
  of: find.byType(SidebarPins),
  matching: find.byWidgetPredicate((w) => '${w.runtimeType}' == '_DropLine'),
);

/// The pinned in sight, from the top.
List<String> _names(WidgetTester tester) => [
  for (final p in tester.widgetList<PinDrag>(
    find.descendant(
      of: find.byType(SidebarPins),
      matching: find.byType(PinDrag),
    ),
  ))
    p.item.name,
];

/// The pointer takes [from] and holds it over [to], [by] from its middle.
Future<TestGesture> _hold(
  WidgetTester tester,
  Finder from,
  Finder to, {
  double by = 0,
}) async {
  final drag = await tester.startGesture(
    tester.getCenter(from),
    kind: PointerDeviceKind.mouse,
  );
  await drag.moveBy(const Offset(-30, 0));
  await tester.pump();
  await drag.moveTo(tester.getCenter(to) + Offset(0, by));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  return drag;
}

Future<PlayerHarness> _pump(
  WidgetTester tester, {
  FakeFriends? friends,
  bool edits = true,
  _Library? library,
  Widget? page,
  List<MediaEntity> pins = const [_favourites, ..._playlists],
}) async {
  setWindow(tester, const Size(1280, 900));
  final db = memoryDatabase();
  await PinStore(db, 's').edit((_) => pins);
  final h = await playerContainer(
    tester,
    library: library ?? _Library(edits),
    server: 's',
    overrides: [
      localMusicDatabaseProvider.overrideWithValue(db),
      notificationBackendProvider.overrideWithValue(FakeBackend()),
      friendsControllerProvider.overrideWith(() => friends ?? FakeFriends()),
      musicServiceControllerProvider.overrideWith(_Servers.new),
      isAuthenticatedProvider.overrideWithValue(true),
    ],
  );
  final router = GoRouter(
    initialLocation: '/0',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppNavigation(navigationShell: shell),
        branches: [
          for (final (i, key) in branchNavigatorKeys.indexed)
            StatefulShellBranch(
              navigatorKey: key,
              observers: [BranchObserver()],
              routes: [
                GoRoute(
                  path: '/$i',
                  pageBuilder: (_, state) => FlumaelPage<void>(
                    key: state.pageKey,
                    child: page ?? Center(child: Text('page $i')),
                  ),
                ),
              ],
            ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: h.container,
      child: MaterialApp.router(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return h;
}

Finder _row(String name) =>
    find.descendant(of: find.byType(Sidebar), matching: find.text(name));

final _back = find.descendant(
  of: find.byType(Sidebar),
  matching: find.byTooltip('Back'),
);

/// Back is there only while there is somewhere to go back to.
bool _canGoBack(WidgetTester tester) => _back.evaluate().isNotEmpty;

/// The rows marked as shown.
List<String> _marked(WidgetTester tester) => [
  for (final e
      in find
          .descendant(
            of: find.byType(Sidebar),
            matching: find.byWidgetPredicate(
              (w) => w is Pressable && w.selected == true,
            ),
          )
          .evaluate())
    tester
        .widget<Text>(
          find
              .descendant(
                of: find.byWidget(e.widget),
                matching: find.byType(Text),
              )
              .first,
        )
        .data!,
];

/// The playlists whose page is in the tree, the top one last.
List<String> _pages(WidgetTester tester) => [
  for (final p in tester.widgetList<PlaylistPage>(
    find.byType(PlaylistPage, skipOffstage: false),
  ))
    p.id,
];

/// A page of three songs, and a field.
class _Songs extends ConsumerStatefulWidget {
  const _Songs();

  @override
  ConsumerState<_Songs> createState() => _SongsState();
}

class _SongsState extends ConsumerState<_Songs> with PicksTracks {
  @override
  Future<Iterable<(int, MediaEntity)>> everySong() async => [
    for (var i = 0; i < 3; i++) (i, _song.copyWith(id: '$i')),
  ];

  @override
  Widget build(BuildContext context) =>
      const Align(child: SizedBox(width: 200, child: TextField()));
}

void main() {
  testWidgets('one playlist takes the place of the other, and back goes home', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(_row('Dinner'));
    await tester.pumpAndSettle();
    expect(_marked(tester), ['Dinner']);
    expect(find.text('page 1'), findsNothing);

    await tester.tap(_row('Running'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 30));
      expect(find.text('page 1'), findsNothing, reason: 'frame $i');
    }
    await tester.pumpAndSettle();
    expect(_pages(tester), ['p2']);
    expect(_marked(tester), ['Running']);

    await tester.tap(_back);
    await tester.pumpAndSettle();
    expect(find.text('page 0'), findsOneWidget);
    expect(_marked(tester), ['Home']);
    expect(_canGoBack(tester), isFalse);
    await unmount(tester);
  });

  testWidgets('quick clicks leave the last one alone', (tester) async {
    await _pump(tester);
    for (final name in ['Dinner', 'Running', 'Night', 'Night', 'Running']) {
      await tester.tap(_row(name));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
    expect(_pages(tester), ['p2']);
    expect(_marked(tester), ['Running']);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('page 0'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('it opens over the page one is on, and back goes to that', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(_row('Albums'));
    await tester.pumpAndSettle();
    branchNavigatorKeys[1].currentState!.push(
      FlumaelPageRoute<void>.page(const Center(child: Text('album'))),
    );
    await tester.pumpAndSettle();
    await tester.tap(_row('Dinner'));
    await tester.pumpAndSettle();
    expect(_marked(tester), ['Dinner']);
    await tester.tap(_back);
    await tester.pumpAndSettle();
    expect(find.text('album'), findsOneWidget);
    expect(_marked(tester), ['Albums']);
    await unmount(tester);
  });

  testWidgets('the section one is in goes back to its first page, as it was '
      'left, and then to its top', (tester) async {
    await _pump(
      tester,
      page: const PageScroll(
        slivers: [SliverToBoxAdapter(child: SizedBox(height: 4000))],
      ),
    );
    for (final (row, branch) in [('Home', 0), ('Library', 1), ('Songs', 1)]) {
      await tester.tap(_row(row));
      await tester.pumpAndSettle();
      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(PageScroll),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      position.jumpTo(900);
      branchNavigatorKeys[branch].currentState!.push(
        FlumaelPageRoute<void>.page(const Center(child: Text('album'))),
      );
      await tester.pumpAndSettle();
      await tester.tap(_row(row));
      await tester.pumpAndSettle();
      expect(find.text('album'), findsNothing);
      expect(position.pixels, 900, reason: row);
      await tester.tap(_row(row));
      await tester.pumpAndSettle();
      expect(position.pixels, 0, reason: row);
    }
    await unmount(tester);
  });

  testWidgets('back from the settings goes to the section before them', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(_row('Downloads'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('page 0'), findsNothing);
    // Android's own back, which would leave the app.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(_marked(tester), ['Downloads']);
    await unmount(tester);
  });

  testWidgets('it starts folded where the page would have too little room, '
      'and the user has the last word', (tester) async {
    final h = await _pump(tester);
    final rail = find.byType(SidebarRail);
    expect(rail, findsNothing);
    for (final (width, folded) in [
      (1191.0, true),
      (1192.0, false),
      (1040.0, true),
    ]) {
      setWindow(tester, Size(width, 900));
      await tester.pumpAndSettle();
      expect(rail.evaluate().isNotEmpty, folded, reason: '$width');
    }
    final prefs = h.container.read(sharedPreferencesProvider);
    expect(prefs.getBool('pane_sidebar_folded'), isNull);
    await tester.drag(
      find.byKey(const ValueKey('sidebar edge')),
      const Offset(200, 0),
    );
    await tester.pumpAndSettle();
    expect(rail, findsNothing);
    expect(prefs.getBool('pane_sidebar_folded'), isFalse);
    await unmount(tester);
  });

  testWidgets('Tab goes down the sidebar, then to the page and the player', (
    tester,
  ) async {
    await _pump(
      tester,
      page: Center(
        child: Pressable(onTap: () {}, child: const Text('here')),
      ),
    );
    final parts = <String>[];
    var y = -1.0;
    for (var i = 0; i < 60 && parts.length < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final now = FocusManager.instance.primaryFocus!;
      final part = now.ancestors
          .map((n) => n.debugLabel)
          .whereType<String>()
          .firstWhere((l) => l.endsWith(' pane'), orElse: () => 'none');
      final name = part.split(' ').first;
      if (parts.isEmpty || parts.last != name) parts.add(name);
      if (name == 'sidebar') {
        expect(now.rect.center.dy, greaterThanOrEqualTo(y - 24));
        y = now.rect.center.dy;
      }
    }
    expect(parts, ['page', 'player', 'sidebar', 'page']);
    await unmount(tester);
  });

  testWidgets('the search marks no section, and back only closes it', (
    tester,
  ) async {
    final h = await _pump(tester);
    await tester.tap(_row('Dinner'));
    await tester.pumpAndSettle();
    h.container.read(globalSearchProvider.notifier).open();
    await tester.pumpAndSettle();
    expect(_marked(tester), isEmpty);

    await tester.tap(_back);
    await tester.pumpAndSettle();
    expect(h.container.read(globalSearchProvider).open, isFalse);
    expect(_pages(tester), ['p1']);
    expect(_marked(tester), ['Dinner']);
    await unmount(tester);
  });

  group('a page opened from the search', () {
    final results = find.byType(SearchResultsView);
    final cover = find.descendant(
      of: results,
      matching: find.byType(CommonImage),
    );

    /// The page the search was opened on is not seen.
    bool hidden(WidgetTester tester) => tester
        .widget<FlumaelPageTransition>(
          find
              .ancestor(
                of: find.text('page 0', skipOffstage: false),
                matching: find.byType(
                  FlumaelPageTransition,
                  skipOffstage: false,
                ),
              )
              .first,
        )
        .unseen;

    /// The results are painted, under the page.
    bool under(WidgetTester tester) {
      final layers = tester.widget<Stack>(
        find
            .descendant(
              of: find.byType(SearchOver),
              matching: find.byType(Stack),
            )
            .first,
      );
      final shown = tester
          .widget<AnimatedOpacity>(
            find
                .ancestor(of: results, matching: find.byType(AnimatedOpacity))
                .at(
                  // The results' own is the nearest.
                  find
                          .ancestor(
                            of: results,
                            matching: find.byType(AnimatedOpacity),
                          )
                          .evaluate()
                          .length -
                      1,
                ),
          )
          .opacity;
      return layers.children.first.key == const ValueKey('over') && shown == 1;
    }

    Future<PlayerHarness> open(WidgetTester tester) async {
      final h = await _pump(tester);
      h.container.read(globalSearchProvider.notifier).open(seed: 'blue');
      await tester.pumpAndSettle();
      return h;
    }

    testWidgets(
      'comes with its cover over the results, and goes back to them',
      (tester) async {
        final h = await open(tester);
        final from = tester.getRect(cover.first);
        await tester.tap(cover.first);
        for (var i = 0; find.byType(TravellingCover).evaluate().isEmpty; i++) {
          // The results until then, and never the page they hide.
          expect(
            under(tester) || cover.first.hitTestable().evaluate().isNotEmpty,
            isTrue,
          );
          expect(i, lessThan(3));
          await tester.pump(const Duration(milliseconds: 16));
        }

        CoverJourney journey() => tester
            .widget<TravellingCover>(find.byType(TravellingCover))
            .journey;
        Future<void> travels(double end) async {
          var seen = 0;
          while (journey().progress.value != end) {
            expect(under(tester), isTrue);
            expect(hidden(tester), isTrue);
            if (seen > 0) expect(journey().flying, isTrue);
            seen++;
            await tester.pump(const Duration(milliseconds: 16));
            if (find.byType(TravellingCover).evaluate().isEmpty) break;
          }
          expect(seen, greaterThan(15));
        }

        await travels(1);
        await tester.pumpAndSettle();
        expect(find.byType(AlbumPage), findsOneWidget);
        expect(under(tester), isFalse, reason: 'at rest nothing is under it');

        branchNavigatorKeys[0].currentState!.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        await travels(0);
        await tester.pumpAndSettle();
        expect(find.byType(AlbumPage), findsNothing);
        expect(h.container.read(globalSearchProvider).open, isTrue);
        expect(tester.getRect(cover.first), from);
        expect(cover.first.hitTestable(), findsOneWidget);
        expect(hidden(tester), isFalse);
        await unmount(tester);
      },
    );

    testWidgets('after another search goes back to the page before', (
      tester,
    ) async {
      final h = await open(tester);
      await tester.tap(cover.first);
      await tester.pumpAndSettle();
      final search = h.container.read(globalSearchProvider.notifier)..open();
      await tester.pumpAndSettle();
      search.close();
      await tester.pumpAndSettle();
      expect(find.byType(AlbumPage).hitTestable(), findsOneWidget);
      unawaited(branchNavigatorKeys[0].currentState!.maybePop());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('page 0'), findsOneWidget);
      await tester.pumpAndSettle();
      await unmount(tester);
    });
  });

  testWidgets('the search stands alone over the places, and back right '
      'of it only while a page is open', (tester) async {
    final h = await _pump(tester);
    expect(_canGoBack(tester), isFalse);
    Finder alone(Finder of) =>
        find.ancestor(of: of, matching: find.byType(DockAlone));
    Finder ground(String name) =>
        find.ancestor(of: _row(name), matching: find.byType(DockGround));
    final search = tester.getRect(alone(_row('Search')));
    expect(ground('Search'), findsNothing);
    final places = tester.getRect(ground('Home'));
    expect(search.height, DockPill.height);
    expect((search.left, search.right), (places.left, places.right));
    expect(places.top - search.bottom, 12);

    await tester.tap(_row('Dinner'));
    await tester.pumpAndSettle();
    final beside = tester.getRect(alone(_row('Search')));
    final back = tester.getRect(alone(_back));
    expect(back.size, const Size.square(DockPill.height));
    expect(back.top, beside.top);
    expect(back.left - beside.right, DockPill.ring);
    expect((beside.left, back.right), (search.left, search.right));

    await tester.tap(_back);
    await tester.pumpAndSettle();
    expect(_canGoBack(tester), isFalse);
    expect(tester.getRect(alone(_row('Search'))), search);

    // The search alone is no page: its own button closes it. The field takes
    // the place it opens from.
    h.container.read(globalSearchProvider.notifier).open();
    await tester.pumpAndSettle();
    expect(_canGoBack(tester), isFalse);
    expect(
      tester.getRect(
        find.descendant(
          of: find.byType(Sidebar),
          matching: find.byType(SearchField),
        ),
      ),
      search,
    );
    await unmount(tester);
  });

  testWidgets("the places stand in the order of a phone's, folded too", (
    tester,
  ) async {
    await _pump(tester);
    const names = ['Home', 'Library', 'Downloads', 'Friends'];
    void inOrder(Finder Function(String name) of) {
      final tops = [for (final n in names) tester.getRect(of(n)).top];
      expect(tops, [...tops]..sort());
      expect(tops.toSet(), hasLength(names.length));
    }

    inOrder(_row);
    await tester.drag(
      find.byKey(const ValueKey('sidebar edge')),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();
    inOrder(
      (name) => find.descendant(
        of: find.byType(SidebarRail),
        matching: find.byWidgetPredicate(
          (w) => w is DockPlace && w.name == name,
        ),
      ),
    );
    await unmount(tester);
  });

  testWidgets('folded, the search and back stand alone over the pill', (
    tester,
  ) async {
    final h = await _pump(tester);
    await tester.tap(_row('Dinner'));
    await tester.drag(
      find.byKey(const ValueKey('sidebar edge')),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();
    final rail = find.byType(SidebarRail);
    Finder place(String name) => find.descendant(
      of: rail,
      matching: find.byWidgetPredicate((w) => w is DockPlace && w.name == name),
    );
    Finder pill(String name) =>
        find.ancestor(of: place(name), matching: find.byType(DockPill));
    // Alone, each is one circle as wide as the pill, with no pill round it.
    Finder alone(String name) => find.descendant(
      of: rail,
      matching: find.byWidgetPredicate((w) => w is DockAlone && w.name == name),
    );
    final (back, search) = (alone('Back'), alone('Search'));
    for (final one in [back, search]) {
      expect(tester.getSize(one), const Size.square(DockPill.height));
      expect(
        find.ancestor(of: one, matching: find.byType(DockGround)),
        findsNothing,
      );
      expect(tester.getCenter(one).dx, tester.getCenter(pill('Home')).dx);
    }
    expect(tester.getRect(search).top - tester.getRect(back).bottom, 12);
    expect(
      tester.getRect(pill('Home')).top - tester.getRect(search).bottom,
      12,
    );

    await tester.tap(search);
    await tester.pumpAndSettle();
    expect(h.container.read(globalSearchProvider).open, isTrue);
    expect(tester.widget<DockAlone>(search).selected, isTrue);
    await unmount(tester);
  });

  group('a song dropped on a playlist', () {
    Future<void> drop(
      WidgetTester tester,
      _Library library, {
      PointerDeviceKind by = PointerDeviceKind.mouse,
    }) async {
      await _pump(tester, library: library, page: _songs);
      final drag = await tester.startGesture(
        tester.getCenter(find.text('T')),
        kind: by,
      );
      await drag.moveBy(const Offset(-40, 0));
      await tester.pump();
      await drag.moveTo(tester.getCenter(_row('Running')));
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
    }

    testWidgets('is added to it', (tester) async {
      final library = _Library(true);
      await drop(tester, library);
      expect(library.added.single.$1, 'p2');
      expect(library.added.single.$2, ['t1']);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    });

    testWidgets('stays where it is under a finger, which swipes it', (
      tester,
    ) async {
      final library = _Library(true);
      await drop(tester, library, by: PointerDeviceKind.touch);
      expect(library.added, isEmpty);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    });

    testWidgets('that refuses says so', (tester) async {
      await drop(tester, _Library(true)..refuse = true);
      expect(find.text('Nothing was added to the playlist'), findsOneWidget);
    });

    testWidgets('is not taken where playlists cannot be changed', (
      tester,
    ) async {
      final library = _Library(false);
      await drop(tester, library);
      expect(library.added, isEmpty);
    });
  });

  testWidgets('what the picked songs can do is at the foot of the page, and on '
      'a phone in the place of the dock', (tester) async {
    final h = await _pump(tester, page: const _Songs());
    List<String> picked() => [
      for (final t in h.container.read(trackSelectionProvider).tracks) t.id,
    ];
    final bar = find.descendant(
      of: find.byType(SelectionBar),
      matching: find.byTooltip('Clear selection'),
    );
    Future<void> all() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    double room() =>
        MediaQuery.paddingOf(tester.element(find.byType(_Songs))).bottom;

    expect(bar, findsNothing);
    expect(room(), 0);
    await all();
    expect(picked(), ['0', '1', '2']);
    final page = tester.getRect(find.byType(_Songs));
    expect(page.bottom - tester.getRect(bar).bottom, 16 + DockPill.ring);
    expect(room(), SelectionBar.room);

    // In a field it is the text's.
    h.container.read(trackSelectionProvider.notifier).clear();
    await tester.tap(find.byType(TextField).first);
    await all();
    expect(picked(), isEmpty);
    FocusManager.instance.primaryFocus!.unfocus();

    setWindow(tester, const Size(390, 844));
    await tester.pumpAndSettle();
    final sections = tester.getRect(find.byType(PhoneDock));
    h.container.read(trackSelectionProvider.notifier).toggle(_song, 0);
    await tester.pumpAndSettle();
    expect(find.text('1 song'), findsOneWidget);
    expect(tester.getRect(bar).top, sections.top + DockPill.ring);
    expect(tester.getRect(bar).left, sections.left + DockPill.ring);
    await tester.tapAt(sections.center + const Offset(-60, 0));
    await tester.pumpAndSettle();
    expect(find.byType(_Songs), findsOneWidget);
    h.container.read(trackSelectionProvider.notifier).toggle(_song, 0);
    h.container.read(trackSelectionProvider.notifier).toggle(_song, 0);

    // The system's back lets them go, and does not leave the app.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(picked(), isEmpty);
    expect(bar, findsNothing);
    await unmount(tester);
  });

  testWidgets('back lets go of what is picked before it goes back', (
    tester,
  ) async {
    final h = await _pump(tester);
    await tester.tap(_row('Dinner'));
    await tester.pumpAndSettle();
    h.container
        .read(trackSelectionProvider.notifier)
        .toggle(
          const MediaEntity(id: 't1', name: 'T', type: MediaItemType.song),
          0,
        );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(h.container.read(trackSelectionProvider).isEmpty, isTrue);
    expect(_pages(tester), ['p1']);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_pages(tester), isEmpty);
  });

  testWidgets("a listening friend's new name shows at once", (tester) async {
    final friend = Friend(publicKey: Uint8List(32), name: 'Marco');
    FriendsState state(Friend f) => FriendsState(
      loaded: true,
      settings: friendsOn,
      data: FriendData(friends: [f]),
      online: {
        f.id: const FriendStatus(
          name: '',
          nowPlaying: FriendNowPlaying(title: 'Song'),
        ),
      },
    );
    final friends = FakeFriends(state(friend));
    await _pump(tester, friends: friends);
    expect(_row('M'), findsOneWidget);
    friends.value = state(friend.copyWith(name: 'Giulia'));
    await tester.pumpAndSettle();
    expect(_row('M'), findsNothing);
    expect(_row('G'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('folded, the friends show one who is listening', (tester) async {
    final friends = [
      for (final (i, name) in ['Marco', 'Giulia'].indexed)
        Friend(publicKey: Uint8List(32)..[0] = i, name: name),
    ];
    const listening = FriendStatus(
      name: '',
      nowPlaying: FriendNowPlaying(title: 'Song'),
    );
    final fake = FakeFriends(
      FriendsState(
        loaded: true,
        settings: friendsOn,
        data: FriendData(friends: friends),
        online: {for (final f in friends) f.id: listening},
      ),
    );
    await _pump(tester, friends: fake);
    await tester.drag(
      find.byKey(const ValueKey('sidebar edge')),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();
    final rail = find.byType(SidebarRail);
    expect(find.descendant(of: rail, matching: find.text('M')), findsOneWidget);
    expect(find.descendant(of: rail, matching: find.text('G')), findsNothing);
    fake.value = fake.initial.copyWith(online: const {});
    await tester.pumpAndSettle();
    expect(find.descendant(of: rail, matching: find.text('M')), findsNothing);
    await unmount(tester);
  });

  testWidgets('the Library is a place to go, its sections ways into it', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(_row('Library'));
    await tester.pumpAndSettle();
    expect(find.text('page 1'), findsOneWidget);
    expect(_marked(tester), ['Albums']);
    await tester.tap(_row('Songs'));
    await tester.pumpAndSettle();
    expect(_marked(tester), ['Songs']);
    // The section in sight is the one thing filled like the page's own.
    final t = FlumaelTokens.of(tester.element(_row('Songs')));
    Color? ink(String name) => tester.widget<Text>(_row(name)).style?.color;
    expect(ink('Songs'), t.onPrimary);
    expect(ink('Albums'), isNot(t.onPrimary));
    expect(ink('Library'), isNot(t.onPrimary));
    // The favourite songs are pinned from the start, the first of them.
    expect(
      tester.getTopLeft(_row('Favourite songs')).dy,
      lessThan(tester.getTopLeft(_row('Dinner')).dy),
    );
    await tester.tap(_row('Favourite songs'));
    await tester.pumpAndSettle();
    expect(_marked(tester), ['Favourite songs']);
    expect(find.byType(FavouriteSongsPage), findsOneWidget);
    await tester.tap(_row('Library'));
    await tester.pumpAndSettle();
    expect(_marked(tester), ['Songs']);
    await unmount(tester);
  });

  testWidgets('the favourite songs opened from elsewhere mark their own row', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(_row('Library'));
    await tester.pumpAndSettle();
    const page = FavouriteSongsPage();
    unawaited(
      branchNavigatorKeys[1].currentState!.push(
        FlumaelPageRoute<void>.page(
          page,
          settings: const RouteSettings(arguments: page),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_marked(tester), ['Favourite songs']);
    await unmount(tester);
  });

  testWidgets('its sections fold away, and stay so', (tester) async {
    final h = await _pump(tester);
    await tester.tap(_row('Songs'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hide sections'));
    await tester.pumpAndSettle();
    expect(_row('Songs'), findsNothing);
    expect(_row('Dinner'), findsOneWidget);
    // The arrow is no way into the Library.
    expect(_marked(tester), ['Library']);
    expect(
      h.container
          .read(sharedPreferencesProvider)
          .getBool('sidebar_library_open'),
      isFalse,
    );
    await tester.tap(find.byTooltip('Show sections'));
    await tester.pumpAndSettle();
    expect(_row('Songs'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('the foot is the profile', (tester) async {
    await _pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(Sidebar),
        matching: find.byType(MyAvatar),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('page 6'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('at the foot one pill goes from the profile to the settings and '
      'back, pressed or dragged', (tester) async {
    await _pump(tester);
    final track = find.descendant(
      of: find.byType(Sidebar),
      matching: find.byType(DockTrack),
    );
    Finder place(bool settings) => find
        .descendant(of: track, matching: find.byType(DockPlace))
        .at(settings ? 1 : 0);
    final t = FlumaelTokens.of(tester.element(track));
    Rect? pill() {
      final fills = find.descendant(
        of: track,
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).color == t.primary,
        ),
      );
      return fills.evaluate().isEmpty ? null : tester.getRect(fills);
    }

    Iterable<Color?> inks() => tester
        .widgetList<Text>(
          find.descendant(of: place(false), matching: find.byType(Text)),
        )
        // The name, not the letter in the picture.
        .where((text) => text.data!.length > 1)
        .map((text) => text.style!.color);
    expect(pill(), isNull);
    await tester.tap(place(false));
    await tester.pumpAndSettle();
    expect(find.text('page 6'), findsOneWidget);
    expect(pill(), tester.getRect(place(false)));
    expect(inks(), {t.onPrimary});
    final ground = tester.getRect(track);

    // It slides, never out of the dock, over the name that takes its ink.
    await tester.tap(place(true));
    var before = pill()!;
    var steps = 0;
    var parted = false;
    do {
      await tester.pump(const Duration(milliseconds: 16));
      final now = pill()!;
      if (now.left > before.left + 0.5) steps++;
      expect(now.left, greaterThanOrEqualTo(before.left - 0.01));
      expect(now.right, lessThanOrEqualTo(ground.right - DockPill.ring + 0.01));
      parted |= inks().toSet().length == 2;
      before = now;
    } while (tester.hasRunningAnimations);
    expect(steps, greaterThan(4));
    expect(parted, isTrue);
    expect(before, tester.getRect(place(true)));
    expect(before.size, const Size.square(DockPill.place));
    expect(inks(), {t.onSurface});

    await tester.dragFrom(
      before.center,
      const Offset(-160, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.text('page 6'), findsOneWidget);
    expect(pill(), tester.getRect(place(false)));

    // Another section takes it away.
    await tester.tap(_row('Home'));
    await tester.pumpAndSettle();
    expect(pill(), isNull);
    await unmount(tester);
  });

  group('the sections have one pill', () {
    DockLinesState dock(WidgetTester tester) =>
        tester.state(find.byType(DockLines));
    // On the screen, as the lines are.
    Rect? pill(WidgetTester tester) =>
        dock(tester).pill?.shift(tester.getTopLeft(find.byType(DockLines)));
    Finder line(String name) =>
        find.ancestor(of: _row(name), matching: find.byType(DockPlace)).first;
    Matcher on(WidgetTester tester, String name) => within<Rect>(
      distance: 0.01,
      from: tester.getRect(line(name)),
      distanceFunction: (a, b) => [
        (a.left - b.left).abs(),
        (a.top - b.top).abs(),
        (a.right - b.right).abs(),
        (a.bottom - b.bottom).abs(),
      ].reduce((a, b) => a > b ? a : b),
    );
    Set<Color?> inks(WidgetTester tester, String name) => {
      for (final text in tester.widgetList<Text>(
        find.descendant(of: line(name), matching: find.text(name)),
      ))
        text.style!.color,
    };
    final arrow = find.byWidgetPredicate(
      (w) =>
          w is FlumaelIconButton &&
          (w.tooltip == 'Hide sections' || w.tooltip == 'Show sections'),
    );

    testWidgets('that slides from any to any, never past its end', (
      tester,
    ) async {
      await _pump(tester);
      final t = FlumaelTokens.of(tester.element(find.byType(DockLines)));
      expect(pill(tester), on(tester, 'Home'));
      for (final (name, passed) in [
        ('Friends', 'Songs'),
        ('Artists', 'Downloads'),
        ('Playlists', 'Songs'),
        ('Home', 'Library'),
      ]) {
        final way = tester.getCenter(line(name)).dy - pill(tester)!.center.dy;
        await tester.tap(line(name));
        var before = pill(tester)!;
        var steps = 0;
        var parted = false;
        do {
          await tester.pump(const Duration(milliseconds: 16));
          final now = pill(tester)!;
          expect((now.top - before.top) * way.sign, greaterThan(-0.01));
          expect((now.bottom - before.bottom) * way.sign, greaterThan(-0.01));
          if ((now.center.dy - before.center.dy).abs() > 0.5) steps++;
          parted |= inks(tester, passed).length == 2;
          before = now;
        } while (tester.hasRunningAnimations);
        expect(steps, greaterThan(4), reason: name);
        expect(parted, isTrue, reason: 'over $passed');
        expect(pill(tester), on(tester, name));
        expect(inks(tester, name), {t.onPrimary});
        expect(_marked(tester), [name]);
      }
      await unmount(tester);
    });

    testWidgets('dragged, it opens the one it is let go on', (tester) async {
      await _pump(tester);
      for (final name in ['Songs', 'Friends', 'Albums', 'Home']) {
        final from = pill(tester)!.center;
        await tester.dragFrom(
          from,
          Offset(0, tester.getCenter(line(name)).dy - from.dy),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        expect(_marked(tester), [name]);
        expect(pill(tester), on(tester, name));
      }
      await unmount(tester);
    });

    testWidgets('that goes in with the Library\'s own, and out again', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(line('Songs'));
      await tester.pumpAndSettle();
      await tester.tap(arrow);
      final top = tester.getRect(line('Library'));
      var before = pill(tester)!;
      do {
        await tester.pump(const Duration(milliseconds: 16));
        final now = pill(tester)!;
        expect(now.top, lessThanOrEqualTo(before.top + 0.01));
        expect(now.top, greaterThanOrEqualTo(top.top - 0.01));
        before = now;
      } while (tester.hasRunningAnimations);
      expect(pill(tester), on(tester, 'Library'));
      expect(_marked(tester), ['Library']);

      await tester.tap(arrow);
      do {
        await tester.pump(const Duration(milliseconds: 16));
        // Never over what is under the part that opens.
        expect(
          pill(tester)!.bottom,
          lessThanOrEqualTo(tester.getRect(line('Downloads')).top),
        );
      } while (tester.hasRunningAnimations);
      expect(pill(tester), on(tester, 'Songs'));

      // A line under them stays the chosen one as they fold.
      await tester.tap(line('Friends'));
      await tester.pumpAndSettle();
      await tester.tap(arrow);
      do {
        await tester.pump(const Duration(milliseconds: 16));
        expect(pill(tester), on(tester, 'Friends'));
      } while (tester.hasRunningAnimations);
      expect(pill(tester), on(tester, 'Friends'));
      await unmount(tester);
    });

    testWidgets('a step of it builds only what it passes over', (tester) async {
      await _pump(tester);
      await tester.tap(line('Friends'));
      await tester.pump();
      final built = <String, int>{};
      debugOnRebuildDirtyWidget = (e, _) {
        final id = e.widget is DockLine ? '${(e.widget as DockLine).id}' : null;
        if (id != null) built[id] = (built[id] ?? 0) + 1;
      };
      addTearDown(() => debugOnRebuildDirtyWidget = null);
      var frames = 0;
      while (tester.hasRunningAnimations) {
        await tester.pump(const Duration(milliseconds: 16));
        frames++;
      }
      debugOnRebuildDirtyWidget = null;
      expect(frames, greaterThan(20));
      // It comes over it, covers it and goes: never once a frame.
      for (final MapEntry(:key, :value) in built.entries) {
        expect(value, lessThanOrEqualTo(5), reason: key);
      }
      expect(built, isNotEmpty);
      await unmount(tester);
    });

    testWidgets('under reduce motion it goes nowhere', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(tester);
      await tester.tap(line('Friends'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(pill(tester), on(tester, 'Friends'));
      await tester.pumpAndSettle();
      expect(pill(tester), on(tester, 'Friends'));
      await tester.tap(arrow);
      await tester.pumpAndSettle();
      expect(pill(tester), on(tester, 'Friends'));
      await unmount(tester);
    });
  });

  testWidgets('with large text the foot is tall enough for its name', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester);
    expect(tester.takeException(), isNull);
    final place = find
        .descendant(
          of: find.descendant(
            of: find.byType(Sidebar),
            matching: find.byType(DockTrack),
          ),
          matching: find.byType(DockPlace),
        )
        .first;
    final name = find.descendant(
      of: place,
      matching: find.byWidgetPredicate((w) => w is Text && w.data!.length > 1),
    );
    expect(
      tester.getSize(name).height,
      lessThanOrEqualTo(tester.getSize(place).height),
    );
    await unmount(tester);
  });

  testWidgets('its places are as tall as a dock\'s, the names on one line', (
    tester,
  ) async {
    await _pump(tester);
    final rows = ['Home', 'Friends', 'Library', 'Downloads'];
    for (final name in rows) {
      final place = find.ancestor(
        of: _row(name),
        matching: find.byType(DockPlace),
      );
      expect(tester.getSize(place).height, DockPill.place, reason: name);
      expect(tester.getTopLeft(_row(name)).dx, 12 + 52, reason: name);
    }
    final foot = find.ancestor(
      of: find.descendant(
        of: find.byType(Sidebar),
        matching: find.byType(MyAvatar),
      ),
      matching: find.byType(DockGround),
    );
    expect(tester.getSize(foot).height, DockPill.height);
    await unmount(tester);
  });

  testWidgets('folded, the chosen place is long and the covers stay still', (
    tester,
  ) async {
    await _pump(tester);
    await tester.drag(
      find.byKey(const ValueKey('sidebar edge')),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();
    final rail = find.byType(SidebarRail);
    Finder place(String name) => find.descendant(
      of: rail,
      matching: find.byWidgetPredicate((w) => w is DockPlace && w.name == name),
    );
    Finder cover() =>
        find.descendant(of: rail, matching: find.byType(CommonImage)).first;
    final before = tester.getTopLeft(cover());
    expect(tester.getSize(place('Home')).height, DockPill.place + 28);
    expect(
      tester.getSize(place('Downloads')),
      const Size.square(DockPill.place),
    );

    await tester.tap(place('Settings'));
    await tester.pumpAndSettle();
    expect(tester.getSize(place('Settings')).height, DockPill.place + 28);
    expect(tester.getSize(place('Home')), const Size.square(DockPill.place));
    expect(tester.getTopLeft(cover()), before);
    await unmount(tester);
  });

  testWidgets('only what is pinned stands there, in its own order', (
    tester,
  ) async {
    await _pump(tester, pins: [_playlists[2], _album]);
    expect(_row('Pinned'), findsOneWidget);
    expect(_names(tester), ['Night', 'Blue Hour']);
    // An album opens its page, and marks its own row.
    await tester.tap(_row('Blue Hour'));
    await tester.pumpAndSettle();
    expect(find.byType(AlbumPage), findsOneWidget);
    expect(_marked(tester), ['Blue Hour']);
    await unmount(tester);
  });

  testWidgets('Playlists is the last way into the Library', (tester) async {
    await _pump(tester, pins: const []);
    final tops = [
      for (final n in ['Albums', 'Artists', 'Songs', 'Genres', 'Playlists'])
        tester.getTopLeft(_row(n)).dy,
    ];
    expect(tops, [...tops]..sort());
    await tester.tap(_row('Playlists'));
    await tester.pumpAndSettle();
    expect(find.text('page 1'), findsOneWidget);
    expect(_marked(tester), ['Playlists']);
    // A playlist that is not pinned is one of them.
    openEntity(tester.element(find.text('page 1')), _playlists[0]);
    await tester.pumpAndSettle();
    expect(_marked(tester), ['Playlists']);
    await unmount(tester);
  });

  testWidgets('with nothing pinned one line says how', (tester) async {
    final h = await _pump(tester, pins: const []);
    final l10n = AppLocalizations.of(tester.element(find.byType(Sidebar)));
    expect(_row(l10n.pinnedEmpty), findsOneWidget);
    await h.container.read(pinsProvider.notifier).pin(_album);
    await tester.pumpAndSettle();
    expect(_row(l10n.pinnedEmpty), findsNothing);
    expect(_names(tester), ['Blue Hour']);
    await unmount(tester);
  });

  testWidgets('a cover is dragged there, to the place it is let go at', (
    tester,
  ) async {
    final h = await _pump(
      tester,
      pins: _playlists,
      page: const Center(
        child: SizedBox(width: 160, child: CoverCard(entity: _album)),
      ),
    );
    var drag = await _hold(
      tester,
      find.byType(CoverCard),
      _row('Running'),
      by: -8,
    );
    expect(_line, findsOneWidget);
    // Nothing moves under it.
    expect(_names(tester), ['Dinner', 'Running', 'Night']);
    await drag.up();
    await tester.pumpAndSettle();
    expect(_pins(h), ['p1', 'a1', 'p2', 'p3']);

    // Below them all it is the last.
    drag = await _hold(tester, find.byType(CoverCard), _row('Night'), by: 40);
    await drag.up();
    await tester.pumpAndSettle();
    expect(_pins(h), ['p1', 'p2', 'p3', 'a1']);

    // Over the sections it is not pinned.
    drag = await _hold(tester, find.byType(CoverCard), _row('Home'));
    await drag.up();
    await tester.pumpAndSettle();
    expect(_pins(h), ['p1', 'p2', 'p3', 'a1']);
    await unmount(tester);
  });

  testWidgets('dragged onto the empty list it is the first', (tester) async {
    final h = await _pump(
      tester,
      pins: const [],
      page: const Center(
        child: SizedBox(width: 160, child: CoverCard(entity: _album)),
      ),
    );
    final l10n = AppLocalizations.of(tester.element(find.byType(Sidebar)));
    final drag = await _hold(
      tester,
      find.byType(CoverCard),
      _row(l10n.pinnedEmpty),
    );
    await drag.up();
    await tester.pumpAndSettle();
    expect(_pins(h), ['a1']);
    await unmount(tester);
  });

  testWidgets('dragged, a pinned one changes place, and it is kept', (
    tester,
  ) async {
    final h = await _pump(tester, pins: _playlists);
    final drag = await _hold(tester, _row('Night'), _row('Dinner'), by: -8);
    expect(
      tester.getRect(_line).bottom,
      tester.getTopLeft(find.byType(PinDrag).first).dy + 1,
    );
    await drag.up();
    await tester.pumpAndSettle();
    expect(_names(tester), ['Night', 'Dinner', 'Running']);
    expect(find.byType(PlaylistPage), findsNothing, reason: 'no press');
    final kept = await PinStore(
      h.container.read(localMusicDatabaseProvider),
      's',
    ).load();
    expect(kept.map((p) => p.id).toList(), ['p3', 'p1', 'p2']);
    await unmount(tester);
  });

  testWidgets('a menu moves and unpins, folded too', (tester) async {
    final h = await _pump(tester, pins: _playlists);
    Future<void> choose(Finder of, String what) async {
      await tester.tap(of, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text(what));
      await tester.pumpAndSettle();
    }

    await choose(_row('Running'), 'Move up');
    expect(_pins(h), ['p2', 'p1', 'p3']);
    await choose(_row('Running'), 'Move down');
    expect(_pins(h), ['p1', 'p2', 'p3']);
    await choose(_row('Running'), 'Move down');
    expect(_pins(h), ['p1', 'p3', 'p2']);
    await tester.tap(_row('Dinner'), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(find.text('Move up'), findsNothing, reason: 'the first already');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    await _fold(tester);
    await choose(
      find.descendant(
        of: find.byType(SidebarRail),
        matching: find.byWidgetPredicate(
          (w) => w is PinDrag && w.item.id == 'p1',
        ),
      ),
      'Unpin',
    );
    expect(_pins(h), ['p3', 'p2']);
    await unmount(tester);
  });

  testWidgets('a screen reader moves them with actions', (tester) async {
    final handle = tester.ensureSemantics();
    final h = await _pump(tester, pins: _playlists);
    final node = tester.getSemantics(_row('Running'));
    final id = CustomSemanticsAction.getIdentifier(
      const CustomSemanticsAction(label: 'Move up'),
    );
    expect(node.getSemanticsData().customSemanticsActionIds, contains(id));
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.customAction,
        nodeId: node.id,
        viewId: tester.view.viewId,
        arguments: id,
      ),
    );
    await tester.pumpAndSettle();
    expect(_pins(h), ['p2', 'p1', 'p3']);
    handle.dispose();
    await unmount(tester);
  });

  for (final folded in [false, true]) {
    testWidgets('while songs are dragged the other playlists come under the '
        'pinned, which stay still${folded ? ', folded too' : ''}', (
      tester,
    ) async {
      final library = _Library(true)
        ..listed = [
          ..._playlists,
          const MediaEntity(
            id: 'smart',
            name: 'Smart',
            type: MediaItemType.playlist,
            smart: true,
          ),
        ];
      await _pump(
        tester,
        library: library,
        page: _songs,
        pins: [_album, _playlists[1]],
      );
      if (folded) await _fold(tester);
      Finder pin(String id) => find.descendant(
        of: find.byType(SidebarPins),
        matching: find.byWidgetPredicate(
          (w) => w is PinDrag && w.item.id == id,
        ),
      );
      final before = [tester.getRect(pin('a1')), tester.getRect(pin('p2'))];
      final drag = await _hold(tester, find.text('T'), pin('p2'));
      expect(_names(tester), [
        'Blue Hour', 'Running', 'Favourite songs', 'Dinner', 'Night', //
      ]);
      expect([tester.getRect(pin('a1')), tester.getRect(pin('p2'))], before);
      await drag.moveTo(tester.getCenter(pin('p3')));
      await tester.pump();
      await drag.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(pin('p3'), findsOneWidget, reason: 'it is seen to land');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(library.added.single.$1, 'p3');
      expect(library.added.single.$2, ['t1']);
      expect(_names(tester), ['Blue Hour', 'Running']);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      await unmount(tester);
    });
  }

  testWidgets('held near the end the rest of the list comes', (tester) async {
    final library = _Library(true);
    await _pump(
      tester,
      library: library,
      page: _songs,
      pins: [
        for (var i = 0; i < 20; i++)
          MediaEntity(id: 'b$i', name: 'B$i', type: MediaItemType.album),
      ],
    );
    final list = tester.getRect(find.byType(SidebarPins));
    final drag = await _hold(tester, find.text('T'), _row('B0'));
    await drag.moveTo(list.bottomCenter - const Offset(0, 10));
    for (var i = 0; i < 250; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_row('Night').hitTestable(), findsOneWidget);
    // It scrolled under a pointer that did not move.
    await drag.up();
    await tester.pumpAndSettle();
    expect(library.added.single.$1, 'p3');
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await unmount(tester);
  });

  testWidgets('an album takes no songs', (tester) async {
    final library = _Library(true);
    await _pump(tester, library: library, page: _songs, pins: const [_album]);
    final drag = await _hold(tester, find.text('T'), _row('Blue Hour'));
    await drag.up();
    await tester.pumpAndSettle();
    expect(library.added, isEmpty);
    expect(_names(tester), ['Blue Hour']);
    await unmount(tester);
  });

  group('the cover of a pinned one', () {
    CoverJourney journey(WidgetTester tester) => tester
        .widget<TravellingCover>(
          find.byType(TravellingCover, skipOffstage: false),
        )
        .journey;
    RenderCoverSource pinned(WidgetTester tester, Type bar) =>
        tester.renderObject(
          find.descendant(
            of: find.byType(bar),
            matching: find.byType(CommonImage),
          ),
        );

    /// Goes with the page from [bar] and back, over the window.
    Future<void> travels(WidgetTester tester, Type bar, Finder press) async {
      await tester.tap(press);
      await tester.pump();
      // The Library is built by going to it, and its page after.
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final there = journey(tester);
      expect(there.outside, isTrue);
      var seen = 0;
      while (there.progress.value < 1) {
        expect(there.flying, isTrue);
        // The one in the sidebar stays, and the page's waits for its copy.
        expect(pinned(tester, bar).hidden, isFalse);
        seen++;
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(seen, greaterThan(20));
      // Over the panes, which would cut it at their edge.
      expect(
        find.ancestor(
          of: find.byType(TravellingCover),
          matching: find.byType(AppNavigation),
        ),
        findsNothing,
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(there.flying, isTrue, reason: 'back');
      await tester.pumpAndSettle();
      expect(find.byType(TravellingCover, skipOffstage: false), findsNothing);
      expect(find.text('page 0'), findsOneWidget);
    }

    testWidgets('goes with its page, and back', (tester) async {
      await _pump(tester, pins: const [_album]);
      await travels(tester, Sidebar, _row('Blue Hour'));
      await unmount(tester);
    });

    testWidgets('and so does the heart of the favourite songs', (tester) async {
      await _pump(tester, pins: const [_favourites]);
      await travels(tester, Sidebar, _row('Favourite songs'));
      await unmount(tester);
    });

    testWidgets('from the folded sidebar too', (tester) async {
      await _pump(tester, pins: const [_album]);
      await _fold(tester);
      await travels(
        tester,
        SidebarRail,
        find.descendant(
          of: find.byType(SidebarRail),
          matching: find.byType(CommonImage),
        ),
      );
      await unmount(tester);
    });

    testWidgets('from one to the next only the last one is on its way', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(_row('Dinner'));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(_row('Running'));
      await tester.pumpAndSettle();
      expect(_pages(tester), ['p2']);
      expect(find.byType(TravellingCover, skipOffstage: false), findsOneWidget);
      await tester.tap(_back);
      await tester.pumpAndSettle();
      expect(find.byType(TravellingCover, skipOffstage: false), findsNothing);
      await unmount(tester);
    });

    testWidgets('with the sidebar folded meanwhile the page leaves alone', (
      tester,
    ) async {
      await _pump(tester, pins: const [_album]);
      await tester.tap(_row('Blue Hour'));
      await tester.pumpAndSettle();
      final there = journey(tester);
      await _fold(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(there.flying, isFalse);
      await tester.pumpAndSettle();
      expect(find.text('page 0'), findsOneWidget);
      await unmount(tester);
    });
  });

  testWidgets('folded, the Library pressed again opens no menu', (
    tester,
  ) async {
    await _pump(tester);
    await _fold(tester);
    final place = find.descendant(
      of: find.byType(SidebarRail),
      matching: find.byWidgetPredicate(
        (w) => w is DockPlace && w.name == 'Library',
      ),
    );
    for (var i = 0; i < 2; i++) {
      await tester.tap(place);
      await tester.pumpAndSettle();
      expect(find.text('page 1'), findsOneWidget);
      expect(find.text('Playlists'), findsNothing);
    }
    await unmount(tester);
  });
}
