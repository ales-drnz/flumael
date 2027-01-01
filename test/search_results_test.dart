// The search's results: a failure and "no results" say so in place, Enter
// and ↓ reach the results from the field, a song plays the songs found, and
// a search nobody waits for any more is cancelled.

import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/track_selection.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/views/library/pages/artist_page.dart';
import 'package:flumael/views/search/recent_searches.dart';
import 'package:flumael/views/search/search_category_page.dart';
import 'package:flumael/views/search/search_over.dart';
import 'package:flumael/views/search/search_results_view.dart';
import 'package:flumael/views/search/search_suggestions.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hidden_controls.dart';
import 'helpers/real_fonts.dart';
import 'search_harness.dart';

class _Service extends NullMusicService {
  bool fail = false;
  bool empty = false;
  int songCount = 1;
  final queries = <String>[];
  final scopes = <RequestScope?>[];

  /// While set, a search waits for it.
  Completer<void>? gate;

  @override
  Future<SearchResults> search(String query) async {
    queries.add(query);
    scopes.add(RequestScope.current);
    await gate?.future;
    if (fail) throw StateError('server down');
    if (empty) return SearchResults.empty;
    return SearchResults(
      artists: const [
        MediaEntity(id: 'ar1', name: 'Min', type: MediaItemType.artist),
      ],
      albums: const [
        MediaEntity(
          id: 'al1',
          name: 'Minaccia',
          type: MediaItemType.album,
          artist: 'X',
        ),
      ],
      songs: [
        for (var i = 0; i < songCount; i++)
          MediaEntity(
            id: 'so$i',
            name: 'Minuetto $i',
            type: MediaItemType.song,
          ),
      ],
    );
  }

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) async => empty
      ? const []
      : const [
          MediaEntity(id: 'ge1', name: 'Minimal', type: MediaItemType.genre),
        ];
}

Future<SearchRig> _pump(
  WidgetTester tester,
  _Service service, {
  double width = 900,
  double textScale = 1,
  String? own,
}) async {
  final rig = await pumpSearch(
    tester,
    service: service,
    width: width,
    textScale: textScale,
    own: own,
  );
  rig.search.open(seed: 'min');
  await tester.pumpAndSettle();
  return rig;
}

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    await loadRealFonts();
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets('a failed search says so in place, and Retry searches again', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final service = _Service()..fail = true;
    await _pump(tester, service);
    expect(find.text(l10n.searchFailedTitle), findsOneWidget);
    // The focus is in the field: a screen reader hears it all the same.
    expect(_live(l10n.searchFailedTitle), findsOne);

    service.fail = false;
    await tester.tap(find.text(l10n.commonTryAgain));
    await tester.pumpAndSettle();
    expect(service.queries, ['min', 'min']);
    expect(find.text(l10n.searchFailedTitle), findsNothing);
    expect(find.text(l10n.searchBestMatch), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the first search hides the page under it, and keeps what was '
      'there until it is slow', (tester) async {
    final service = _Service()..gate = Completer<void>();
    final rig = await pumpSearch(tester, service: service);
    rig.search.open(seed: 'min');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(LoadingRows), findsNothing);
    expect(find.byType(SearchSuggestions), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 400));
    // The songs' shapes, in the place the songs take.
    expect(find.byType(LoadingRows), findsNWidgets(4));
    final over = tester.getRect(find.byType(SearchOver));
    final ground = find.descendant(
      of: find.byType(SearchOver),
      matching: find.byKey(const ValueKey('search')),
    );
    expect(tester.getRect(ground), over);
    final first = tester.getRect(find.byType(LoadingRows).first);
    expect(first.right, over.right - 24 - 16);

    service.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(LoadingRows), findsNothing);
    expect(find.byType(SearchSuggestions), findsNothing);
    expect(
      tester.getRect(find.byType(TrackRow).first).top,
      closeTo(first.top, 12),
    );
  });

  testWidgets('songs found are picked, a few or all in sight, and let go with '
      'the next search', (tester) async {
    final service = _Service()..songCount = 6;
    final rig = await pumpSearch(tester, service: service);
    rig.search.open(seed: 'min');
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.tap(find.byType(TrackRow).at(1));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(rig.plays, isEmpty);
    expect(
      rig.container.read(trackSelectionProvider).tracks.single.name,
      'Minuetto 1',
    );

    final selection = rig.container.read(trackSelectionProvider.notifier);
    await selection.pickAll();
    expect(rig.container.read(trackSelectionProvider).length, 4);
    selection.clear();
    await tester.pumpAndSettle();
    // From the page's line, as what is under them.
    expect(
      tester.getRect(find.byType(FlumaelChip).first).left,
      closeTo(tester.getRect(find.text(l10n.searchBestMatch)).left, 0.01),
    );
    await tester.tap(find.byType(TrackRow).at(1));
    await tester.pumpAndSettle();
    expect(rig.plays.single.$2, 1);
  });

  testWidgets('a quick answer never shows its shapes', (tester) async {
    final rig = await pumpSearch(tester, service: _Service());
    rig.search.open(seed: 'min');
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(LoadingRows), findsNothing);
    }
    expect(find.byType(TrackRow), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('beside the songs the best match is as tall as they are, and '
      'has their menu', (tester) async {
    await _pump(tester, _Service()..songCount = 6);
    final card = find
        .ancestor(of: find.text('Min'), matching: find.byType(Pressable))
        .first;
    final songs = tester
        .getRect(find.byType(TrackRow).first)
        .expandToInclude(tester.getRect(find.byType(TrackRow).last));
    final rect = tester.getRect(card);
    expect(rect.top, closeTo(songs.top, 0.5));
    expect(rect.bottom, closeTo(songs.bottom, 0.5));
    await tester.tap(card, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text(l10n.menuPlayArtist), findsOneWidget);
  });

  testWidgets('nothing found is not a failure, and is heard', (tester) async {
    final handle = tester.ensureSemantics();
    final rig = await _pump(tester, _Service()..empty = true);
    expect(find.text(l10n.searchNoResultsMessage('min')), findsOneWidget);
    expect(find.text(l10n.searchFailedTitle), findsNothing);
    expect(find.text(l10n.commonTryAgain), findsNothing);
    expect(_live(l10n.searchNoResultsMessage('min')), findsOne);
    handle.dispose();

    // The searches before this one are under it.
    rig.container.read(recentSearchesProvider.notifier)
      ..add('blue')
      ..add('min');
    await tester.pumpAndSettle();
    final results = find.byType(SearchResultsView);
    Finder there(String words) =>
        find.descendant(of: results, matching: find.text(words));
    expect(there('min'), findsNothing);
    await tester.tap(there('blue'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.searchNoResultsMessage('blue')), findsOneWidget);
  });

  testWidgets('typing on searches once, keeps the old results meanwhile and '
      'cancels the search it overtakes', (tester) async {
    final service = _Service();
    await _pump(tester, service);
    service.gate = Completer<void>();
    await tester.enterText(find.byType(TextField), 'minu');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'minue');
    await tester.pump(const Duration(milliseconds: 100));
    expect(service.queries, ['min'], reason: 'still typing');
    await tester.pump(const Duration(milliseconds: 300));
    expect(service.queries, ['min', 'minue']);
    expect(find.text('Minaccia'), findsOneWidget);
    expect(service.scopes[1]!.isCancelled, isFalse);

    await tester.enterText(find.byType(TextField), 'minuet');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(service.scopes[1]!.isCancelled, isTrue);
    expect(service.scopes[2]!.isCancelled, isFalse);
    service.gate!.complete();
    await tester.pumpAndSettle();
  });

  for (final close in [true, false]) {
    testWidgets('${close ? 'closing' : 'emptying'} the search cancels it', (
      tester,
    ) async {
      final service = _Service()..gate = Completer<void>();
      final rig = await pumpSearch(tester, service: service);
      rig.search.open(seed: 'min');
      await tester.pump();
      close ? rig.search.close() : rig.search.setQuery('');
      await tester.pumpAndSettle();
      expect(service.scopes.single!.isCancelled, isTrue);
      service.gate!.complete();
      await tester.pumpAndSettle();
    });
  }

  testWidgets('another library is asked again, and a late answer of the '
      'first one is dropped', (tester) async {
    final own = _Service();
    final rig = await _pump(tester, own);
    expect(find.text('Minaccia'), findsWidgets);
    own.gate = Completer<void>();
    rig.search.setQuery('mina');
    await tester.pump(const Duration(milliseconds: 400));

    final host = _Service()..empty = true;
    rig.browse('room', host);
    await tester.pump();
    // The other library's ids: gone at once.
    expect(find.text('Minaccia'), findsNothing);
    own.gate!.complete();
    await tester.pumpAndSettle();
    expect(host.queries, ['mina']);
    expect(find.text('Minaccia'), findsNothing);
    expect(find.text(l10n.searchNoResultsMessage('mina')), findsOneWidget);
  });

  testWidgets('Enter on a hardware keyboard opens the best match', (
    tester,
  ) async {
    final rig = await _pump(tester, _Service());
    // Held down as the field submits, as a real key is.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect((rig.opened.single as ArtistPage).id, 'ar1');
  });

  testWidgets('what is opened from the results is remembered in the place of '
      'the words', (tester) async {
    final rig = await _pump(tester, _Service(), own: 's');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(rig.container.read(recentSearchesProvider), ['min']);
    await tester.tap(find.text('Min').first);
    await tester.pumpAndSettle();
    expect((rig.opened.single as ArtistPage).id, 'ar1');
    expect(rig.container.read(recentSearchesProvider), isEmpty);
    final db = rig.container.read(localMusicDatabaseProvider);
    final found = await db.select(db.recentFound).get();
    expect(found.single.itemId, 'ar1');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("the on-screen keyboard's search key only puts it away", (
    tester,
  ) async {
    final rig = await _pump(tester, _Service());
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(rig.opened, isEmpty);
    expect(field.focusNode!.hasFocus, isFalse);
    expect(find.text(l10n.searchBestMatch), findsOneWidget);
  });

  testWidgets('↓ moves the keyboard from the field into the results', (
    tester,
  ) async {
    await _pump(tester, _Service());
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    final control = FocusManager.instance.primaryFocus!.context!
        .findAncestorWidgetOfExactType<Pressable>();
    expect(
      find.descendant(of: find.byWidget(control!), matching: find.text('Min')),
      findsOneWidget,
      reason: 'the best match',
    );
  });

  testWidgets('a song plays all the songs found, from itself', (tester) async {
    final rig = await _pump(tester, _Service()..songCount = 6);
    expect(find.byType(TrackRow), findsNWidgets(4));
    await tester.tap(find.text('Minuetto 2'));
    await tester.pumpAndSettle();
    final (ids, at) = rig.plays.single;
    expect(ids, [for (var i = 0; i < 6; i++) 'so$i']);
    expect(at, 2);
    expect(rig.opened, isEmpty);
  });

  testWidgets('the best match is not said again under it, and all of a kind '
      'are offered only where there may be more', (tester) async {
    await _pump(tester, _Service()..songCount = 4);
    // The artist is the best match: no shelf of artists, with only them in it.
    expect(find.text('Min'), findsOneWidget);
    expect(find.text('Minaccia'), findsOneWidget);
    // The chips' own, and no other.
    expect(find.text(l10n.commonAll), findsOneWidget);
    await tester.tap(find.widgetWithText(FlumaelChip, l10n.commonArtists));
    await tester.pumpAndSettle();
    expect(find.text('Min'), findsOneWidget, reason: 'the filter has them all');
  });

  testWidgets('a chip shows one kind in place; "Show more" only when the '
      'search was cut short', (tester) async {
    final service = _Service()..songCount = 10;
    final rig = await _pump(tester, service);
    Finder chip(String label) =>
        find.widgetWithText(FlumaelChip, label, skipOffstage: false);

    await tester.tap(chip(l10n.commonAlbums));
    await tester.pumpAndSettle();
    expect(find.byType(SliverCoverGrid), findsOneWidget);
    expect(find.text('Minaccia'), findsOneWidget);
    expect(find.byType(TrackRow), findsNothing);
    expect(find.text(l10n.searchShowMore), findsNothing);

    await tester.tap(chip(l10n.commonSongs));
    await tester.pumpAndSettle();
    expect(find.byType(TrackRow), findsNWidgets(10));
    await tester.tap(find.text(l10n.searchShowMore));
    final page = rig.opened.single as SearchCategoryPage;
    expect((page.query, page.type), ('min', 'songs'));

    await tester.tap(chip(l10n.commonAll));
    await tester.pumpAndSettle();
    expect(find.text(l10n.searchBestMatch), findsOneWidget);
    expect(find.text('Minimal'), findsOneWidget, reason: 'genres are found');
  });

  testWidgets('the number of results is announced', (tester) async {
    final announced = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockDecodedMessageHandler<dynamic>(
      SystemChannels.accessibility,
      (message) async {
        final m = message as Map<Object?, Object?>;
        if (m['type'] == 'announce') {
          announced.add(
            (m['data']! as Map<Object?, Object?>)['message']! as String,
          );
        }
        return null;
      },
    );
    addTearDown(
      () => messenger.setMockDecodedMessageHandler<dynamic>(
        SystemChannels.accessibility,
        null,
      ),
    );
    await _pump(tester, _Service());
    // An artist, an album, a song, a genre.
    expect(announced, [l10n.searchResultsCount(4)]);
    expect(labelledPressablesHidingControls(tester), isEmpty);
  });

  testWidgets('nothing overflows, phone and desktop, up to 2x text', (
    tester,
  ) async {
    for (final width in [390.0, 900.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        await _pump(
          tester,
          _Service()..songCount = 5,
          width: width,
          textScale: scale,
        );
        expect(tester.takeException(), isNull, reason: '$width at $scale');
      }
    }
  });
}

/// The live region that says [words].
SemanticsFinder _live(String words) => find.semantics.byPredicate((n) {
  final data = n.getSemanticsData();
  return data.flagsCollection.isLiveRegion && data.label.contains(words);
});
