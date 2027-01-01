// The empty search offers the recent searches kept on the device, the
// albums the server got last and the genres. They go when a query is typed and
// come back when the field is emptied; a search is remembered
// when it is confirmed, and what was opened from its results in its place.

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flumael/views/library/pages/genre_page.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flumael/views/search/recent_found.dart';
import 'package:flumael/views/search/recent_searches.dart';
import 'package:flumael/views/search/search_suggestions.dart';
import 'package:flumael/views/search/suggestion_card.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/memory_database.dart';
import 'search_harness.dart';

Future<ProviderContainer> _container() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
}

MediaEntity _album(String id) =>
    MediaEntity(id: id, name: 'Album $id', type: MediaItemType.album);

/// Lets the database's own timers run out.
Future<void> unpump(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('recent searches', () {
    test('newest first, one per words whatever the case, at most 8', () async {
      final c = await _container();
      addTearDown(c.dispose);
      final r = c.read(recentSearchesProvider.notifier)
        ..add('aurora')
        ..add('Gorillaz')
        ..add(' AURORA ')
        ..add('x'); // too short
      expect(c.read(recentSearchesProvider), ['AURORA', 'Gorillaz']);
      for (var i = 0; i < 10; i++) {
        r.add('query $i');
      }
      expect(c.read(recentSearchesProvider), hasLength(RecentSearches.max));
      r.remove('query 9');
      expect(c.read(recentSearchesProvider).first, 'query 8');
      r.clear();
      expect(c.read(recentSearchesProvider), isEmpty);
    });

    test('kept on the device', () async {
      final c = await _container();
      addTearDown(c.dispose);
      c.read(recentSearchesProvider.notifier).add('aurora');
      final prefs = c.read(sharedPreferencesProvider);
      expect(prefs.getStringList(RecentSearches.prefsKey), ['aurora']);
    });
  });

  testWidgets('they stand while the field is empty; a recent one searches '
      'again', (tester) async {
    final rig = await pumpSearch(tester, recent: ['aurora']);
    expect(find.byType(SearchSuggestions), findsNothing);
    rig.search.open();
    await tester.pumpAndSettle();
    expect(find.text('aurora'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'x');
    await tester.pumpAndSettle();
    expect(find.byType(SearchSuggestions), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.byType(SearchSuggestions), findsOneWidget);

    await tester.tap(find.text('aurora'));
    await tester.pump();
    expect(rig.container.read(globalSearchProvider).query, 'aurora');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'aurora',
    );
    await tester.pumpAndSettle();
  });

  testWidgets('a recent search is forgotten from its menu, all by Clear', (
    tester,
  ) async {
    final rig = await pumpSearch(tester, recent: ['aurora', 'billie', 'cure']);
    rig.search.open();
    await tester.pumpAndSettle();
    await tester.tap(find.text('billie'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.searchRecentRemove('billie')).last);
    await tester.pumpAndSettle();
    expect(rig.container.read(recentSearchesProvider), ['aurora', 'cure']);
    await tester.tap(find.text(l10n.commonClear));
    await tester.pumpAndSettle();
    expect(rig.container.read(recentSearchesProvider), isEmpty);
    expect(find.text(l10n.searchRecent), findsNothing);
  });

  testWidgets('it opens on the genres, then the artists; what the server got '
      'last is after them, and only where the Library has what was chosen', (
    tester,
  ) async {
    for (final collecting in [false, true]) {
      final rig = await pumpSearch(
        tester,
        recent: ['aurora'],
        collecting: collecting,
        arrivals: [_album('a'), _album('b')],
        genres: const [
          MediaEntity(id: 'g1', name: 'Indie', type: MediaItemType.genre),
        ],
        artists: const [
          MediaEntity(id: 'ar1', name: 'Billie', type: MediaItemType.artist),
        ],
      );
      rig.search.open();
      await tester.pumpAndSettle();
      double top(String title) => tester.getTopLeft(find.text(title)).dy;
      expect(top(l10n.searchRecent), lessThan(top(l10n.commonGenres)));
      expect(top(l10n.commonGenres), lessThan(top(l10n.commonArtists)));
      final arrived = find.text(l10n.collectionArrived);
      expect(arrived, collecting ? findsOneWidget : findsNothing);
      if (collecting) {
        expect(
          top(l10n.commonArtists),
          lessThan(tester.getTopLeft(arrived).dy),
        );
      }
    }
  });

  testWidgets('what the server got last opens; so do the genres', (
    tester,
  ) async {
    final rig = await pumpSearch(
      tester,
      collecting: true,
      arrivals: [_album('a'), _album('b')],
      genres: const [
        MediaEntity(id: 'g1', name: 'Indie', type: MediaItemType.genre),
      ],
    );
    rig.search.open();
    await tester.pumpAndSettle();
    expect(find.byType(CoverCard), findsOneWidget);
    // It opens the album, it does not play it.
    await tester.tap(find.text('Album b'));
    await tester.tap(find.text('Indie'));
    await tester.pumpAndSettle();
    expect(rig.plays, isEmpty);
    expect((rig.opened[0] as AlbumPage).id, 'b');
    expect((rig.opened[1] as GenrePage).id, 'g1');
  });

  testWidgets('a search is remembered when it is confirmed, not as it closes', (
    tester,
  ) async {
    final rig = await pumpSearch(tester);
    rig.search.open();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'billie');
    await tester.pumpAndSettle();
    rig.search.close();
    await tester.pumpAndSettle();
    expect(rig.container.read(recentSearchesProvider), isEmpty);
    rig.search.open();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'billie');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(rig.container.read(recentSearchesProvider), ['billie']);
  });

  testWidgets('what was found is there to open or to play again, and each is '
      'forgotten from its menu, all by Clear', (tester) async {
    final rig = await pumpSearch(tester, own: 's', recent: ['aurora']);
    final store = rig.container.read(recentFoundStoreProvider)!;
    for (final item in [
      _album('a'),
      const MediaEntity(id: 'ar', name: 'Billie', type: MediaItemType.artist),
      const MediaEntity(id: 's1', name: 'Ore', type: MediaItemType.song),
      _album('a'),
    ]) {
      await store.add(item);
    }
    rig.search.open();
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<CoverCard>(find.byType(CoverCard))
          .map((c) => (c.entity.id, c.note)),
      [
        ('a', l10n.commonAlbum),
        ('s1', l10n.kindSong),
        ('ar', l10n.commonArtist),
      ],
    );
    expect(find.text('aurora'), findsOneWidget);
    await tester.tap(find.text('Ore'));
    expect(rig.plays.single.$1, ['s1']);
    await tester.tap(find.text('Album a'));
    await tester.pumpAndSettle();
    expect((rig.opened.single as AlbumPage).id, 'a');

    await tester.tap(find.text('Billie'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.searchForgetFound));
    await tester.pumpAndSettle();
    expect(find.text('Billie'), findsNothing);
    await tester.tap(find.text(l10n.commonClear));
    await tester.pumpAndSettle();
    expect(find.text(l10n.searchRecent), findsNothing);
    await unpump(tester);
  });

  test('of what was found twenty are kept, of each server its own', () async {
    final db = memoryDatabase();
    final one = RecentFoundStore(db, 'one');
    final two = RecentFoundStore(db, 'two');
    await two.add(_album('x'));
    for (var i = 0; i < 25; i++) {
      await one.add(_album('$i'));
    }
    final kept = await one.watch().first;
    expect(kept.map((e) => e.id), [for (var i = 24; i > 4; i--) '$i']);
    await one.clear();
    expect(await one.watch().first, isEmpty);
    expect((await two.watch().first).single.id, 'x');
  });

  testWidgets('a card of what goes with the Library takes the whole width '
      'when it is alone', (tester) async {
    Future<Rect> first(int cards) async {
      final rig = await pumpSearch(
        tester,
        nearby: [
          for (var i = 0; i < cards; i++)
            (
              because: _album('b$i'),
              items: [for (var j = 0; j < 4; j++) _album('$i-$j')],
            ),
        ],
        width: 390,
      );
      rig.search.open();
      await tester.pumpAndSettle();
      return tester.getRect(find.byType(SuggestionCard).first);
    }

    final alone = await first(1);
    expect(alone.left, FlumaelTokens.gutterNarrow);
    expect(alone.right, 390 - FlumaelTokens.gutterNarrow);
    // Two are a row, the second in sight.
    await tester.pumpWidget(const SizedBox());
    expect((await first(2)).right, lessThan(alone.right));
  });
}
