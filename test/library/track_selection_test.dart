// Picking songs in the Library: with the keys, from the menu, what the picked
// ones can do, and when they are let go.
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/track_selection.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/views/library/library_list.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flumael/views/library/widgets/selection_actions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import 'library_harness.dart';

class _Service extends NullMusicService {
  final added = <(String, List<String>)>[];
  bool refuse = false;

  @override
  ServiceCapabilities get capabilities => const ServiceCapabilities();

  @override
  Future<int> getSongsCount() async => 8;

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async => [
    for (var i = startIndex; i < 8; i++)
      MediaEntity(id: 's$i', name: 'Song $i', type: MediaItemType.song),
  ];

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) async => const [
    MediaEntity(id: 'p1', name: 'Evening', type: MediaItemType.playlist),
  ];

  @override
  Future<void> addToPlaylist(String playlistId, List<String> itemIds) async {
    if (refuse) throw Exception('refused');
    added.add((playlistId, itemIds));
  }
}

class _Downloads extends FakeDownloads {
  final asked = <String>[];

  @override
  Future<void> downloadTrack(MediaEntity track) async => asked.add(track.id);
}

void main() {
  setUpAll(loadRealFonts);

  late ProviderContainer container;

  Future<LibraryRig> pump(
    WidgetTester tester, {
    _Service? service,
    _Downloads? downloads,
    ValueNotifier<bool>? seen,
    bool phone = false,
  }) async {
    final rig = await pumpLibrary(
      tester,
      Builder(
        builder: (context) => PageOpener(
          open: (_) {},
          sidebar: !phone,
          child: ValueListenableBuilder(
            valueListenable: seen ?? ValueNotifier(true),
            builder: (_, on, child) => TickerMode(enabled: on, child: child!),
            child: const LibraryList(category: LibrarySortCategory.songs),
          ),
        ),
      ),
      service: service ?? _Service(),
      downloads: downloads,
      size: phone ? const Size(390, 844) : const Size(1100, 900),
    );
    container = ProviderScope.containerOf(
      tester.element(find.byType(LibraryList)),
    );
    return rig;
  }

  Future<void> press(
    WidgetTester tester,
    int i, [
    LogicalKeyboardKey? key,
  ]) async {
    if (key != null) await tester.sendKeyDownEvent(key);
    await tester.tap(find.text('Song $i'));
    if (key != null) await tester.sendKeyUpEvent(key);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  List<String> picked() => [
    for (final t in container.read(trackSelectionProvider).tracks) t.id,
  ];

  testWidgets('Ctrl picks one, Shift up to one, a press then lets go', (
    tester,
  ) async {
    final rig = await pump(tester);
    await press(tester, 4, LogicalKeyboardKey.controlLeft);
    expect(find.text('1 song'), findsOneWidget);
    await press(tester, 1, LogicalKeyboardKey.shiftLeft);
    expect(picked(), ['s1', 's2', 's3', 's4']);
    await press(tester, 2);
    expect(picked(), ['s1', 's3', 's4']);
    expect(rig.plays, isEmpty);
    final row = tester.widget<TrackRow>(find.byType(TrackRow).at(3));
    expect(row.chosen, isTrue);
  });

  testWidgets('Play plays them in the order of the list, and lets them go', (
    tester,
  ) async {
    final rig = await pump(tester);
    await press(tester, 5, LogicalKeyboardKey.controlLeft);
    await press(tester, 2);
    await tester.tap(
      find.descendant(
        of: find.byType(SelectionActions),
        matching: find.text('Play'),
      ),
    );
    await settle(tester);
    expect(rig.plays.single.$1, ['s2', 's5']);
    expect(find.byType(SelectionActions), findsNothing);
    // A plain press plays again.
    await press(tester, 3);
    expect(rig.plays, hasLength(2));
  });

  testWidgets('Download asks for each', (tester) async {
    final downloads = _Downloads();
    await pump(tester, downloads: downloads);
    await press(tester, 0, LogicalKeyboardKey.controlLeft);
    await press(tester, 1);
    await tester.tap(find.text('Download'));
    await settle(tester);
    expect(downloads.asked, ['s0', 's1']);
  });

  for (final refuse in [false, true]) {
    testWidgets('they are added to a playlist${refuse ? ', or it says' : ''}', (
      tester,
    ) async {
      final service = _Service()..refuse = refuse;
      await pump(tester, service: service);
      await press(tester, 0, LogicalKeyboardKey.controlLeft);
      await press(tester, 1);
      await tester.tap(find.text('Add to playlist'));
      await settle(tester);
      await tester.tap(find.text('Evening'));
      await settle(tester);
      await tester.tap(find.text('Add').last);
      await settle(tester);
      if (refuse) {
        expect(find.textContaining('refused'), findsNothing);
      } else {
        expect(service.added.single.$1, 'p1');
        expect(service.added.single.$2, ['s0', 's1']);
      }
      await tester.pump(const Duration(seconds: 10));
      await settle(tester);
    });
  }

  testWidgets('the page out of sight lets them go', (tester) async {
    final seen = ValueNotifier(true);
    addTearDown(seen.dispose);
    await pump(tester, seen: seen);
    await press(tester, 0, LogicalKeyboardKey.controlLeft);
    seen.value = false;
    await tester.pump();
    expect(picked(), isEmpty);
  });

  testWidgets('on a phone the menu begins the choice, and presses go on', (
    tester,
  ) async {
    final rig = await pump(tester, phone: true);
    await tester.longPress(find.text('Song 2'));
    await settle(tester);
    await tester.tap(find.text('Select'));
    await settle(tester);
    await press(tester, 3);
    expect(picked(), ['s2', 's3']);
    expect(rig.plays, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Clear selection'));
    await settle(tester);
    expect(picked(), isEmpty);
    // No finger drags a row away.
    expect(find.byWidgetPredicate((w) => w is Draggable), findsNothing);
  });
}
