// A phone's sheet on its way: one name and one Play go from under the cover
// to the header, and answer all the while.

import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/widgets/player/open_player.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/player/widgets/player/player_queue.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/player/widgets/player/track_deck.dart';
import 'package:flumael/player/widgets/player/track_travel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/rebuilds.dart';
import '../helpers/turned_round.dart';
import 'player_harness.dart';

class _Held extends StatefulWidget {
  const _Held();

  @override
  State<_Held> createState() => _HeldState();
}

class _HeldState extends State<_Held> {
  PlayerView view = PlayerView.cover;

  void show(PlayerView v) => setState(() => view = v);

  @override
  Widget build(BuildContext context) =>
      OpenPlayer(view: view, onView: show, onClose: () {}, wide: false);
}

final _queue = [track('1'), track('2'), track('3')];

/// The middle of where a press reaches [target].
Offset _reachOf(WidgetTester tester, Finder target) {
  final box = tester.renderObject(target);
  final at = [
    for (var y = 4.0; y < 844; y += 8)
      for (var x = 4.0; x < 390; x += 8)
        if (tester
            .hitTestOnBinding(Offset(x, y))
            .path
            .any((e) => e.target == box))
          Offset(x, y),
  ];
  expect(at, isNotEmpty, reason: 'out of reach');
  return at.reduce((a, b) => a + b) / at.length.toDouble();
}

Future<TestGesture> _halfUp(WidgetTester tester) async {
  final g = await tester.startGesture(
    tester.getCenter(find.text('Next: Song 2')),
  );
  for (var i = 0; i < 16; i++) {
    await g.moveBy(const Offset(0, -20));
    await tester.pump(const Duration(milliseconds: 100));
  }
  return g;
}

Finder _play({required bool open}) => open
    ? find.descendant(
        of: find.byType(PlayerTransport),
        matching: find.byType(PlayButton),
      )
    : find.byWidgetPredicate((w) => w is PlayButton && w.round);

void main() {
  testWidgets('held halfway, Play answers where it is, and only there', (
    tester,
  ) async {
    final h = await pumpPlayer(
      tester,
      const _Held(),
      current: _queue[0],
      queue: _queue,
    );
    final open = _play(open: true);
    final rest = tester.getCenter(open);
    final g = await _halfUp(tester);
    final now = _reachOf(tester, open);
    expect(now.dy, lessThan(rest.dy - 100));
    expect(now.dx, greaterThan(rest.dx + 10));
    await tester.tapAt(now, pointer: 9);
    expect(h.player.calls, ['play']);
    // Where the header's will be there is nothing yet.
    final header = tester.getCenter(_play(open: false));
    await tester.tapAt(header, pointer: 9);
    expect(h.player.calls, ['play']);
    await g.up();
    await tester.pumpAndSettle();
    expect(find.byType(TravellingTrack), findsNothing);
    await unmount(tester);
  });

  testWidgets('on its way up, a press is the header\'s', (tester) async {
    final h = await pumpPlayer(
      tester,
      const _Held(),
      current: _queue[0],
      queue: _queue,
    );
    await tester.tap(find.text('Next: Song 2'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byType(TravellingTrack), findsOneWidget);
    await tester.tapAt(_reachOf(tester, _play(open: false)));
    expect(h.player.calls, ['play']);
    // The name brings the cover back.
    final name = find.descendant(
      of: find.byWidgetPredicate(
        (w) =>
            w is TravelStop &&
            w.travel is SheetTravel &&
            w.end == TravelEnd.toNames,
      ),
      matching: find.text('Song 1'),
    );
    await tester.tapAt(_reachOf(tester, name));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerQueue), findsNothing);
    await unmount(tester);
  });

  testWidgets('Play keeps its ring on the way', (tester) async {
    await pumpPlayer(
      tester,
      const _Held(),
      current: _queue[0],
      queue: _queue,
      snapshot: buffering,
    );
    await tester.pump(PlayButton.loadingDelay);
    final travelling = find.descendant(
      of: find.byType(TravellingTrack),
      matching: find.byType(PlayRing),
    );
    expect(travelling, findsNothing);
    final g = await _halfUp(tester);
    expect(travelling, findsOneWidget);
    await g.up();
    await unmount(tester);
  });

  testWidgets('a track that changes on the way, and one with a long name', (
    tester,
  ) async {
    final h = await pumpPlayer(
      tester,
      const _Held(),
      current: _queue[0],
      queue: _queue,
      snapshot: playing,
    );
    final g = await _halfUp(tester);
    h.current.value = track(
      '2',
      title: 'Un posto al sole che nessuno conosce ancora, dal vivo',
    );
    h.player.publish(
      const PlaybackSnapshot(playing: true, playWhenReady: true, queueIndex: 1),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await g.up();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('the cover is one picture on its way, and small at its end', (
    tester,
  ) async {
    await pumpPlayer(tester, const _Held(), current: _queue[0], queue: _queue);
    await tester.pumpAndSettle();
    final cover = find.descendant(
      of: find.byType(TrackDeck),
      matching: find.byType(TrackCover),
    );
    double made() => tester.widget<TrackCover>(cover).size;
    double shown() => tester.getRect(cover).height;
    final open = made();
    expect(shown(), open);
    await tester.tap(find.text('Next: Song 2'));
    await tester.pump();
    final builds = await rebuildsDuring(
      () => pumpFrames(tester, const Duration(milliseconds: 100)),
    );
    expect(builds[TrackDeck], isNull);
    expect(made(), open);
    expect(shown(), inExclusiveRange(56, open));
    await tester.pumpAndSettle();
    expect((made(), shown()), (56, 56));
    await unmount(tester);
  });

  testWidgets('brought back down, the sheet goes back under the cover', (
    tester,
  ) async {
    await pumpPlayer(tester, const _Held(), current: _queue[0], queue: _queue);
    final g = await _halfUp(tester);
    for (var i = 0; i < 3; i++) {
      await g.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(tester.state<_HeldState>(find.byType(_Held)).view, PlayerView.cover);
    await unmount(tester);
  });

  for (final reduce in [false, true]) {
    testWidgets('the sheet called back half way '
        '${reduce ? 'is down at once' : 'keeps its speed'}', (tester) async {
      await pumpPlayer(
        tester,
        const _Held(),
        current: _queue[0],
        queue: _queue,
        reduceMotion: reduce,
      );
      final held = tester.state<_HeldState>(find.byType(_Held));
      double rise() => tester
          .widget<TravellingTrack>(find.byType(TravellingTrack))
          .travel
          .way
          .value;
      held.show(PlayerView.queue);
      await tester.pump();
      if (!reduce) {
        await tester.pump(const Duration(milliseconds: 50));
        await expectKeepsItsSpeed(
          tester,
          rise,
          () async => held.show(PlayerView.cover),
        );
      } else {
        held.show(PlayerView.cover);
      }
      await tester.pump();
      if (reduce) expect(find.byType(PlayerQueue), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(PlayerQueue), findsNothing);
      await unmount(tester);
    });
  }
}
