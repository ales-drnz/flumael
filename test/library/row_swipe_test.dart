// A track's row under a finger: what letting go does, and what it takes back.
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/widgets/library/row_swipe.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/recording_player.dart';
import '../player/player_harness.dart' show PlayerLibrary;
import 'library_harness.dart';

const _track = MediaEntity(
  id: 't1',
  name: 'Undertow',
  type: MediaItemType.song,
  artist: 'Neon Harbour',
);

class _Player extends RecordingPlayer {
  final calls = <String>[];
  bool _fail = false;

  @override
  Future<void> addAllToQueue(
    List<MediaEntity> tracks, {
    bool own = false,
  }) async {
    if (_fail) throw Exception('server down');
    calls.addAll([for (final t in tracks) 'add ${t.id}']);
  }

  @override
  Future<void> removeAdded(List<String> itemIds, {String? after}) async =>
      calls.add('back ${itemIds.single}');
}

void main() {
  late _Player player;

  Future<PlayerLibrary> pump(WidgetTester tester, {bool fail = false}) async {
    player = _Player();
    final library = PlayerLibrary(fail: fail);
    library.answer.complete();
    await pumpLibrary(
      tester,
      Align(
        alignment: Alignment.topCenter,
        child: TrackRow(track: _track, onTap: () {}),
      ),
      service: library,
      player: player,
      size: const Size(390, 844),
      overrides: [ownMusicServiceProvider.overrideWithValue(library)],
    );
    return library;
  }

  final row = find.byType(RowSwipe);

  bool favourite(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(row),
  ).read(favoritesRepositoryProvider).effectiveFavorite('t1');

  testWidgets('to the right it is queued, and Undo takes it back', (
    tester,
  ) async {
    await pump(tester);
    await tester.drag(row, const Offset(150, 0));
    await settle(tester);
    expect(player.calls, ['add t1']);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(player.calls, ['add t1', 'back t1']);
  });

  testWidgets('it starts from the ⋯ too', (tester) async {
    await pump(tester);
    final start = tester.getTopRight(row) + const Offset(-4, 30);
    await tester.dragFrom(start, const Offset(-150, 0));
    await settle(tester);
    expect(favourite(tester), isTrue);
    expect(find.text('Play next'), findsNothing);
  });

  testWidgets('to the left it is a favourite, and Undo takes it back', (
    tester,
  ) async {
    final library = await pump(tester);
    await tester.drag(row, const Offset(-150, 0));
    await settle(tester);
    expect(favourite(tester), isTrue);
    expect(find.text('Added to favourites'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(favourite(tester), isFalse);
    expect(library.favorites, [('t1', true), ('t1', false)]);
  });

  testWidgets('let go too soon it keeps its speed, and still acts on '
      'nothing', (tester) async {
    await pump(tester);
    double at() => tester.getTopLeft(find.text('Undertow')).dx;
    final home = at();
    final finger = await tester.startGesture(tester.getCenter(row));
    var time = Duration.zero;
    for (var i = 0; i < 8; i++) {
      time += const Duration(milliseconds: 16);
      await finger.moveBy(const Offset(6, 0), timeStamp: time);
      await tester.pump(const Duration(milliseconds: 16));
    }
    final let = at();
    expect(let, greaterThan(home));
    await finger.up(timeStamp: time);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(at(), greaterThan(let));
    await settle(tester);
    expect(at(), home);
    expect(player.calls, isEmpty);
  });

  testWidgets('a short pull only comes back, and so does a mouse', (
    tester,
  ) async {
    final library = await pump(tester);
    final home = tester.getRect(find.text('Undertow'));
    await tester.timedDrag(
      row,
      const Offset(80, 0),
      const Duration(milliseconds: 500),
    );
    await settle(tester);
    await tester.drag(
      row,
      const Offset(-150, 0),
      kind: PointerDeviceKind.mouse,
    );
    await settle(tester);
    expect(player.calls, isEmpty);
    expect(library.favorites, isEmpty);
    expect(tester.getRect(find.text('Undertow')), home);
  });

  testWidgets('caught beyond the threshold on its way back, it stays under '
      'the finger', (tester) async {
    await pump(tester);
    final home = tester.getTopLeft(find.text('Undertow')).dx;
    double dx() => tester.getTopLeft(find.text('Undertow')).dx - home;
    final g = await tester.startGesture(tester.getCenter(row));
    await g.moveBy(const Offset(20, 0));
    await g.moveBy(const Offset(144, 0));
    await tester.pump();
    expect(dx(), closeTo(96, 0.01));
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final at = dx();
    expect(at, inExclusiveRange(76, 96));
    final again = await tester.startGesture(tester.getCenter(row));
    await again.moveBy(const Offset(20, 0));
    await again.moveBy(const Offset(3, 0));
    await tester.pump();
    expect(dx(), closeTo(at + 1, 0.1));
    await again.up();
    await settle(tester);
  });

  testWidgets('a refused favourite is put back, and said', (tester) async {
    await pump(tester, fail: true);
    await tester.drag(row, const Offset(-150, 0));
    await settle(tester);
    expect(favourite(tester), isFalse);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text("The favourites weren't updated"), findsOneWidget);
  });

  testWidgets('a track that could not be queued is said too', (tester) async {
    await pump(tester);
    player._fail = true;
    await tester.drag(row, const Offset(150, 0));
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Nothing was added to the queue'), findsOneWidget);
  });
}
