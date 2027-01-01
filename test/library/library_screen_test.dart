// The Library's sections: what a link asks the server for, the count of the
// whole library, the filters and the order, and its empty and failed lists.
import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/section_tabs.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/views/library/library_screen.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flumael/views/library/providers/library_filters.dart';
import 'package:flumael/views/library/providers/library_place.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flumael/views/library/widgets/list_controls.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/real_fonts.dart';
import 'library_harness.dart';

class _Service extends NullMusicService {
  int total = 120;
  bool fail = false;

  /// While set, a page waits for it: the one last set when it was asked.
  Completer<void>? gate;
  final calls = <String>[];

  @override
  ServiceCapabilities get capabilities =>
      ServiceCapabilities(favourites: favourites);

  /// Without them there is no playlist of the favourite songs either.
  bool favourites = true;

  List<MediaEntity> _page(
    MediaItemType type,
    int start,
    int limit,
    SortField? by,
    bool descending,
    bool favourites,
    PlayedFilter played,
  ) {
    calls.add(
      '${type.name} $start ${by?.name}${descending ? ' desc' : ''}'
      '${favourites ? ' favourites' : ''}'
      '${played == PlayedFilter.any ? '' : ' ${played.name}'}',
    );
    if (fail) throw Exception('raw words');
    final n = favourites ? total.clamp(0, 2) : total;
    return [
      for (var i = start; i < start + limit && i < n; i++)
        MediaEntity(
          id: '${type.name}$i',
          name: '${type.name} $i',
          type: type,
          isFavorite: favourites,
        ),
    ];
  }

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async {
    final wait = gate;
    final page = _page(
      MediaItemType.album,
      startIndex,
      limit,
      sortBy,
      descending,
      isFavorite,
      played,
    );
    await wait?.future;
    return page;
  }

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async => _page(
    MediaItemType.song,
    startIndex,
    limit,
    sortBy,
    descending,
    isFavorite,
    played,
  );

  @override
  Future<int> getAlbumsCount() async => total;

  @override
  Future<int> getSongsCount() async => total;
}

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    await loadRealFonts();
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets('a link opens its section in its order with its filter', (
    tester,
  ) async {
    final service = _Service();
    await pumpLibrary(
      tester,
      const LibraryScreen(
        link: LibraryLink(
          tab: 'songs',
          sort: 'dateAdded',
          order: 'desc',
          filter: 'unplayed',
        ),
      ),
      service: service,
    );
    expect(service.calls.last, 'song 0 dateAdded desc unplayed');
    expect(find.text('song 0'), findsOneWidget);
  });

  testWidgets('without a link, the section used last, remembered on a tap', (
    tester,
  ) async {
    await pumpLibrary(
      tester,
      const LibraryScreen(),
      service: _Service(),
      prefs: {LibraryTab.prefsKey: 'songs'},
    );
    expect(find.text('song 0'), findsOneWidget);
    await tester.tap(find.text(l10n.commonAlbums));
    await settle(tester);
    expect(find.text('album 0'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(LibraryTab.prefsKey), 'albums');
  });

  testWidgets('the count is the whole library, not the pages read', (
    tester,
  ) async {
    final service = _Service();
    final rig = await pumpLibrary(
      tester,
      const LibraryScreen(link: LibraryLink(tab: 'albums')),
      service: service,
    );
    expect(service.calls, ['album 0 name']);
    expect(find.text(l10n.albumCount(120)), findsOneWidget);
    await tester.tap(find.byType(CoverCard).first);
    await tester.pump();
    expect((rig.opened.single as AlbumPage).id, 'album0');
  });

  testWidgets('a filter reads the list again, and counts what is in it', (
    tester,
  ) async {
    final service = _Service();
    await pumpLibrary(
      tester,
      const LibraryScreen(link: LibraryLink(tab: 'albums')),
      service: service,
    );
    Finder favourites() => find.widgetWithText(Pressable, l10n.commonFavorites);
    expect(tester.widget<Pressable>(favourites()).toggled, isFalse);
    await tester.tap(favourites());
    await settle(tester);
    expect(service.calls.last, 'album 0 name favourites');
    expect(find.text(l10n.albumCount(2)), findsOneWidget);
    expect(tester.widget<Pressable>(favourites()).toggled, isTrue);
  });

  testWidgets('an order reads the list again, and the button says it', (
    tester,
  ) async {
    final service = _Service();
    await pumpLibrary(
      tester,
      const LibraryScreen(link: LibraryLink(tab: 'albums')),
      service: service,
    );
    Finder says(String order) => find.descendant(
      of: find.byType(SortButton),
      matching: find.text(order),
    );
    expect(says(l10n.menuSortName), findsOneWidget);
    await tester.tap(find.byType(SortButton));
    await settle(tester);
    await tester.tap(find.text(l10n.commonYear));
    await settle(tester);
    expect(service.calls.last, 'album 0 year desc');
    expect(says(l10n.commonYear), findsOneWidget);
    // On a phone the button is a glyph, which says its order when asked.
    await pumpLibrary(
      tester,
      const LibraryScreen(
        link: LibraryLink(tab: 'albums', sort: 'year'),
      ),
      service: service,
      size: const Size(390, 900),
    );
    expect(says(l10n.commonYear), findsNothing);
    expect(
      find.descendant(of: find.byType(SortButton), matching: find.byType(Icon)),
      findsOneWidget,
    );
    expect(
      find.byTooltip(l10n.menuOrderViewTooltipCurrent(l10n.commonYear)),
      findsOneWidget,
    );
  });

  testWidgets('a song plays the list from itself', (tester) async {
    final rig = await pumpLibrary(
      tester,
      const LibraryScreen(link: LibraryLink(tab: 'songs')),
      service: _Service(),
    );
    await tester.tap(find.text('song 3'));
    await tester.pump();
    expect(rig.plays.single.$1.take(2), ['song0', 'song1']);
    expect(rig.plays.single.$2, 3);
  });

  testWidgets('an empty list and a failed one say different things', (
    tester,
  ) async {
    const screen = LibraryScreen(link: LibraryLink(tab: 'albums'));
    await pumpLibrary(tester, screen, service: _Service()..total = 0);
    expect(find.text(l10n.libraryNoAlbumsFound), findsOneWidget);

    final service = _Service()..fail = true;
    await pumpLibrary(tester, screen, service: service);
    expect(find.text(l10n.libraryNoAlbumsFound), findsNothing);
    expect(find.text(l10n.commonAnErrorOccurred), findsOneWidget);
    expect(find.textContaining('raw words'), findsNothing);
    service.fail = false;
    await tester.tap(find.text(l10n.commonTryAgain));
    await settle(tester);
    expect(find.text('album 0'), findsOneWidget);
  });

  /// How the rows are drawn: null when there are none.
  (double, bool)? rows(WidgetTester tester) {
    final list = find.byType(SliverAnimatedOpacity);
    if (list.evaluate().isEmpty) return null;
    return (
      tester.widget<SliverAnimatedOpacity>(list).opacity,
      tester
          .widget<SliverIgnorePointer>(
            find.descendant(
              of: list,
              matching: find.byType(SliverIgnorePointer),
            ),
          )
          .ignoring,
    );
  }

  Future<void> order(WidgetTester tester, String label) async {
    await tester.tap(find.byType(SortButton));
    await settle(tester);
    await tester.tap(find.text(label));
    await settle(tester);
  }

  testWidgets('each order starts its own way, says it in words, and keeps the '
      'one chosen', (tester) async {
    final service = _Service();
    await pumpLibrary(
      tester,
      const LibraryScreen(link: LibraryLink(tab: 'albums')),
      service: service,
      size: const Size(900, 1000),
    );
    Future<List<String>> ways() async {
      await tester.tap(find.byType(SortButton));
      await settle(tester);
      final all = [
        l10n.menuOrderFromA,
        l10n.menuOrderFromZ,
        l10n.menuOrderNewest,
        l10n.menuOrderOldest,
        l10n.menuOrderMostPlayed,
        l10n.menuOrderLeastPlayed,
        l10n.menuOrderLastPlayed,
        l10n.menuOrderLongUnplayed,
      ].where((w) => find.text(w).evaluate().isNotEmpty).toList();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      return all;
    }

    expect(await ways(), [l10n.menuOrderFromA, l10n.menuOrderFromZ]);
    for (final (name, asked, words) in [
      (
        l10n.menuSortMostPlayed,
        'playCount desc',
        [l10n.menuOrderMostPlayed, l10n.menuOrderLeastPlayed],
      ),
      (
        l10n.menuSortRecentlyPlayed,
        'lastPlayed desc',
        [l10n.menuOrderLastPlayed, l10n.menuOrderLongUnplayed],
      ),
      (
        l10n.menuSortDateAdded,
        'dateAdded desc',
        [l10n.menuOrderNewest, l10n.menuOrderOldest],
      ),
    ]) {
      await order(tester, name);
      expect(service.calls.last, 'album 0 $asked');
      expect(await ways(), words);
    }
    await order(tester, l10n.menuOrderOldest);
    expect(service.calls.last, 'album 0 dateAdded');
    // Chosen again it stays as it was turned.
    await tester.tap(find.byType(SortButton));
    await settle(tester);
    await tester.tap(find.text(l10n.menuSortDateAdded).last);
    await settle(tester);
    expect(service.calls.last, 'album 0 dateAdded');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('library_sort_order_albums'), 'ascending');
    // By chance there is no way round.
    await order(tester, l10n.menuSortRandom);
    expect(await ways(), isEmpty);
    await order(tester, l10n.menuSortName);
    expect(service.calls.last, 'album 0 name');
  });

  testWidgets('another order keeps the old rows, out of reach, until the '
      'last one asked for is in', (tester) async {
    final service = _Service();
    final rig = await pumpLibrary(
      tester,
      const LibraryScreen(link: LibraryLink(tab: 'albums')),
      service: service,
      size: const Size(900, 700),
    );
    expect(rows(tester), (1.0, false));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -12));
    await settle(tester);
    ScrollPosition position() => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(CustomScrollView),
            // Not the filters' line, which scrolls sideways.
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axis == Axis.vertical,
            ),
          ),
        )
        .position;
    expect(position().pixels, greaterThan(0));

    final first = service.gate = Completer<void>();
    await order(tester, l10n.commonYear);
    expect(position().pixels, 0);
    expect(rows(tester), (0.55, true));
    expect(find.text('album 0'), findsOneWidget);
    await tester.tap(find.text('album 0'), warnIfMissed: false);
    expect(rig.opened, isEmpty);

    // Another while that one is on its way: its page changes nothing.
    final second = service.gate = Completer<void>();
    await order(tester, l10n.menuSortDateAdded);
    first.complete();
    await settle(tester);
    expect(rows(tester), (0.55, true));

    second.complete();
    await settle(tester);
    expect(service.calls.last, 'album 0 dateAdded desc');
    expect(rows(tester), (1.0, false));
    await tester.tap(find.text('album 0'));
    expect(rig.opened, hasLength(1));
  });

  testWidgets('a new order that fails or finds nothing takes the old rows '
      'away', (tester) async {
    final service = _Service();
    await pumpLibrary(
      tester,
      const LibraryScreen(link: LibraryLink(tab: 'albums')),
      service: service,
    );
    service.fail = true;
    await order(tester, l10n.commonYear);
    expect(find.text(l10n.commonAnErrorOccurred), findsOneWidget);
    expect(find.text('album 0'), findsNothing);

    service
      ..fail = false
      ..total = 0;
    await tester.tap(find.text(l10n.commonTryAgain));
    await settle(tester);
    expect(find.text(l10n.libraryNoAlbumsFound), findsOneWidget);
    expect(find.text(l10n.commonAnErrorOccurred), findsNothing);
  });

  testWidgets('a phone names the filters that are on, over the list', (
    tester,
  ) async {
    await pumpLibrary(
      tester,
      const LibraryScreen(
        link: LibraryLink(tab: 'albums', filter: 'unplayed'),
      ),
      service: _Service()..total = 3,
      size: const Size(390, 900),
    );
    bool on(String label) => tester
        .widget<FlumaelChip>(find.widgetWithText(FlumaelChip, label))
        .selected;
    expect(on(l10n.libraryFilterUnplayed), isTrue);
    expect(on(l10n.commonFavorites), isFalse);
    expect(find.text(l10n.albumCount(3)), findsOneWidget);
    // Play is said in words, Shuffle by its glyph.
    expect(find.text(l10n.play), findsOneWidget);
    expect(find.byTooltip(l10n.commonShuffle), findsOneWidget);
  });

  testWidgets('on a phone the order and the filters are two equal circles '
      'at the end of one line, and the filters come under it only while one '
      'is on', (tester) async {
    final service = _Service();
    await pumpLibrary(
      tester,
      const LibraryScreen(link: LibraryLink(tab: 'albums')),
      service: service,
      size: const Size(390, 844),
    );
    Rect of(Finder f) => tester.getRect(f);
    final filters = find.byTooltip(l10n.libraryFilters);
    final order = of(find.byType(SortButton));
    final play = of(find.widgetWithText(FlumaelButton, l10n.play));
    expect(of(filters).size, order.size);
    expect(of(filters).left - order.right, 8);
    expect(of(filters).center.dy, play.center.dy);
    // As far from the page's edge as Play is.
    expect(390 - of(filters).right, play.left);
    expect(find.byType(FlumaelChip), findsNothing);
    final top = of(find.byType(CoverCard).first).top;
    expect(top - play.bottom, 16);

    await tester.tap(filters);
    await settle(tester);
    await tester.tap(find.text(l10n.libraryFilterUnplayed));
    await settle(tester);
    expect(service.calls.last, 'album 0 name unplayed');
    final chip = find.widgetWithText(FlumaelChip, l10n.libraryFilterUnplayed);
    expect(tester.widget<FlumaelChip>(chip).selected, isTrue);
    expect(of(find.byType(CoverCard).first).top, greaterThan(top));
    await tester.tap(chip);
    await settle(tester);
    expect(find.byType(FlumaelChip), findsNothing);
    expect(of(find.byType(CoverCard).first).top, top);
  });

  testWidgets('a phone\'s count is its number alone where the word has no '
      'room, and Play its glyph only in large text', (tester) async {
    Future<void> at(double width, double scale) => pumpLibrary(
      tester,
      const LibraryScreen(link: LibraryLink(tab: 'songs')),
      service: _Service()..total = 12345,
      size: Size(width, 844),
      textScale: scale,
    );
    await at(560, 1);
    expect(find.text('12,345 songs'), findsOneWidget);
    await at(360, 1);
    expect(find.text('12,345'), findsOneWidget);
    // It is still said whole.
    expect(find.bySemanticsLabel('12,345 songs'), findsOneWidget);
    expect(find.text(l10n.play), findsOneWidget);
    await at(360, 2);
    expect(find.text('12,345'), findsOneWidget);
    expect(find.text(l10n.play), findsNothing);
    expect(find.byTooltip(l10n.play), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty list says the next step, with nothing to press over '
      'it', (tester) async {
    for (final width in [390.0, 1100.0]) {
      final service = _Service()..total = 0;
      await pumpLibrary(
        tester,
        const LibraryScreen(
          link: LibraryLink(tab: 'albums', filter: 'unplayed'),
        ),
        service: service,
        size: Size(width, 844),
      );
      expect(find.text(l10n.play), findsNothing);
      expect(find.byTooltip(l10n.commonShuffle), findsNothing);
      expect(find.text(l10n.albumCount(0)), findsNothing);
      expect(find.text(l10n.libraryNoMatchMessage), findsOneWidget);
      await tester.tap(find.text(l10n.libraryRemoveFilters));
      await settle(tester);
      expect(service.calls.last, 'album 0 name');
      expect(find.text(l10n.libraryEmptyMessage), findsOneWidget);
      expect(find.byType(LibraryFilterChip), findsNothing);

      // A playlist can be made where there is none.
      await pumpLibrary(
        tester,
        const LibraryScreen(link: LibraryLink(tab: 'playlists')),
        service: service..favourites = false,
        size: Size(width, 844),
      );
      expect(find.text(l10n.libraryNoPlaylists), findsOneWidget);
      await tester.tap(
        find.widgetWithText(FlumaelButton, l10n.libraryNewPlaylist),
      );
      await settle(tester);
      expect(find.byType(TextField), findsOneWidget);

      // The favourites are not one of them.
      await pumpLibrary(
        tester,
        const LibraryScreen(link: LibraryLink(tab: 'playlists')),
        service: service..favourites = true,
        size: Size(width, 844),
      );
      expect(find.text(l10n.favouriteSongs), findsOneWidget);
      expect(find.text(l10n.libraryNoPlaylists), findsOneWidget);
    }
  });

  testWidgets('with no server in use it asks where the music is', (
    tester,
  ) async {
    await pumpLibrary(tester, const LibraryScreen(), server: false);
    expect(find.text(l10n.homeSourcesTitle), findsOneWidget);
    expect(find.byType(SectionTabs), findsNothing);
  });

  testWidgets('beside the sidebar the favourites are a filter too', (
    tester,
  ) async {
    await pumpLibrary(
      tester,
      Builder(
        builder: (context) => PageOpener(
          open: (_) {},
          sidebar: true,
          child: const LibraryScreen(
            link: LibraryLink(tab: 'albums', filter: 'favorites'),
          ),
        ),
      ),
      service: _Service(),
    );
    final chip = find.widgetWithText(Pressable, l10n.commonFavorites);
    expect(tester.widget<Pressable>(chip).toggled, isTrue);
    await tester.tap(chip);
    await settle(tester);
    expect(tester.widget<Pressable>(chip).toggled, isFalse);
  });

  testWidgets('beside the sidebar too the sections stand over the page, the '
      'order and the view at the end of their line', (tester) async {
    await pumpLibrary(
      tester,
      Builder(
        builder: (context) => PageOpener(
          open: (_) {},
          sidebar: true,
          child: const LibraryScreen(link: LibraryLink(tab: 'albums')),
        ),
      ),
      service: _Service(),
      size: const Size(1100, 900),
    );
    expect(find.byType(SectionTabs), findsOneWidget);
    expect(find.byType(PageTitle), findsNothing);
    final tabs = tester.getRect(find.text(l10n.commonAlbums));
    final play = tester.getRect(find.text(l10n.play));
    final order = tester.getRect(find.byType(SortButton));
    final filter = tester.getRect(find.text(l10n.commonFavorites));
    expect(order.center.dy, closeTo(tabs.center.dy, 1));
    expect(filter.center.dy, closeTo(play.center.dy, 1));
    expect(play.top, greaterThan(tabs.bottom));

    // Nothing is said twice, and the genres have nothing to order.
    await tester.tap(find.text(l10n.commonGenres));
    await settle(tester);
    expect(find.byType(SortButton), findsNothing);
  });

  testWidgets('the names give way as the page narrows: the filters\', then '
      'Shuffle\'s, and Play\'s last', (tester) async {
    Future<(bool play, bool shuffle, double filter)> at(double width) async {
      await pumpLibrary(
        tester,
        const LibraryScreen(link: LibraryLink(tab: 'albums')),
        service: _Service(),
        size: Size(width, 900),
      );
      expect(tester.takeException(), isNull, reason: '$width');
      return (
        find.text(l10n.play).evaluate().isNotEmpty,
        find.text(l10n.commonShuffle).evaluate().isNotEmpty,
        tester.getSize(find.byType(LibraryFilterChip).first).width,
      );
    }

    final (play, shuffle, named) = await at(1100);
    expect((play, shuffle), (true, true));
    final narrow = await at(680);
    expect(narrow.$1, isTrue);
    expect(narrow.$3, lessThan(named));

    // Chosen, a filter says its name.
    await tester.tap(find.byType(LibraryFilterChip).first);
    await settle(tester);
    expect(
      tester.getSize(find.byType(LibraryFilterChip).first).width,
      closeTo(named, 1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('every section fits a phone and a desktop, larger text too', (
    tester,
  ) async {
    for (final width in [360.0, 390.0, 660.0, 860.0, 1280.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final tab in [for (final t in libraryTabs) t.$1]) {
          await pumpLibrary(
            tester,
            LibraryScreen(link: LibraryLink(tab: tab)),
            service: _Service(),
            size: Size(width, 900),
            textScale: scale,
          );
          expect(tester.takeException(), isNull, reason: '$tab $width $scale');
        }
      }
    }
  });

  test('each list offers only the orders it has', () {
    expect(
      LibrarySortCategory.artists.sortOptions,
      isNot(contains(LibrarySortBy.year)),
    );
    expect(LibrarySortCategory.albums.sortOptions, LibrarySortBy.values);
    // Downloads are ordered on the device, by name and year only.
    expect(LibrarySortCategory.other.sortOptions, [
      LibrarySortBy.name,
      LibrarySortBy.year,
    ]);
  });

  testWidgets('the filters and the tabs feel a finger a little past what is '
      'drawn of them', (tester) async {
    final service = _Service();
    await pumpLibrary(
      tester,
      const LibraryScreen(link: LibraryLink(tab: 'albums')),
      service: service,
      size: const Size(1200, 844),
    );
    // Its name, or its glyph alone where the line is short.
    final chip = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is LibraryFilterChip && w.filter == LibraryFilter.unplayed,
      ),
    );
    expect(chip.height, 40);
    for (final (dy, filter) in [
      (chip.top - 3.5, 'unplayed'),
      (chip.bottom + 3.5, null),
    ]) {
      await tester.tapAt(Offset(chip.center.dx, dy));
      await settle(tester);
      expect(service.calls.last.contains('unplayed'), filter != null);
    }

    final tab = tester.getRect(
      find.descendant(
        of: find.byType(SectionTabs),
        matching: find.text(l10n.commonArtists),
      ),
    );
    final tabs = tester.getRect(find.byType(SectionTabs));
    await tester.tapAt(Offset(tab.center.dx, tabs.bottom + 7));
    await settle(tester);
    expect(tester.widget<SectionTabs>(find.byType(SectionTabs)).selected, 1);
  });
}
