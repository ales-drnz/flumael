import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/dock_place.dart';
import 'package:flumael/shared/widgets/flumael/dock_ride.dart';
import 'package:flumael/shared/widgets/flumael/section_tabs.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';

const _frame = Duration(milliseconds: 16);
const _width = 336.0;

/// A dock that follows what is chosen in it.
class _Dock extends StatefulWidget {
  final int? selected;
  final Axis axis;
  final bool deaf;
  final List<int> heard;

  const _Dock({
    this.selected = 0,
    this.axis = Axis.horizontal,
    this.deaf = false,
    required this.heard,
  });

  @override
  State<_Dock> createState() => _DockState();
}

class _DockState extends State<_Dock> {
  late int? selected = widget.selected;

  void choose(int? place) => setState(() => selected = place);

  void _asked(int place) {
    widget.heard.add(place);
    if (!widget.deaf) choose(place);
  }

  @override
  Widget build(BuildContext context) => DockPill(
    axis: widget.axis,
    selected: selected,
    onDrag: _asked,
    tools: [
      for (var i = 0; i < 5; i++)
        DockPlace(
          name: 'place $i',
          selected: i == selected,
          onTap: () => _asked(i),
          glyph: (ink) => ColoredBox(
            color: ink,
            child: SizedBox.square(key: ValueKey('glyph $i'), dimension: 24),
          ),
        ),
    ],
  );
}

Future<List<int>> _pump(
  WidgetTester tester, {
  int? selected = 0,
  Axis axis = Axis.horizontal,
  bool reduce = false,
  bool deaf = false,
  TextDirection direction = TextDirection.ltr,
}) async {
  final heard = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: direction,
        child: MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: axis == Axis.horizontal ? _width : DockPill.height,
              child: _Dock(
                selected: selected,
                axis: axis,
                deaf: deaf,
                heard: heard,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return heard;
}

Finder _place(int i) =>
    find.byWidgetPredicate((w) => w is DockPlace && w.name == 'place $i');

/// The pill, wherever it is.
Rect _pill(WidgetTester tester) {
  final t = FlumaelTokens.of(tester.element(find.byType(DockPill)));
  final fills = find.byWidgetPredicate(
    (w) =>
        w is DecoratedBox &&
        w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).color?.withValues(alpha: 1) ==
            t.primary,
  );
  return tester.getRect(fills.last);
}

void main() {
  testWidgets('it slides to the place pressed, longer on its way, and never '
      'past it', (tester) async {
    await _pump(tester);
    final from = _pill(tester);
    expect(from, tester.getRect(_place(0)));
    await tester.tap(_place(4));
    var before = from;
    var longest = 0.0;
    do {
      await tester.pump(_frame);
      final now = _pill(tester);
      expect(now.left, greaterThanOrEqualTo(before.left - 0.01));
      expect(now.right, greaterThanOrEqualTo(before.right - 0.01));
      if (now.width > longest) longest = now.width;
      before = now;
    } while (tester.hasRunningAnimations);
    expect(longest, greaterThan(from.width * 1.35));
    expect(before, tester.getRect(_place(4)));
    expect(before.right, moreOrLessEquals(_width - DockPill.ring));
    expect(before.width, moreOrLessEquals(from.width));
  });

  testWidgets('pressed again and again, it goes on from where it is', (
    tester,
  ) async {
    final heard = await _pump(tester);
    var before = _pill(tester);
    for (final place in [3, 1, 4, 0, 2]) {
      await tester.tap(_place(place), warnIfMissed: false);
      for (var i = 0; i < 4; i++) {
        await tester.pump(_frame);
        final now = _pill(tester);
        // Never a jump, at any press.
        expect((now.center.dx - before.center.dx).abs(), lessThan(75));
        before = now;
      }
    }
    await tester.pumpAndSettle();
    expect(heard, [3, 1, 4, 0, 2]);
    expect(_pill(tester), tester.getRect(_place(2)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a glyph has the ink of what is under it', (tester) async {
    await _pump(tester);
    final t = FlumaelTokens.of(tester.element(find.byType(DockPill)));
    List<Color> inks(int i) => [
      for (final box in tester.widgetList<ColoredBox>(
        find.ancestor(
          of: find.byKey(ValueKey('glyph $i')),
          matching: find.byWidgetPredicate(
            (w) => w is ColoredBox && w.child?.key == ValueKey('glyph $i'),
          ),
        ),
      ))
        box.color,
    ];
    expect(inks(0), [t.onPrimary]);
    expect(inks(2), [t.onSurface]);
    await tester.tap(_place(4));
    var parted = false;
    do {
      await tester.pump(_frame);
      if (inks(2).length == 2) parted = true;
    } while (tester.hasRunningAnimations);
    expect(parted, isTrue, reason: 'it passes over the third');
    expect(inks(0), [t.onSurface]);
    expect(inks(2), [t.onSurface]);
    expect(inks(4), [t.onPrimary]);
  });

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('dragged by ${kind.name}, it follows and opens the place it '
        'is let go on', (tester) async {
      final felt = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') felt.add(call.arguments);
          return null;
        },
      );
      final heard = await _pump(tester);
      final from = _pill(tester);
      final finger = await tester.startGesture(from.center, kind: kind);
      final step =
          tester.getCenter(_place(4)).dx - tester.getCenter(_place(3)).dx;
      await finger.moveBy(Offset(step, 0));
      for (var i = 0; i < 20; i++) {
        await tester.pump(_frame);
      }
      final half = _pill(tester);
      expect(half.height, DockPill.place, reason: 'a pill, held too');
      expect(half.center.dx, greaterThan(from.center.dx + step * 0.7));
      expect(heard, isEmpty, reason: 'nothing opens before it is let go');
      expect(felt, hasLength(1));
      await finger.moveBy(Offset(step * 1.1, 0));
      await tester.pump(const Duration(milliseconds: 300));
      expect(felt, hasLength(2));
      await finger.up();
      await tester.pumpAndSettle();
      expect(heard, [2]);
      expect(_pill(tester), tester.getRect(_place(2)));
    });
  }

  testWidgets('dragged past the end it stays in the dock', (tester) async {
    final heard = await _pump(tester);
    final finger = await tester.startGesture(_pill(tester).center);
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(40, 0));
      await tester.pump(_frame);
      expect(
        _pill(tester).right,
        lessThanOrEqualTo(_width - DockPill.ring + 0.1),
      );
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(heard, [4]);
  });

  testWidgets('let go where it was, or taken away, it comes back', (
    tester,
  ) async {
    final heard = await _pump(tester);
    final rest = _pill(tester);
    var finger = await tester.startGesture(rest.center);
    await finger.moveBy(const Offset(21, 0));
    await tester.pump(const Duration(milliseconds: 200));
    await finger.up();
    await tester.pumpAndSettle();
    expect(_pill(tester), rest);
    finger = await tester.startGesture(rest.center);
    await finger.moveBy(const Offset(120, 0));
    await tester.pump(const Duration(milliseconds: 200));
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(_pill(tester), rest);
    expect(heard, isEmpty);
  });

  testWidgets('thrown, it goes on to the next place', (tester) async {
    final heard = await _pump(tester);
    Future<void> drag(Duration time) async {
      await tester.timedDragFrom(
        _pill(tester).center,
        // Less than half the way to the next.
        const Offset(28, 0),
        time,
        frequency: 120,
      );
      await tester.pumpAndSettle();
    }

    await drag(const Duration(milliseconds: 400));
    expect(heard, isEmpty);
    await drag(const Duration(milliseconds: 35));
    expect(heard, [1]);
  });

  testWidgets('what is between two places is of the nearer', (tester) async {
    for (final (axis, across) in [
      (Axis.horizontal, const Offset(0, 25)),
      (Axis.vertical, const Offset(25, 0)),
    ]) {
      final heard = await _pump(tester, axis: axis);
      final from = tester.getRect(_place(2));
      final to = tester.getRect(_place(3));
      final middle = Offset.lerp(from.center, to.center, 0.5)!;
      final step = (to.center - from.center) / 40;
      await tester.tapAt(middle - step);
      await tester.pumpAndSettle();
      expect(heard, [2]);
      await tester.tapAt(tester.getRect(_place(4)).center + across);
      await tester.pumpAndSettle();
      expect(heard, [2, 4], reason: 'to the edge of the dock');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a place nobody opens gives it back', (tester) async {
    final heard = await _pump(tester, deaf: true);
    final rest = _pill(tester);
    await tester.timedDrag(
      _place(0),
      const Offset(200, 0),
      const Duration(milliseconds: 400),
    );
    await tester.pumpAndSettle();
    expect(heard, hasLength(1));
    expect(_pill(tester), rest);
  });

  testWidgets('only the pill is taken: a drag elsewhere is not the dock\'s', (
    tester,
  ) async {
    final heard = await _pump(tester);
    final rest = _pill(tester);
    await tester.timedDrag(
      _place(3),
      const Offset(-120, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();
    expect(_pill(tester), rest);
    expect(heard, isEmpty);
  });

  testWidgets('right to left it goes with the finger too', (tester) async {
    final heard = await _pump(tester, direction: TextDirection.rtl);
    expect(_pill(tester).right, moreOrLessEquals(_width - DockPill.ring));
    await tester.timedDrag(
      _place(0),
      const Offset(-_width, 0),
      const Duration(milliseconds: 400),
    );
    await tester.pumpAndSettle();
    expect(heard, [4]);
    expect(_pill(tester).left, moreOrLessEquals(DockPill.ring));
  });

  testWidgets('upright, down and up', (tester) async {
    final heard = await _pump(tester, axis: Axis.vertical);
    await tester.timedDrag(
      _place(0),
      const Offset(0, 96),
      const Duration(milliseconds: 400),
    );
    await tester.pumpAndSettle();
    expect(heard, [2]);
    expect(_pill(tester), tester.getRect(_place(2)));
  });

  testWidgets('it comes and goes on its own place', (tester) async {
    await _pump(tester, selected: null);
    final state = tester.state<_DockState>(find.byType(_Dock));
    state.choose(3);
    await tester.pump();
    var before = 0.0;
    do {
      await tester.pump(_frame);
      if (!tester.hasRunningAnimations) break;
      final now = _pill(tester);
      expect(
        now.center.dx,
        moreOrLessEquals(tester.getCenter(_place(3)).dx, epsilon: 0.6),
      );
      expect(now.width, greaterThanOrEqualTo(before - 0.01));
      before = now.width;
    } while (true);
    expect(_pill(tester), tester.getRect(_place(3)));
    state.choose(null);
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).borderRadius ==
                BorderRadius.circular(DockPill.place / 2),
      ),
      findsNothing,
    );
  });

  testWidgets('under reduce motion it goes nowhere, and still follows a '
      'finger', (tester) async {
    final heard = await _pump(tester, reduce: true);
    await tester.tap(_place(4));
    await tester.pump();
    final there = tester.getRect(_place(4));
    expect(there.right, moreOrLessEquals(_width - DockPill.ring));
    while (tester.hasRunningAnimations) {
      expect(tester.getRect(_place(4)), there);
      expect(_pill(tester), there);
      await tester.pump(_frame);
    }
    await tester.timedDrag(
      _place(4),
      const Offset(-_width, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();
    expect(heard, [4, 0]);
    expect(_pill(tester), tester.getRect(_place(0)));
  });

  test('between closed and open its places are the ones at rest', () {
    for (final width in [200.0, 336.0]) {
      final rest = DockPill.measure(width, 4, 1);
      expect(DockPill.opening(width, 4, 1, 1), rest);
      expect(
        DockPill.opening(width, 4, 1, 0),
        DockPill.measure(width, 4, null),
      );
    }
  });

  testWidgets('a track says no pill with no places', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DockTrack(
          laid: (_, _) => const [],
          thickness: 40,
          across: 56,
          color: Colors.black,
          builder: (context, track) => Stack(children: track.pill()),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  group('the sections of a page', () {
    const names = ['Album', 'Artisti', 'Brani', 'Generi', 'Playlist'];
    setUpAll(loadRealFonts);

    Future<void> pump(
      WidgetTester tester, {
      required int selected,
      double width = 393,
      double text = 1,
      List<String> labels = names,
      bool reduce = false,
    }) async {
      tester.view.physicalSize = Size(width, 300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 300),
              textScaler: TextScaler.linear(text),
              disableAnimations: reduce,
            ),
            child: Scaffold(
              body: SectionTabs(
                labels: labels,
                selected: selected,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Rect pill(WidgetTester tester) {
      final color = FlumaelTokens.of(
        tester.element(find.byType(SectionTabs)),
      ).secondaryContainer;
      return tester.getRect(
        find
            .byWidgetPredicate(
              (w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).color?.withValues(alpha: 1) ==
                      color,
            )
            .last,
      );
    }

    testWidgets('are all in sight on a phone', (tester) async {
      const english = ['Albums', 'Artists', 'Songs', 'Genres', 'Playlists'];
      for (final labels in [names, english]) {
        for (final width in [360.0, 393.0]) {
          await pump(tester, selected: 0, width: width, labels: labels);
          final row = tester
              .state<ScrollableState>(find.byType(Scrollable))
              .position;
          expect(row.maxScrollExtent, closeTo(0, 0.01), reason: '$width');
          expect(tester.getRect(find.text(labels.last)).right, lessThan(width));
        }
      }
    });

    testWidgets('in large text the last in sight is cut inside its name', (
      tester,
    ) async {
      await pump(tester, selected: 0, text: 1.5);
      expect(
        [for (final n in names) tester.getRect(find.text(n))].where(
          (r) => r.left + r.width * 0.25 < 393 && r.left + r.width * 0.75 > 393,
        ),
        hasLength(1),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('one pill slides from one to the other', (tester) async {
      await pump(tester, selected: 0);
      final from = pill(tester);
      await pump(tester, selected: 2);
      await tester.pump(const Duration(milliseconds: 60));
      final going = pill(tester);
      expect(going.right, greaterThan(from.right));
      await tester.pumpAndSettle();
      final word = tester.getRect(find.text('Brani'));
      expect(pill(tester).center.dx, closeTo(word.center.dx, 0.6));
      expect(pill(tester).height, FlumaelTokens.controlM);
    });

    testWidgets('and goes nowhere under reduce motion', (tester) async {
      await pump(tester, selected: 0, reduce: true);
      await pump(tester, selected: 2, reduce: true);
      await tester.pump(const Duration(milliseconds: 16));
      final word = tester.getRect(find.text('Brani'));
      expect(pill(tester).center.dx, closeTo(word.center.dx, 0.6));
      await tester.pumpAndSettle();
    });
  });
}
