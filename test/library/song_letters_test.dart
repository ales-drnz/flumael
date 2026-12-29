// The letters of the songs by name: where each starts, and the thumb that goes
// there on a phone without reading what is between.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/db_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/views/library/library_list.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import 'library_harness.dart';

class _Indexed extends DbMusicService {
  _Indexed(LocalMusicDatabase db)
    : super(db: db, serverId: 'a', indexingNotifier: LocalIndexingNotifier());

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// A thousand songs, a hundred for each of ten letters.
class _Songs extends NullMusicService {
  _Songs([this.total = 1000]);

  final int total;
  final starts = <int>[];
  int? failFrom;

  @override
  ServiceCapabilities get capabilities => const ServiceCapabilities();

  @override
  Future<int> getSongsCount() async => total;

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
    starts.add(startIndex);
    if (failFrom != null && startIndex >= failFrom!) throw Exception('gone');
    return [
      for (var i = startIndex; i < startIndex + limit && i < total; i++)
        MediaEntity(
          id: 's$i',
          name: '${String.fromCharCode(65 + i ~/ 100)} ${i % 100}',
          type: MediaItemType.song,
        ),
    ];
  }
}

class _Lettered extends _Songs implements LetteredLibrary {
  @override
  Future<List<LetterRun>> songLetters() async => [
    for (var i = 0; i < 10; i++)
      (letter: String.fromCharCode(65 + i), count: 100),
  ];
}

final _thumb = find.byKey(const ValueKey('letter-thumb'));

void main() {
  setUpAll(loadRealFonts);

  test('a name is filed under its first letter, anything else under #', () {
    expect(['abba', 'Élan', 'жизнь', '99', '(I)', '', ' x'].map(letterOf), [
      'A',
      'E',
      'Ж',
      '#',
      '#',
      '#',
      '#',
    ]);
  });

  test('an indexed library counts them in the order of its list', () async {
    final db = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final titles = [
      'zoo', 'Élan', '99', 'abba', 'Beta', '(I)', 'Alpha', 'beta', '{x}', //
    ];
    for (final (i, title) in titles.indexed) {
      for (final server in ['a', 'b']) {
        await db
            .into(db.localTracks)
            .insert(
              LocalTracksCompanion.insert(
                id: 't$i',
                serverId: server,
                filePath: '/f/$i',
                title: title,
                titleKey: Value(nameKey(title)),
              ),
            );
      }
    }
    final service = _Indexed(db);
    final letters = await service.songLetters();
    expect(letters, [
      (letter: '#', count: 2),
      (letter: 'A', count: 2),
      (letter: 'B', count: 2),
      (letter: 'E', count: 1),
      (letter: 'Z', count: 1),
      (letter: '#', count: 1),
    ]);
    // Each run is where it says in the list itself.
    final names = [
      for (final s in await service.getSongs(sortBy: SortField.name)) s.name,
    ];
    expect(letterRuns([for (final n in names) (n, 1)]), letters);
  });

  Future<LibraryRig> pump(
    WidgetTester tester,
    MusicService service, {
    Size size = const Size(390, 844),
  }) => pumpLibrary(
    tester,
    const LibraryList(category: LibrarySortCategory.songs),
    service: service,
    size: size,
  );

  Future<void> scrollABit(WidgetTester tester) async {
    await tester.drag(find.byType(TrackRow).at(3), const Offset(0, -200));
    await tester.pump();
  }

  testWidgets('dragged to a letter, the list is there, and only that is read', (
    tester,
  ) async {
    final songs = _Lettered();
    final rig = await pump(tester, songs);
    await scrollABit(tester);
    final drag = await tester.startGesture(tester.getCenter(_thumb));
    await drag.moveBy(const Offset(0, 30));
    await tester.pump();
    await drag.moveBy(const Offset(0, 420));
    await tester.pump();
    final letter = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .firstWhere((s) => s != null && RegExp(r'^[C-J]$').hasMatch(s))!;
    songs.starts.clear();
    await drag.up();
    await settle(tester);
    // The first of that letter at the top, and the pages round it.
    final first = (letter.codeUnitAt(0) - 65) * 100;
    expect(find.text('$letter 0'), findsOneWidget);
    expect(tester.getTopLeft(find.text('$letter 0')).dy, lessThan(80));
    expect(songs.starts.length, lessThanOrEqualTo(3));
    expect(songs.starts, contains(first));
    // A song there plays what is read round it, from itself.
    await tester.tap(find.text('$letter 0'));
    await tester.pump();
    final (queue, at) = rig.plays.single;
    expect(queue[at!], 's$first');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a page that cannot be read is said once', (tester) async {
    final songs = _Lettered()..failFrom = 100;
    await pump(tester, songs);
    await scrollABit(tester);
    await tester.drag(_thumb, const Offset(0, 500));
    await settle(tester);
    expect(find.text("Couldn't load the list"), findsOneWidget);
  });

  testWidgets('a screen reader goes from letter to letter', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, _Lettered());
    final node = tester.getSemantics(find.bySemanticsLabel('Letters'));
    expect(node.value, 'A');
    expect(node.increasedValue, 'B');
    for (final letter in ['B', 'C']) {
      tester.semantics.increase(find.semantics.byLabel('Letters'));
      await settle(tester);
      expect(find.text('$letter 0'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Letters')).value,
        letter,
      );
    }
    handle.dispose();
  });

  testWidgets('a list read to its end needs nobody to say its letters', (
    tester,
  ) async {
    await pump(tester, _Songs(130));
    expect(_thumb, findsNothing);
    for (var i = 0; i < 14; i++) {
      await tester.dragFrom(const Offset(200, 780), const Offset(0, -700));
      await settle(tester);
    }
    await tester.dragFrom(const Offset(200, 300), const Offset(0, 300));
    await settle(tester);
    expect(_thumb, findsOneWidget);
  });

  testWidgets('not on a wide page, nor where the letters are not known', (
    tester,
  ) async {
    await pump(tester, _Lettered(), size: const Size(1200, 844));
    expect(_thumb, findsNothing);
    final songs = _Songs();
    await pump(tester, songs);
    expect(_thumb, findsNothing);
    // And nothing is read to know them.
    expect(songs.starts, [0]);
  });
}
