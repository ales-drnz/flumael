// A phone's cover, and its pill: a finger goes to the next track or the one
// before, as far as the queue, the room and the system leave it.

import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/open_player.dart';
import 'package:flumael/player/widgets/player/player_progress.dart';
import 'package:flumael/player/widgets/player/player_strip.dart';
import 'package:flumael/player/widgets/player/player_surface.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/player/widgets/player/track_deck.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/haptics.dart';
import 'player_harness.dart';

final _queue = [track('1'), track('2'), track('3')];

PlaybackSnapshot _at(int index, {bool hasNext = true}) => PlaybackSnapshot(
  playing: true,
  playWhenReady: true,
  processing: PlaybackProcessing.ready,
  queueIndex: index,
  hasNext: hasNext,
);

final _open = OpenPlayer(
  view: PlayerView.cover,
  onView: (_) {},
  onClose: () {},
  wide: false,
);

final _pill = Align(
  alignment: Alignment.bottomCenter,
  child: SizedBox(
    height: PlayerStrip.height,
    child: PlayerStrip(onOpen: () {}),
  ),
);

/// Slowly, so that how far it goes decides.
Future<void> _swipe(WidgetTester tester, double dx, {double? from}) async {
  final deck = tester.getRect(find.byType(TrackDeck));
  final g = await tester.startGesture(
    Offset(from ?? deck.center.dx, deck.top + deck.height / 2),
  );
  for (var i = 0; i < 20; i++) {
    await g.moveBy(Offset(dx / 20, 0));
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 200));
  await g.up();
  await tester.pump();
}

double _coverX(WidgetTester tester) =>
    tester.getTopLeft(find.bySemanticsLabel(RegExp('Album cover')).first).dx;

Future<PlayerHarness> _pump(
  WidgetTester tester, {
  Widget? child,
  int index = 1,
  bool hasNext = true,
  bool reduceMotion = false,
  RoomControls controls = const RoomControls(),
}) => pumpPlayer(
  tester,
  child ?? _open,
  current: _queue[index],
  queue: _queue,
  snapshot: _at(index, hasNext: hasNext),
  reduceMotion: reduceMotion,
  overrides: [roomControlsProvider.overrideWithValue(controls)],
);

void main() {
  for (final (name, child, far) in [
    ('the cover', _open, 200.0),
    ('the pill', _pill, 150.0),
  ]) {
    testWidgets('$name: on, back, and not far enough', (tester) async {
      final h = await _pump(tester, child: child);
      await _swipe(tester, -40);
      await tester.pump(const Duration(seconds: 2));
      expect(h.player.calls, isEmpty);
      await _swipe(tester, -far);
      expect(h.player.calls, ['skip 2']);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      // The one before, wherever the playing one is: never its start.
      await _swipe(tester, far);
      expect(h.player.calls, ['skip 2', 'skip 0']);
      await unmount(tester);
    });
  }

  testWidgets("the pill's line goes with its track", (tester) async {
    await _pump(tester, child: _pill);
    final g = await tester.startGesture(
      tester.getCenter(find.byType(TrackDeck)),
    );
    await g.moveBy(const Offset(-20, 0));
    await tester.pump();
    await g.moveBy(const Offset(-100, 0));
    await tester.pump();
    final lines = find.byType(PlayerLine);
    expect(lines, findsNWidgets(2));
    final covers = find.descendant(
      of: find.byType(TrackDeck),
      matching: find.byType(TrackCover),
    );
    for (final cover in covers.evaluate()) {
      for (final line in lines.evaluate()) {
        final (a, b) = (
          tester.getRect(find.byWidget(cover.widget)),
          tester.getRect(find.byWidget(line.widget)),
        );
        expect(a.right <= b.left || a.left >= b.right, isTrue);
      }
    }
    await g.up();
    await tester.pump(const Duration(seconds: 2));
    await unmount(tester);
  });

  testWidgets('the names go with the cover, and two are never seen at once', (
    tester,
  ) async {
    await _pump(tester);
    double seen(String title) {
      final name = find.descendant(
        of: find.byType(PlayingTitle),
        matching: find.text(title),
      );
      if (name.evaluate().isEmpty) return 0;
      return tester
          .widgetList<Opacity>(
            find.ancestor(of: name, matching: find.byType(Opacity)),
          )
          .fold(1, (all, o) => all * o.opacity);
    }

    double x(String title) => tester
        .getTopLeft(
          find.descendant(
            of: find.byType(PlayingTitle),
            matching: find.text(title),
          ),
        )
        .dx;

    final rest = x('Song 2');
    final g = await tester.startGesture(
      tester.getCenter(find.byType(TrackDeck)),
    );
    await g.moveBy(const Offset(-20, 0));
    var least = 1.0;
    for (var i = 0; i < 17; i++) {
      await g.moveBy(const Offset(-20, 0));
      await tester.pump();
      final (old, next) = (seen('Song 2'), seen('Song 3'));
      expect(old == 0 || next == 0, isTrue, reason: 'at step $i');
      least = old + next < least ? old + next : least;
      expect(x('Song 2'), lessThan(rest));
      expect(x('Song 3'), greaterThan(rest));
    }
    expect(least, lessThan(0.1));
    expect(seen('Song 3'), greaterThan(0.5));
    await g.up();
    await tester.pump(const Duration(seconds: 2));
    await unmount(tester);
  });

  testWidgets("a new track's line starts empty, not where the last one was", (
    tester,
  ) async {
    final h = await _pump(tester, child: _pill);
    double line() {
      final line = tester.widget<PlayerLine>(find.byType(PlayerLine));
      return line.places[line.trackId]!;
    }

    h.position.value = const Duration(seconds: 100);
    await tester.pump();
    await tester.pump();
    expect(line(), greaterThan(0.3));
    h.current.value = _queue[2];
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(line(), 0);
    h.position.value = const Duration(seconds: 1);
    await tester.pump();
    await tester.pump();
    expect(line(), inExclusiveRange(0, 0.05));
    await tester.pump(const Duration(seconds: 2));
    await unmount(tester);
  });

  for (final reduced in [false, true]) {
    testWidgets('one tick each time letting go would change the track '
        '(reduced motion $reduced)', (tester) async {
      final ticks = haptics(tester);
      final h = await _pump(tester, reduceMotion: reduced);
      final g = await tester.startGesture(
        tester.getCenter(find.byType(TrackDeck)),
      );
      Future<void> by(double dx) async {
        await g.moveBy(Offset(dx, 0));
        await tester.pump(const Duration(milliseconds: 100));
      }

      await by(-20);
      await by(-60);
      expect(ticks, isEmpty);
      await by(-100);
      expect(ticks, ['HapticFeedbackType.lightImpact']);
      await by(-20);
      expect(ticks, hasLength(1));
      await by(120);
      expect(ticks, hasLength(1));
      await by(-120);
      expect(ticks, hasLength(2));
      await tester.pump(const Duration(milliseconds: 200));
      await g.up();
      await tester.pump();
      expect(h.player.calls, ['skip 2']);
      expect(ticks, hasLength(2));
      await tester.pump(const Duration(seconds: 2));
      await unmount(tester);
    });
  }

  group('the colour', () {
    const colours = {
      'a1': Color(0xFFB0402A),
      'a2': Color(0xFF2A7CB0),
      'a3': Color(0xFF3F8F4C),
    };
    final queue = [for (var i = 1; i <= 3; i++) track('$i', albumId: 'a$i')];

    Future<(PlayerHarness, List<Color>)> pump(
      WidgetTester tester, {
      Set<String> unknown = const {},
    }) async {
      final seen = <Color>[];
      final h = await pumpPlayer(
        tester,
        PlayerSurface(
          child: Stack(
            children: [
              _open,
              Builder(
                builder: (context) {
                  seen.add(FlumaelTokens.of(context).ground);
                  return const SizedBox();
                },
              ),
            ],
          ),
        ),
        current: queue[1],
        queue: queue,
        snapshot: _at(1),
        server: 's1',
        overrides: [
          fieldColorOfProvider.overrideWith((ref, artwork) {
            final album = (artwork as SingleArtworkRef?)?.itemId;
            return unknown.contains(album) ? null : colours[album];
          }),
        ],
      );
      await tester.pump(const Duration(seconds: 1));
      seen.clear();
      return (h, seen);
    }

    Color field(String album) =>
        FlumaelTokens.field(colours[album]!, Brightness.light).ground;

    Future<TestGesture> pull(WidgetTester tester, double dx) async {
      final g = await tester.startGesture(
        tester.getCenter(find.byType(TrackDeck)),
      );
      for (var i = 0; i < 40; i++) {
        await g.moveBy(Offset(dx / 40, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      return g;
    }

    testWidgets('goes with the cover under the finger, in few steps, and back '
        'with it', (tester) async {
      final (_, seen) = await pump(tester);
      final g = await pull(tester, -200);
      expect(seen.length, inInclusiveRange(3, 5));
      expect(
        seen.last,
        FlumaelTokens.onField(
          Color.lerp(field('a2'), field('a3'), seen.length / 8)!,
        ).ground,
      );
      await g.moveBy(const Offset(190, 0));
      await tester.pump(const Duration(milliseconds: 100));
      await g.up();
      await tester.pumpAndSettle();
      expect(seen.last, field('a2'));
      await unmount(tester);
    });

    testWidgets('has arrived with the next cover', (tester) async {
      final (h, seen) = await pump(tester);
      final g = await pull(tester, -200);
      await g.up();
      await tester.pump(const Duration(milliseconds: 50));
      h.current.value = queue[2];
      h.player.publish(_at(2));
      await tester.pumpAndSettle();
      expect(seen.last, field('a3'));
      // One way, step by step: it never went back to start again.
      expect(seen.length, lessThanOrEqualTo(PlayerSurface.steps));
      expect(seen.toSet().length, seen.length);
      await unmount(tester);
    });

    testWidgets('goes with it from the buttons too', (tester) async {
      final (h, seen) = await pump(tester);
      h.player.publish(_at(2));
      h.current.value = queue[2];
      await tester.pumpAndSettle();
      expect(seen.last, field('a3'));
      expect(seen.length, lessThanOrEqualTo(PlayerSurface.steps));
      await unmount(tester);
    });

    testWidgets('waits for the track where the next one is not known', (
      tester,
    ) async {
      final (_, seen) = await pump(tester, unknown: {'a3'});
      final g = await pull(tester, -200);
      expect(seen, isEmpty);
      await g.up();
      await unmount(tester);
    });
  });

  testWidgets('a flick is felt as it changes the track', (tester) async {
    final ticks = haptics(tester);
    final h = await _pump(tester);
    await tester.fling(find.byType(TrackDeck), const Offset(-90, 0), 2000);
    expect(h.player.calls, ['skip 2']);
    expect(ticks, hasLength(1));
    await tester.pump(const Duration(seconds: 2));
    await unmount(tester);
  });

  testWidgets('nothing is felt where nothing would change', (tester) async {
    final ticks = haptics(tester);
    // No track that way.
    var h = await _pump(tester, index: 2, hasNext: false);
    await _swipe(tester, -300);
    await tester.pump(const Duration(seconds: 2));
    expect(ticks, isEmpty);
    await unmount(tester);

    // Changed by the queue, not by a finger.
    h = await _pump(tester);
    h.player.publish(_at(2));
    h.current.value = _queue[2];
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(ticks, isEmpty);
    await unmount(tester);
  });

  testWidgets('it lands on the track it uncovered', (tester) async {
    final h = await _pump(tester);
    final rest = _coverX(tester);
    await _swipe(tester, -200);
    h.player.publish(_at(2));
    h.current.value = _queue[2];
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('Album cover: Song 2'), findsNothing);
    expect(find.bySemanticsLabel('Album cover: Song 3'), findsOneWidget);
    expect(_coverX(tester), rest);
    await unmount(tester);
  });

  testWidgets('out of sight, or drawn elsewhere, it goes nowhere', (
    tester,
  ) async {
    var seen = false;
    var still = false;
    late StateSetter set;
    double x() => tester.getTopLeft(find.text('here')).dx;
    final h = await _pump(
      tester,
      child: StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return TickerMode(
            enabled: seen,
            child: TrackDeck(
              still: () => still,
              builder: (_, _, here) => Text(here ? 'here' : 'there'),
            ),
          );
        },
      ),
    );
    final rest = x();
    Future<void> goTo(int index) async {
      h.player.publish(_at(index));
      h.current.value = _queue[index];
      await tester.pump();
      await tester.pump();
    }

    await goTo(2);
    expect(x(), rest);
    set(() => seen = true);
    await tester.pump();
    expect(x(), rest);
    still = true;
    await goTo(1);
    expect(x(), rest);
    still = false;
    await goTo(2);
    expect(x(), greaterThan(rest + 100));
    await unmount(tester);
  });

  testWidgets('one that takes another\'s place goes on from where it is', (
    tester,
  ) async {
    final slide = DeckSlide();
    var second = false;
    late StateSetter set;
    Widget named(String name) => Text(name);
    final h = await _pump(
      tester,
      child: StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return Stack(
            fit: StackFit.expand,
            children: [
              TrackDeck(
                gives: slide,
                builder: (_, _, here) => named(here ? 'first' : ''),
              ),
              if (second)
                TrackDeck(
                  takes: slide,
                  builder: (_, _, here) => named(here ? 'second' : ''),
                ),
            ],
          );
        },
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    h.player.publish(_at(2));
    h.current.value = _queue[2];
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    set(() => second = true);
    await tester.pump();
    double x(String name) => tester.getTopLeft(find.text(name)).dx;
    expect(x('first'), greaterThan(20));
    expect(x('second'), moreOrLessEquals(x('first'), epsilon: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(x('second'), 0);
    await unmount(tester);
  });

  group('a second swipe before the player is on the first\'s track', () {
    late double rest;
    Future<PlayerHarness> twice(WidgetTester tester) async {
      final h = await _pump(tester, index: 0);
      rest = _coverX(tester);
      for (var i = 0; i < 2; i++) {
        await tester.fling(find.byType(TrackDeck), const Offset(-90, 0), 2000);
        await tester.pump(const Duration(milliseconds: 80));
      }
      return h;
    }

    testWidgets('is two tracks, and the first is not shown again', (
      tester,
    ) async {
      final h = await twice(tester);
      expect(h.player.calls, ['skip 1', 'skip 2']);
      expect(find.bySemanticsLabel('Album cover: Song 1'), findsNothing);
      final x = _coverX(tester);
      // The player goes through the one between.
      h.player.publish(_at(1));
      h.current.value = _queue[1];
      await tester.pump();
      expect(_coverX(tester), x);
      h.player.publish(_at(2));
      h.current.value = _queue[2];
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(find.bySemanticsLabel('Album cover: Song 3'), findsOneWidget);
      expect(_coverX(tester), rest);
      await unmount(tester);
    });

    testWidgets('goes back to what plays when neither comes', (tester) async {
      await twice(tester);
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.bySemanticsLabel('Album cover: Song 1'), findsOneWidget);
      expect(_coverX(tester), rest);
      await unmount(tester);
    });

    testWidgets('stops at the last track', (tester) async {
      final h = await _pump(tester);
      for (var i = 0; i < 2; i++) {
        await tester.fling(find.byType(TrackDeck), const Offset(-90, 0), 2000);
        await tester.pump(const Duration(milliseconds: 80));
      }
      expect(h.player.calls, ['skip 2']);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      await unmount(tester);
    });
  });

  testWidgets('a swipe while the last one still settles is another', (
    tester,
  ) async {
    final h = await _pump(tester, index: 0);
    await tester.fling(find.byType(TrackDeck), const Offset(-90, 0), 2000);
    h.player.publish(_at(1));
    h.current.value = _queue[1];
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    await tester.fling(find.byType(TrackDeck), const Offset(-90, 0), 2000);
    expect(h.player.calls, ['skip 1', 'skip 2']);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    await unmount(tester);
  });

  testWidgets('one that never comes gives its place back', (tester) async {
    await _pump(tester);
    final rest = _coverX(tester);
    await _swipe(tester, -200);
    await tester.pump(const Duration(milliseconds: 800));
    expect(_coverX(tester), lessThan(rest - 100));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(_coverX(tester), rest);
    await unmount(tester);
  });

  testWidgets('at the ends it gives a little, and plays nothing', (
    tester,
  ) async {
    final h = await _pump(tester, index: 0);
    await _swipe(tester, 200);
    expect(h.player.calls, isEmpty);
    await unmount(tester);
    final last = await _pump(tester, index: 2, hasNext: false);
    await _swipe(tester, -200);
    expect(last.player.calls, isEmpty);
    await unmount(tester);
  });

  testWidgets('a queue that repeats goes on from its first', (tester) async {
    final h = await _pump(tester, index: 2);
    await _swipe(tester, -200);
    expect(h.player.calls, ['skip 0']);
    await unmount(tester);
  });

  testWidgets('under reduce motion nothing moves, and it still plays', (
    tester,
  ) async {
    final h = await _pump(tester, reduceMotion: true);
    final rest = _coverX(tester);
    final g = await tester.startGesture(const Offset(195, 200));
    for (var i = 0; i < 20; i++) {
      await g.moveBy(const Offset(-10, 0));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_coverX(tester), rest);
    }
    await g.up();
    await tester.pump();
    expect(h.player.calls, ['skip 2']);
    h.player.publish(_at(2));
    h.current.value = _queue[2];
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(_coverX(tester), rest);
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('Album cover: Song 3'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a guest moves it only when the host lets them choose', (
    tester,
  ) async {
    final h = await _pump(
      tester,
      controls: const RoomControls(
        guest: true,
        permissions: RoomPermissions(queue: true, add: true),
      ),
    );
    final rest = _coverX(tester);
    await _swipe(tester, -200);
    expect(h.player.calls, isEmpty);
    expect(_coverX(tester), rest);
    await unmount(tester);
    final may = await _pump(
      tester,
      controls: const RoomControls(
        guest: true,
        permissions: RoomPermissions(control: true),
      ),
    );
    await _swipe(tester, -200);
    expect(may.player.calls, ['skip 2']);
    await unmount(tester);
  });

  testWidgets('from the window\'s side the finger is the system\'s', (
    tester,
  ) async {
    final h = await _pump(tester);
    await _swipe(tester, -200, from: 380);
    await _swipe(tester, 200, from: 10);
    expect(h.player.calls, isEmpty);
    // As wide as the system says.
    tester.view.systemGestureInsets = const FakeViewPadding(left: 60);
    await tester.pump();
    await _swipe(tester, 200, from: 50);
    expect(h.player.calls, isEmpty);
    await _swipe(tester, 200, from: 70);
    expect(h.player.calls, ['skip 0']);
    await unmount(tester);
  });

  test('left for the one before, until it plays again', () {
    final c = ProviderContainer.test();
    final left = c.read(leftBackwardsProvider.notifier)..leave('2');
    left.playing('1');
    expect(c.read(leftBackwardsProvider), '2');
    left.playing('2');
    expect(c.read(leftBackwardsProvider), isNull);
  });

  test('which way the queue went', () {
    final [a, b, c] = _queue;
    expect(queueDirection(_queue, 1, a, b), 1);
    expect(queueDirection(_queue, 0, b, a), -1);
    expect(queueDirection(_queue, 0, c, a), 1, reason: 'round its end');
    expect(queueDirection([a, b], 1, a, b), 1);
    expect(queueDirection([a, b], 0, b, a), 1, reason: 'round its end');
    expect(queueDirection([a, b], 0, b, a, back: true), -1);
    expect(queueDirection(_queue, 0, track('9'), a), 0, reason: 'another');
    expect(queueDirection(_queue, 0, null, a), 0);
  });
}
