// The rows of covers that scroll sideways: the last cover in sight is clearly
// cut, and two arrows move the row by the covers in sight.
import 'dart:ui' show PointerDeviceKind;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/carousel_focus.dart';
import 'package:flumael/shared/widgets/flumael/shelf.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _next = 'Next in Recent';
const _previous = 'Previous in Recent';

Future<void> _pump(
  WidgetTester tester, {
  int count = 20,
  bool reduceMotion = false,
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view.physicalSize = const Size(900, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: Directionality(textDirection: direction, child: child!),
      ),
      home: Scaffold(
        body: ShelfScope(
          child: Column(
            children: [
              const ShelfHeader('Recent'),
              CoverRail(
                itemCount: count,
                itemBuilder: (_, i) =>
                    TextButton(onPressed: () {}, child: Text('$i')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _hover(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(find.byType(CoverRail)));
  await tester.pumpAndSettle();
}

ScrollPosition _row(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(CoverRail),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

double _start(WidgetTester tester, int i, {bool rtl = false}) {
  final r = tester.getRect(
    find.byWidgetPredicate((w) => w is CarouselFocusItem && w.index == i),
  );
  return rtl ? 900 - r.right : r.left;
}

void main() {
  test('the last card in sight is cut between a third and most of it', () {
    for (var room = 280.0; room < 1600; room += 7) {
      for (final target in [116.0, 152.0, 168.0]) {
        final side = Rail.sideFor(
          room,
          target: target,
          gap: 16,
          inset: 24,
          count: 40,
        );
        final whole = (room / (side + 16)).floor();
        final cut = (room - whole * (side + 16)) / side;
        expect(cut, inInclusiveRange(0.25, 0.65), reason: '$room, $target');
      }
    }
    expect(
      Rail.sideFor(900, target: 152, gap: 16, inset: 24, count: 3),
      152,
      reason: 'they all fit',
    );
  });

  for (final direction in TextDirection.values) {
    final rtl = direction == TextDirection.rtl;
    testWidgets('under a mouse the arrows move by the covers in sight, '
        '${direction.name}', (tester) async {
      await _pump(tester, direction: direction);
      expect(find.byTooltip(_next).hitTestable(), findsNothing);
      await _hover(tester);
      final line = _start(tester, 0, rtl: rtl);
      final next = tester.getCenter(find.byTooltip(_next)).dx;
      final previous = tester.getCenter(find.byTooltip(_previous)).dx;
      expect(next > previous, !rtl);
      await tester.tap(find.byTooltip(_next));
      await tester.pumpAndSettle();
      final first = [
        for (var i = 1; i < 12; i++)
          if (find
              .byWidgetPredicate((w) => w is CarouselFocusItem && w.index == i)
              .evaluate()
              .isNotEmpty)
            if ((_start(tester, i, rtl: rtl) - line).abs() < 0.5) i,
      ];
      expect(first, hasLength(1), reason: 'one starts on the line');
      await tester.tap(find.byTooltip(_previous));
      await tester.pumpAndSettle();
      expect(_row(tester).pixels, 0);
    });
  }

  testWidgets('with less motion the row does not travel', (tester) async {
    await _pump(tester, reduceMotion: true);
    await _hover(tester);
    await tester.tap(find.byTooltip(_next));
    await tester.pump();
    final at = _row(tester).pixels;
    expect(at, greaterThan(0));
    await tester.pumpAndSettle();
    expect(_row(tester).pixels, at);
  });

  testWidgets('they are there for the keyboard in the row, with their names, '
      'and are no stops of their own', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    expect(find.semantics.byPredicate((n) => n.tooltip == _next), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(
      Focus.of(tester.element(find.text('0'))).hasFocus,
      isTrue,
      reason: 'straight into the row',
    );
    expect(find.semantics.byPredicate((n) => n.tooltip == _next), findsOne);
    expect(find.byTooltip(_next).hitTestable(), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a row that fits has none', (tester) async {
    await _pump(tester, count: 2);
    await _hover(tester);
    expect(find.byTooltip(_next), findsNothing);
  });

  testWidgets('pressed again on the way, an arrow counts from its goal', (
    tester,
  ) async {
    await _pump(tester);
    await _hover(tester);
    Future<void> press(String name) async {
      await tester.tap(find.byTooltip(name));
      await tester.pump();
    }

    await press(_next);
    await tester.pumpAndSettle();
    final one = _row(tester).pixels;
    _row(tester).jumpTo(0);
    await tester.pumpAndSettle();

    await press(_next);
    await tester.pump(const Duration(milliseconds: 60));
    await press(_next);
    await tester.pumpAndSettle();
    expect(_row(tester).pixels, moreOrLessEquals(one * 2, epsilon: 0.5));

    await press(_previous);
    await tester.pump(const Duration(milliseconds: 60));
    await press(_previous);
    await tester.pumpAndSettle();
    expect(_row(tester).pixels, 0);

    // Something else took the row: it counts from where that left it.
    await press(_next);
    await tester.pump(const Duration(milliseconds: 60));
    _row(tester).jumpTo(0);
    await tester.pump();
    await press(_next);
    await tester.pumpAndSettle();
    expect(_row(tester).pixels, moreOrLessEquals(one, epsilon: 0.5));
  });

  testWidgets('with less motion two presses go twice as far', (tester) async {
    await _pump(tester, reduceMotion: true);
    await _hover(tester);
    await tester.tap(find.byTooltip(_next));
    await tester.pump();
    final one = _row(tester).pixels;
    await tester.tap(find.byTooltip(_next));
    await tester.pump();
    expect(_row(tester).pixels, moreOrLessEquals(one * 2, epsilon: 0.5));
  });
}
