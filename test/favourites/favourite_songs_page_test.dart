// The favourite songs as a playlist: their page, and where it is opened from.
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flumael/shared/widgets/flumael/search_pill.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/views/library/library_screen.dart';
import 'package:flumael/views/library/pages/favourite_songs_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import '../library/library_harness.dart';

MediaEntity _song(String id) => MediaEntity(
  id: id,
  name: 'Song $id',
  type: MediaItemType.song,
  artist: 'Neon Harbour',
  isFavorite: true,
);

class _Server extends NullMusicService {
  _Server(this.songs, {this.favourites = true});

  final List<MediaEntity> songs;
  final bool favourites;
  bool away = false;

  @override
  ServiceCapabilities get capabilities =>
      ServiceCapabilities(favourites: favourites);

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async {
    if (away) throw Exception('HTTP 500');
    return songs.skip(startIndex).take(limit).toList();
  }
}

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    await loadRealFonts();
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  Future<LibraryRig> open(
    WidgetTester tester,
    _Server server, {
    Widget page = const FavouriteSongsPage(),
    Size size = const Size(900, 1400),
    double textScale = 1,
  }) => pumpLibrary(
    tester,
    page,
    service: server,
    size: size,
    textScale: textScale,
    overrides: [ownMusicServiceProvider.overrideWithValue(server)],
  );

  List<String> rows(WidgetTester tester) => [
    for (final r in tester.widgetList<TrackRow>(find.byType(TrackRow)))
      r.track.id,
  ];

  for (final (size, scale) in const [
    (Size(390, 844), 1.0),
    (Size(390, 844), 2.0),
    (Size(1280, 800), 1.0),
  ]) {
    testWidgets('it is read, and fits $size at $scale', (tester) async {
      await open(
        tester,
        _Server([_song('a'), _song('b')]),
        size: size,
        textScale: scale,
      );
      expect(find.text(l10n.favouriteSongs), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a song given a heart comes first, one that loses it goes', (
    tester,
  ) async {
    await open(tester, _Server([_song('a'), _song('b')]));
    expect(rows(tester), ['a', 'b']);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(FavouriteSongsPage)),
    );
    await toggleFavoriteIn(container, _song('c').copyWith(isFavorite: false));
    await settle(tester);
    expect(rows(tester), ['c', 'a', 'b']);
    await toggleFavoriteIn(container, _song('a'));
    await settle(tester);
    expect(rows(tester), ['c', 'b']);
  });

  testWidgets('over fifty there is a field and an order', (tester) async {
    await open(tester, _Server([_song('a'), _song('b')]));
    expect(find.byType(SearchPill), findsNothing);
    await open(
      tester,
      _Server([for (var i = 59; i >= 0; i--) _song('${100 + i}')]),
    );
    expect(rows(tester).first, '159');
    await tester.tap(find.byIcon(AppIcons.sort));
    await settle(tester);
    expect(find.text(l10n.songOrderAddedLast), findsNothing);
    await tester.tap(find.text(l10n.songOrderTitle));
    await settle(tester);
    expect(rows(tester).first, '100');
    await tester.enterText(find.byType(TextField), 'song 12');
    await settle(tester);
    expect(rows(tester).first, '120');
    await tester.enterText(find.byType(TextField), 'zzz');
    await settle(tester);
    expect(rows(tester), isEmpty);
    expect(find.text(l10n.favouriteSongsEmpty), findsNothing);
  });

  testWidgets('with none it says where they come from', (tester) async {
    await open(tester, _Server(const []));
    expect(find.text(l10n.favouriteSongsEmpty), findsOneWidget);
  });

  testWidgets('a server that fails is told, and asked again', (tester) async {
    final server = _Server([_song('a')])..away = true;
    await open(tester, server);
    expect(find.text(l10n.favouriteSongsEmpty), findsNothing);
    server.away = false;
    await tester.tap(find.text(l10n.commonTryAgain));
    await settle(tester);
    expect(rows(tester), ['a']);
  });

  testWidgets('it stands first among the playlists, where there are hearts', (
    tester,
  ) async {
    const page = LibraryScreen(link: LibraryLink(tab: 'playlists'));
    final rig = await open(tester, _Server(const []), page: page);
    await tester.tap(find.text(l10n.favouriteSongs));
    await settle(tester);
    expect(rig.opened.single, isA<FavouriteSongsPage>());

    await open(tester, _Server(const [], favourites: false), page: page);
    expect(find.text(l10n.favouriteSongs), findsNothing);
  });

  testWidgets('nothing in its menu asks a server for it', (tester) async {
    late List<Widget> items;
    await open(
      tester,
      _Server(const []),
      page: Consumer(
        builder: (context, ref, _) {
          items = EntityMenu.buildItems(
            context: context,
            ref: ref,
            entity: favouriteSongsPlaylist('x'),
          );
          return const SizedBox();
        },
      ),
    );
    final labels = {for (final i in items.whereType<AppMenuItem>()) i.label};
    expect(labels, contains(l10n.menuPlayPlaylist));
    for (final word in [
      l10n.menuStartRadio,
      l10n.playerAddToFavorites,
      l10n.commonRenamePlaylist,
      l10n.menuDeletePlaylist,
    ]) {
      expect(labels, isNot(contains(word)));
    }
  });

  test('its page is the one opened for it', () {
    expect(
      detailPageFor(favouriteSongsPlaylist('x')),
      isA<FavouriteSongsPage>(),
    );
  });
}
