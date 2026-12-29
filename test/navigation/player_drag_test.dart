// The player follows the finger over its scrolling content: the list keeps
// the drag until it is at its top, then pulling down pulls the player
// closed.

import 'package:flumael/navigation/player_drag.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AnimationController expansion;
  late PlayerDrag drag;
  final settled = <(double, double)>[];

  Future<void> pump(WidgetTester tester, ScrollController scroll) async {
    expansion = AnimationController(vsync: tester, value: 1);
    addTearDown(expansion.dispose);
    settled.clear();
    drag = PlayerDrag(
      expansion: expansion,
      settle: (target, v) => settled.add((target, v)),
    )..travel = 400;
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationListener<ScrollNotification>(
          onNotification: drag.onScroll,
          child: PlayerScrollScope(
            drag: drag,
            child: ListView.builder(
              controller: scroll,
              itemCount: 60,
              itemBuilder: (_, i) => SizedBox(height: 50, child: Text('$i')),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('at the top, pulling down pulls the player', (tester) async {
    final scroll = ScrollController();
    await pump(tester, scroll);
    final g = await tester.startGesture(const Offset(200, 200));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(0, 22));
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(expansion.value, lessThan(0.6));
    expect(scroll.offset, 0);
    await g.up();
    await tester.pump();
    expect(settled.single.$1, 0, reason: 'past half: it closes');
  });

  testWidgets('a scrolled list keeps the drag; the player stays', (
    tester,
  ) async {
    final scroll = ScrollController(initialScrollOffset: 600);
    await pump(tester, scroll);
    final g = await tester.startGesture(const Offset(200, 200));
    for (var i = 0; i < 5; i++) {
      await g.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await g.up();
    await tester.pump();
    expect(expansion.value, 1);
    expect(scroll.offset, lessThan(600));
    expect(settled, isEmpty);
  });

  // Pulled down even slightly, the player goes down. Only a few pixels (a tap's
  // jitter) spring back.
  testWidgets('a slight slow pull closes it', (tester) async {
    final scroll = ScrollController();
    await pump(tester, scroll);
    final g = await tester.startGesture(const Offset(200, 200));
    for (var i = 0; i < 2; i++) {
      await g.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await g.up();
    await tester.pump();
    expect(settled.single.$1, 0);
  });

  testWidgets('a jitter of a few pixels springs back open', (tester) async {
    final scroll = ScrollController();
    await pump(tester, scroll);
    drag.dragBy(PlayerDrag.commitDistance - 1);
    drag.dragEnd(0);
    expect(settled.single.$1, 1);
  });

  testWidgets('a slow pull of a fifth of the travel closes it', (tester) async {
    final scroll = ScrollController();
    await pump(tester, scroll);
    final g = await tester.startGesture(const Offset(200, 200));
    for (var i = 0; i < 5; i++) {
      await g.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await g.up();
    await tester.pump();
    expect(settled.single.$1, 0);
  });

  test('a light flick down closes it from where it began', () {
    final c = AnimationController(vsync: const TestVSync(), value: 1);
    double? target;
    PlayerDrag(expansion: c, settle: (t, _) => target = t)
      ..travel = 700
      ..dragBy(30) // 4 % of the travel: not enough alone
      ..dragEnd(300); // ~0.43 travel/s down: a light flick
    expect(target, 0);
    c.dispose();
  });

  test('a slow pull up from the closed player opens it', () {
    final c = AnimationController(vsync: const TestVSync(), value: 0);
    double? target;
    PlayerDrag(expansion: c, settle: (t, _) => target = t)
      ..travel = 700
      ..dragBy(-140) // 20 % up
      ..dragEnd(0);
    expect(target, 1);
    c.dispose();
  });

  // The player moves under the finger as it is pulled, as in the app. With
  // bouncing physics (iOS) a list that rubber-bands at its top leaves the
  // player only the damped remainder.
  for (final physics in const <ScrollPhysics>[
    ClampingScrollPhysics(),
    BouncingScrollPhysics(),
  ]) {
    testWidgets(
      'one pull from a scrolled list closes it (${physics.runtimeType})',
      (tester) async {
        final c = AnimationController(vsync: tester, value: 1);
        addTearDown(c.dispose);
        final targets = <double>[];
        final d = PlayerDrag(expansion: c, settle: (t, _) => targets.add(t))
          ..travel = 600;
        final scroll = ScrollController(initialScrollOffset: 150);
        addTearDown(scroll.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: AnimatedBuilder(
              animation: c,
              builder: (_, child) => Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 600 * (1 - c.value),
                    height: 600,
                    child: child!,
                  ),
                ],
              ),
              child: NotificationListener<ScrollNotification>(
                onNotification: d.onScroll,
                child: ScrollConfiguration(
                  behavior: const ScrollBehavior().copyWith(physics: physics),
                  child: PlayerScrollScope(
                    drag: d,
                    child: ListView.builder(
                      controller: scroll,
                      itemCount: 60,
                      itemBuilder: (_, i) =>
                          SizedBox(height: 50, child: Text('$i')),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final g = await tester.startGesture(const Offset(200, 100));
        for (var i = 0; i < 25; i++) {
          await g.moveBy(const Offset(0, 20));
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(scroll.offset, 0, reason: 'no rubber band at the top');
        expect(c.value, lessThan(0.5));
        await g.up();
        await tester.pump();
        expect(targets.single, 0);
      },
    );
  }

  test('a fling decides on its own', () {
    final c = AnimationController(vsync: const TestVSync(), value: 0.7);
    double? target;
    PlayerDrag(expansion: c, settle: (t, _) => target = t)
      ..travel = 400
      ..dragEnd(1000); // down, fast
    expect(target, 0);
    c.dispose();
  });

  // Taken back: more than a hand's tremble from the farthest point.
  for (final (from, way) in [(1.0, 1.0), (0.0, -1.0)]) {
    double? release(List<double> moves, {double velocity = 0}) {
      final c = AnimationController(vsync: const TestVSync(), value: from);
      double? target;
      final d = PlayerDrag(expansion: c, settle: (t, _) => target = t)
        ..travel = 700;
      for (final dy in moves) {
        d.dragBy(dy * way);
      }
      d.dragEnd(velocity * way);
      c.dispose();
      return target;
    }

    final name = from == 1 ? 'open' : 'closed';
    test('from $name, a drag brought back goes back to where it was', () {
      expect(release([300, -30]), from);
      expect(release([60, -30]), from);
    });

    test('from $name, a small step back still goes on', () {
      expect(release([300, -20]), 1 - from);
      expect(release([300, -30, 30]), 1 - from, reason: 'and on again');
    });

    test('from $name, a flick wins over the way back', () {
      expect(release([300, -30], velocity: 400), 1 - from);
      expect(release([300, -5], velocity: -400), from);
    });
  }

  test('a tap leaves the player on its way, a drag given up does not', () {
    final c = AnimationController(vsync: const TestVSync(), value: 0.8);
    final targets = <double>[];
    final d = PlayerDrag(expansion: c, settle: (t, _) => targets.add(t))
      ..travel = 700
      ..dragCancel();
    expect(targets, isEmpty);
    d
      ..dragBy(2)
      ..dragCancel();
    expect(targets, [1]);
    c.dispose();
  });

  test('one drag does not remember the one before', () {
    final c = AnimationController(vsync: const TestVSync(), value: 1);
    final targets = <double>[];
    final d = PlayerDrag(expansion: c, settle: (t, _) => targets.add(t))
      ..travel = 700
      ..dragBy(300)
      ..dragBy(-100)
      ..dragEnd(0);
    c.value = 1;
    d
      ..dragBy(40)
      ..dragEnd(0);
    expect(targets, [1, 0]);
    c.dispose();
  });

  testWidgets('pulled over its list and back up, it stays open', (
    tester,
  ) async {
    final scroll = ScrollController();
    await pump(tester, scroll);
    final g = await tester.startGesture(const Offset(200, 200));
    for (final dy in [40.0, 40.0, 40.0, -20.0, -20.0]) {
      await g.moveBy(Offset(0, dy));
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(expansion.value, lessThan(1));
    expect(scroll.offset, 0, reason: 'the finger moves the player alone');
    await g.up();
    await tester.pump();
    expect(settled.single.$1, 1);
  });

  testWidgets('once the player is back up, the list goes with the finger', (
    tester,
  ) async {
    final scroll = ScrollController();
    await pump(tester, scroll);
    final g = await tester.startGesture(const Offset(200, 200));
    for (final dy in [40.0, 40.0, -30.0, -30.0]) {
      await g.moveBy(Offset(0, dy));
      await tester.pump(const Duration(milliseconds: 200));
    }
    final pulled = (1 - expansion.value) * 400;
    expect(scroll.offset, 0);
    await g.moveBy(Offset(0, -pulled - 25));
    await tester.pump();
    expect(expansion.value, 1);
    expect(scroll.offset, moreOrLessEquals(25, epsilon: 0.1));
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('thrown back up while pulled, only the player goes', (
    tester,
  ) async {
    final scroll = ScrollController();
    await pump(tester, scroll);
    final g = await tester.startGesture(const Offset(200, 200));
    var at = Duration.zero;
    for (final dy in [60.0, 60.0, 60.0, -15.0, -15.0, -15.0, -15.0]) {
      at += const Duration(milliseconds: 16);
      await g.moveBy(Offset(0, dy), timeStamp: at);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up(timeStamp: at);
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
    expect(settled.single.$1, 1);
    expect(settled.single.$2, greaterThan(0));
  });
}
