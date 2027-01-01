// A list turning from covers to rows: the covers on screen fly, once, and the
// list is whole again when they land.
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_morph.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/views/library/library_list.dart';
import 'package:flumael/views/library/providers/library_filters.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import 'library_harness.dart';

class _Albums extends NullMusicService {
  @override
  ServiceCapabilities get capabilities => const ServiceCapabilities();

  @override
  Future<int> getAlbumsCount() async => 40;

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async => [
    for (
      var i = startIndex;
      i < 40;
      i += played == PlayedFilter.unplayed ? 2 : 1
    )
      MediaEntity(
        id: 'a${descending ? 39 - i : i}',
        name: 'Album $i',
        type: MediaItemType.album,
      ),
  ];
}

void main() {
  setUpAll(loadRealFonts);

  Future<void> turn(WidgetTester tester, LibraryViewMode mode) async {
    final container = ProviderScope.containerOf(
      tester.element(find.byType(LibraryList)),
    );
    await container
        .read(
          librarySortControllerProvider(LibrarySortCategory.albums).notifier,
        )
        .setViewMode(mode);
    await tester.pump();
  }

  for (final still in [false, true]) {
    testWidgets(
      'to rows and back${still ? ', only fading under reduce motion' : ''}',
      (tester) async {
        await pumpLibrary(
          tester,
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: still),
              child: const LibraryList(category: LibrarySortCategory.albums),
            ),
          ),
          service: _Albums(),
        );
        expect(find.byType(CoverCard), findsWidgets);
        final fade = find.descendant(
          of: find.byType(CoverMorph),
          matching: find.byType(SliverFadeTransition),
        );
        double shown() =>
            tester.widget<SliverFadeTransition>(fade.first).opacity.value;
        expect(shown(), 1);
        await turn(tester, LibraryViewMode.list);
        await tester.pump(const Duration(milliseconds: 40));
        expect(find.byType(EntityRow), findsWidgets);
        expect(shown(), lessThan(1));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();
        expect(shown(), 1);
        expect(tester.hasRunningAnimations, isFalse);
        // Turned again before it lands, it still ends whole.
        await turn(tester, LibraryViewMode.grid);
        await tester.pump(const Duration(milliseconds: 60));
        await turn(tester, LibraryViewMode.list);
        await settle(tester);
        expect(shown(), 1);
        expect(find.byType(EntityRow), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('on a filter the covers go to their new places, on an order that '
      'changes them all the list only fades', (tester) async {
    await pumpLibrary(
      tester,
      const LibraryList(category: LibrarySortCategory.albums),
      service: _Albums(),
      size: const Size(390, 800),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(LibraryList)),
    );
    // Its cover in the list, and not the one on its way over it.
    Rect at(String id) => tester.getRect(
      find.byWidgetPredicate((w) => w is MorphCover && w.id == id),
    );
    final flying = find.descendant(
      of: find.byType(CoverMorph),
      matching: find.byType(Flow),
    );
    int flights() => flying.evaluate().isEmpty
        ? 0
        : tester.widget<Flow>(flying).children.length;

    final from = at('a2');
    container
        .read(libraryFiltersProvider(LibrarySortCategory.albums).notifier)
        .set(const {LibraryFilter.unplayed});
    await tester.pump();
    // The old count stays until the new one is known.
    for (final _ in [1, 2]) {
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.textContaining(RegExp(r'^\d+ albums$')), findsOneWidget);
    }
    expect(at('a2').left, isNot(from.left));
    expect(flights(), greaterThan(1));
    await settle(tester);
    expect(flights(), 0);

    await container
        .read(
          librarySortControllerProvider(LibrarySortCategory.albums).notifier,
        )
        .setSortOrder(LibrarySortOrder.descending);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 20));
    expect(at('a39').top, lessThan(400));
    expect(flights(), 0);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });
}
