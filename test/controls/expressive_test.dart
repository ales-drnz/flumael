import 'dart:math' as math;

// The parts the look is made of, as behaviour: springs that end, shapes that
// answer a press, groups that share a width, a wave that runs only while the
// music does, segments that know their place.

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/button_groups.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_slider.dart';
import 'package:flumael/shared/widgets/flumael/person_shape.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/turned_round.dart';

const _frame = Duration(milliseconds: 16);

Widget _app(Widget child, {bool reduce = false}) => MaterialApp(
  theme: AppTheme.light,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
    child: child!,
  ),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('a spring', () {
    test('ends on its target, well before the framework\'s', () {
      for (final spring in [
        FlumaelSprings.fast,
        FlumaelSprings.spatial,
        FlumaelSprings.calm,
        FlumaelSprings.effects,
      ]) {
        final run = ArrivingSpring(spring, from: 0, to: 100);
        var at = 0.0;
        while (!run.isDone(at)) {
          at += 0.001;
        }
        expect(run.x(at), 100);
        expect(run.dx(at), 0);
        expect(at, lessThan(1.2));
        // Once over it stays over: nothing seen is left out.
        final whole = SpringSimulation(spring, 0, 100, 0);
        for (var t = at; t < at + 1; t += 0.004) {
          expect((whole.x(t) - 100).abs(), lessThan(1), reason: '$t');
        }
      }
    });

    testWidgets('moves on a change, is there under reduce motion', (
      tester,
    ) async {
      for (final reduce in [false, true]) {
        Widget at(double v) => _app(
          SpringTo.number(
            value: v,
            builder: (_, v, _) => SizedBox(key: const Key('b'), width: v),
          ),
          reduce: reduce,
        );
        double width() => tester.getSize(find.byKey(const Key('b'))).width;
        await tester.pumpWidget(at(100));
        expect(tester.hasRunningAnimations, isFalse);
        await tester.pumpWidget(at(200));
        await tester.pump(_frame);
        expect(width(), reduce ? 200 : inExclusiveRange(100, 200));
        await tester.pumpAndSettle();
        expect(width(), 200);
        await tester.pumpWidget(const SizedBox());
      }
    });

    Widget number(double v, {bool reduce = false}) => _app(
      SpringTo.number(
        value: v,
        spring: FlumaelSprings.calm,
        builder: (_, v, _) => SizedBox(key: const Key('b'), width: v),
      ),
      reduce: reduce,
    );
    double width(WidgetTester tester) =>
        tester.getSize(find.byKey(const Key('b'))).width;

    for (final (name, to) in [('back', 100.0), ('elsewhere', 60.0)]) {
      testWidgets('sent $name half way, keeps its speed', (tester) async {
        await tester.pumpWidget(number(100));
        await tester.pumpWidget(number(200));
        await tester.pump(const Duration(milliseconds: 40));
        await expectKeepsItsSpeed(
          tester,
          () => width(tester),
          () => tester.pumpWidget(number(to)),
        );
        await tester.pumpAndSettle();
        expect(width(tester), to);
      });
    }

    testWidgets('changed again to where it stands, still ends there', (
      tester,
    ) async {
      await tester.pumpWidget(number(100));
      await tester.pumpWidget(number(200));
      await tester.pump(const Duration(milliseconds: 40));
      final here = width(tester);
      await tester.pumpWidget(number(here));
      await tester.pumpAndSettle();
      expect(width(tester), here);
    });

    testWidgets('what is no number keeps its speed on the way back, and goes '
        'elsewhere from where it is', (tester) async {
      Widget at(Rect r) => _app(
        SpringTo<Rect>(
          value: r,
          lerp: (a, b, t) => Rect.lerp(a, b, t)!,
          spring: FlumaelSprings.calm,
          builder: (_, r, _) => SizedBox(key: const Key('b'), width: r.width),
        ),
      );
      const a = Rect.fromLTWH(0, 0, 100, 10);
      const b = Rect.fromLTWH(0, 0, 200, 10);
      const c = Rect.fromLTWH(0, 0, 150, 10);
      await tester.pumpWidget(at(a));
      await tester.pumpWidget(at(b));
      await tester.pump(const Duration(milliseconds: 40));
      for (final to in [a, b]) {
        await expectKeepsItsSpeed(
          tester,
          () => width(tester),
          () => tester.pumpWidget(at(to)),
        );
        await tester.pump(const Duration(milliseconds: 30));
      }
      final here = width(tester);
      await tester.pumpWidget(at(c));
      expect(width(tester), moreOrLessEquals(here, epsilon: 0.01));
      await tester.pumpAndSettle();
      expect(width(tester), 150);
    });

    testWidgets('sent back under reduce motion, is there at once', (
      tester,
    ) async {
      await tester.pumpWidget(number(100));
      await tester.pumpWidget(number(200));
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pumpWidget(number(100, reduce: true));
      expect(width(tester), 100);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('a dock may gain and lose places', (tester) async {
    // The folded player's has as many as its height takes.
    for (final axis in Axis.values) {
      for (final count in [3, 2, 1, 3]) {
        await tester.pumpWidget(
          _app(
            SizedBox(
              width: axis == Axis.horizontal ? 300 : DockPill.height,
              child: DockPill(
                axis: axis,
                selected: 0,
                tools: [for (var i = 0; i < count; i++) const SizedBox()],
              ),
            ),
          ),
        );
        await tester.pump(_frame);
        expect(tester.takeException(), isNull, reason: '$axis, $count');
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets(
    'an upright dock keeps still while its pill goes to another place',
    (tester) async {
      Widget dock(int? selected) => _app(
        DockPill(
          axis: Axis.vertical,
          selected: selected,
          tools: [for (var i = 0; i < 4; i++) SizedBox(key: ValueKey(i))],
        ),
      );
      double tall(Finder f) => tester.getSize(f).height;
      final whole = DockPill.uprightFor(4, chosen: true);
      await tester.pumpWidget(dock(0));
      await tester.pumpWidget(dock(2));
      var most = 0.0;
      while (tester.hasRunningAnimations) {
        expect(tall(find.byType(DockPill)), moreOrLessEquals(whole));
        final last = tester.getRect(find.byKey(const ValueKey(3)));
        expect(
          last.bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(DockPill)).bottom - 4),
        );
        most = math.max(most, tall(find.byKey(const ValueKey(2))));
        await tester.pump(_frame);
      }
      expect(most, lessThanOrEqualTo(DockPill.place + 28 + 0.01));
      expect(tall(find.byKey(const ValueKey(2))), DockPill.place + 28);

      // Another dock takes the choice: this one closes, and never past its end.
      for (final (to, end) in [
        (null, DockPill.uprightFor(4, chosen: false)),
        (1, whole),
      ]) {
        var before = tall(find.byType(DockPill));
        await tester.pumpWidget(dock(to));
        while (tester.hasRunningAnimations) {
          final now = tall(find.byType(DockPill));
          expect((end - now).abs(), lessThanOrEqualTo((end - before).abs()));
          before = now;
          await tester.pump(_frame);
        }
        expect(tall(find.byType(DockPill)), moreOrLessEquals(end));
      }
      expect(tester.takeException(), isNull);
    },
  );

  group('the fill of a chosen place', () {
    test('opens along its length, and passes its end by a few pixels', () {
      const long = Rect.fromLTWH(0, 0, 200, 40);
      const tall = Rect.fromLTWH(0, 0, 40, 72);
      const round = Rect.fromLTWH(0, 0, 40, 40);
      expect(opened(long, 0).size, const Size(120, 40));
      expect(opened(tall, 0).size.width, 40);
      expect(opened(round, 0.5).size, const Size(32, 32), reason: 'no oval');
      for (final rect in [long, tall, round]) {
        expect(opened(rect, 1), rect);
        expect(opened(rect, 0.4).center, rect.center);
        expect(opened(rect, 1.16).longestSide, greaterThan(rect.longestSide));
        // Never as far as the ring round the places of a dock.
        expect(opened(rect, 2).left, greaterThan(-7));
        expect(opened(rect, 2).top, greaterThan(-7));
      }
    });

    testWidgets('comes, settles and goes; at once under reduce motion', (
      tester,
    ) async {
      Widget place(bool chosen, {bool reduce = false}) => _app(
        reduce: reduce,
        Pressable(
          onTap: () {},
          fill: chosen ? Colors.black : null,
          opens: true,
          child: const SizedBox(width: 200, height: 40),
        ),
      );
      await tester.pumpWidget(place(false));
      await tester.pumpWidget(place(true));
      await tester.pump(_frame);
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      await tester.pumpWidget(place(false));
      // Chosen again on its way out.
      await tester.pump(_frame * 3);
      await tester.pumpWidget(place(true));
      await tester.pumpAndSettle();
      await tester.pumpWidget(place(false, reduce: true));
      await tester.pumpWidget(place(true, reduce: true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a fill that comes or goes is never darker than itself', (
    tester,
  ) async {
    const fill = Color(0xFFE4D1EA);
    Widget at(Color fill) => _app(
      Pressable(
        onTap: () {},
        fill: fill,
        child: const SizedBox(width: 80, height: 40),
      ),
    );
    Future<void> turn(Color from, Color to) async {
      await tester.pumpWidget(at(from));
      await tester.pumpAndSettle();
      await tester.pumpWidget(at(to));
      final seen = <Color>[];
      for (var i = 0; i < 4; i++) {
        await tester.pump(_frame);
        expect(
          find.descendant(
            of: find.byType(Pressable),
            matching: find.byType(CustomPaint),
          ),
          paints..everything((method, args) {
            for (final paint in args.whereType<Paint>()) {
              if (paint.color.a > 0) seen.add(paint.color);
            }
            return true;
          }),
        );
      }
      expect(seen.any((c) => c.a < 1), isTrue, reason: 'on its way');
      for (final c in seen) {
        expect(c.r, closeTo(fill.r, 0.01));
        expect(c.g, closeTo(fill.g, 0.01));
      }
    }

    await turn(Colors.transparent, fill);
    await turn(fill, Colors.transparent);
  });

  testWidgets('a held button tells its group, and lets go', (tester) async {
    final heard = <bool>[];
    await tester.pumpWidget(
      _app(
        NotificationListener<PressNotification>(
          onNotification: (n) {
            heard.add(n.down);
            return true;
          },
          child: FlumaelButton(label: 'Play', onTap: () {}),
        ),
      ),
    );
    expect(tester.hasRunningAnimations, isFalse);
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Play')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(heard, [true]);
    await finger.up();
    await tester.pumpAndSettle();
    expect(heard, [true, false]);
  });

  group('the reactive group', () {
    Widget group({VoidCallback? onTap, bool reduce = false}) => _app(
      SizedBox(
        width: 320,
        child: ReactiveButtonGroup(
          items: [
            for (final icon in [AppIcons.add, AppIcons.remove, AppIcons.close])
              ReactiveItem(
                child: FlumaelIconButton(
                  icon: icon,
                  size: 64,
                  width: IconButtonWidth.fill,
                  style: FlumaelButtonStyle.soft,
                  tooltip: '$icon',
                  onTap: onTap ?? () {},
                ),
              ),
          ],
        ),
      ),
      reduce: reduce,
    );
    double width(WidgetTester tester, int i) =>
        tester.getSize(find.byType(FlumaelIconButton).at(i)).width;

    for (final reduce in [false, true]) {
      testWidgets('the held one grows, the others give way '
          '(reduce motion $reduce)', (tester) async {
        var taps = 0;
        await tester.pumpWidget(group(onTap: () => taps++, reduce: reduce));
        final rest = width(tester, 0);
        expect(width(tester, 1), closeTo(rest, 1));
        final finger = await tester.startGesture(
          tester.getCenter(find.byIcon(AppIcons.remove)),
        );
        // Short of a long press, which is the tooltip's.
        for (var i = 0; i < 20; i++) {
          await tester.pump(_frame);
        }
        expect(width(tester, 1), reduce ? closeTo(rest, 1) : greaterThan(rest));
        expect(width(tester, 0), reduce ? closeTo(rest, 1) : lessThan(rest));
        await finger.up();
        await tester.pumpAndSettle();
        expect(width(tester, 1), closeTo(rest, 1));
        expect(taps, 1);
      });
    }

    testWidgets('a rebuild with nothing held moves nothing', (tester) async {
      await tester.pumpWidget(group());
      await tester.pumpWidget(group(onTap: () {}));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('a connected group says which is chosen', (tester) async {
    final handle = tester.ensureSemantics();
    String? chosen;
    await tester.pumpWidget(
      _app(
        ConnectedButtonGroup<String>(
          items: const [GroupItem('a', 'Albums'), GroupItem('b', 'Songs')],
          selected: 'a',
          onSelected: (v) => chosen = v,
        ),
      ),
    );
    expect(
      tester.getSemantics(find.text('Albums')),
      isSemantics(isSelected: true, isInMutuallyExclusiveGroup: true),
    );
    await tester.tap(find.text('Songs'));
    expect(chosen, 'b');
    handle.dispose();
  });

  group('the seek bar', () {
    setUp(() => WavySeekBar.animate = true);
    tearDown(() => WavySeekBar.animate = false);

    Widget bar({
      bool playing = true,
      bool reduce = false,
      bool ticking = true,
      ValueChanged<double>? onChanged,
    }) => _app(
      TickerMode(
        enabled: ticking,
        child: SizedBox(
          width: 300,
          child: WavySeekBar(
            value: 0.4,
            playing: playing,
            onChanged: onChanged ?? (_) {},
            semanticLabel: 'Position',
            semanticFormat: (v) => '${(v * 100).round()} s',
          ),
        ),
      ),
      reduce: reduce,
    );

    testWidgets('moves while playing, flattens and stops on a pause', (
      tester,
    ) async {
      await tester.pumpWidget(bar());
      await tester.pump(const Duration(seconds: 2));
      expect(tester.binding.transientCallbackCount, 1);
      await tester.pumpWidget(bar(playing: false));
      await tester.pump(_frame);
      expect(tester.binding.transientCallbackCount, 1);
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(bar());
      await tester.pump(_frame);
      expect(tester.binding.transientCallbackCount, 1);
    });

    testWidgets('still when paused, reduced or out of sight', (tester) async {
      for (final still in [
        bar(playing: false),
        bar(reduce: true),
        bar(ticking: false),
      ]) {
        await tester.pumpWidget(still);
        await tester.pump(_frame);
        expect(tester.binding.transientCallbackCount, 0);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the keyboard and a screen reader move it', (tester) async {
      final handle = tester.ensureSemantics();
      final values = <double>[];
      await tester.pumpWidget(bar(onChanged: values.add));
      expect(
        tester.getSemantics(find.byType(FlumaelSlider)),
        isSemantics(isSlider: true, label: 'Position', value: '40 s'),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(values.last, greaterThan(0.4));
      handle.dispose();
    });
  });

  group('segments', () {
    test('a place from an index', () {
      expect(RowPlace.of(0, 1), RowPlace.only);
      expect(
        [for (var i = 0; i < 4; i++) RowPlace.of(i, 4)],
        [RowPlace.first, RowPlace.middle, RowPlace.middle, RowPlace.last],
      );
      expect(
        RowPlace.first.corners(FlumaelShape.l),
        const BorderRadius.vertical(
          top: Radius.circular(FlumaelShape.l),
          bottom: Radius.circular(FlumaelShape.xs),
        ),
      );
    });

    testWidgets('a long list builds what is seen, two apart', (tester) async {
      final built = <int, RowPlace>{};
      await tester.pumpWidget(
        _app(
          CustomScrollView(
            slivers: [
              SliverSegments(
                itemCount: 5000,
                itemBuilder: (_, i, place) {
                  built[i] = place;
                  return HoverRow(
                    key: ValueKey(i),
                    place: place,
                    onTap: () {},
                    child: Text('$i'),
                  );
                },
              ),
            ],
          ),
        ),
      );
      expect(built.length, lessThan(40));
      expect(built[0], RowPlace.first);
      expect(built[1], RowPlace.middle);
      final a = tester.getRect(find.byKey(const ValueKey(0)));
      final b = tester.getRect(find.byKey(const ValueKey(1)));
      expect(b.top - a.bottom, 2);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('a person listening turns, and keeps the size', (tester) async {
    Widget person(bool listening) => _app(
      PersonShape(
        listening: listening,
        size: 48,
        child: const ColoredBox(color: Colors.black),
      ),
    );
    await tester.pumpWidget(person(false));
    await tester.pumpWidget(person(true));
    await tester.pump(_frame);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(PersonShape)), const Size(48, 48));
    const box = Rect.fromLTWH(0, 0, 48, 48);
    // The petal goes in where the circle does not.
    final circle = PersonShape.outline(box, 0);
    final petal = PersonShape.outline(box, 1);
    bool same = true;
    for (var x = 0.5; x < 48; x++) {
      for (var y = 0.5; y < 48; y++) {
        final p = Offset(x, y);
        if (circle.contains(p) != petal.contains(p)) same = false;
      }
    }
    expect(same, isFalse);
  });
}
