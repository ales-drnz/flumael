// A closed menu is gone at once and what was chosen starts; only its picture
// fades for a moment, drawing in towards the point that opened it.

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/panel_arrival.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _size = Size(400, 700);
final _all = GlobalKey();

/// How dark the window is along the row at [y], from 0 to 255.
Future<List<int>> _row(WidgetTester tester, double y) async {
  final box = _all.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await box.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data;
  });
  final width = _size.width.toInt();
  return [
    for (var x = 0; x < width; x++)
      255 - bytes!.getUint8((y.floor() * width + x) * 4),
  ];
}

Future<List<String>> _pump(
  WidgetTester tester, {
  bool reduce = false,
  int items = 3,
}) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final done = <String>[];
  await tester.pumpWidget(
    RepaintBoundary(
      key: _all,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
          child: child!,
        ),
        home: Scaffold(
          backgroundColor: Colors.white,
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => done.add('page'),
            child: Align(
              alignment: Alignment.topRight,
              child: MenuButton(
                icon: AppIcons.more_horiz,
                menuBuilder: (_) => [
                  for (var i = 0; i < items; i++)
                    AppMenuItem(
                      icon: AppIcons.add,
                      label: 'Item $i',
                      onPressed: () => done.add('$i'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byType(MenuButton));
  await tester.pumpAndSettle();
  return done;
}

void main() {
  for (final reduce in [false, true]) {
    testWidgets('its picture goes on alone, reduce motion $reduce', (
      tester,
    ) async {
      final done = await _pump(tester, reduce: reduce);
      final card = tester.getRect(find.byType(PanelArrival));
      // Through the first glyph and word, and the card's left edge.
      final y = tester.getCenter(find.text('Item 0')).dy;
      final open = await _row(tester, y);
      final ink = open.reduce((a, b) => a > b ? a : b);
      expect(ink, greaterThan(150));

      await tester.tap(find.text('Item 1'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(PanelArrival), findsNothing);
      expect(AppMenu.isOpen, isFalse);
      expect(done, ['1']);
      final first = await _row(tester, y);
      expect(first.reduce((a, b) => a > b ? a : b), closeTo(ink, 3));

      await tester.pump(const Duration(milliseconds: 45));
      final half = await _row(tester, y);
      final left = half.reduce((a, b) => a > b ? a : b);
      expect(left, inExclusiveRange(ink * 0.5, ink * 0.95));
      // What is under it answers already.
      await tester.tapAt(card.center);
      await tester.pump();
      expect(done, ['1', 'page']);

      await tester.pump(FlumaelMotion.panelOut);
      await tester.pumpAndSettle();
      final gone = await _row(tester, y);
      expect(gone.reduce((a, b) => a > b ? a : b), lessThan(8));
      expect(tester.hasRunningAnimations, isFalse);
    });
  }

  testWidgets('it draws in towards the button that opened it', (tester) async {
    await _pump(tester);
    final y = tester.getCenter(find.text('Item 2')).dy;
    // The first ink from the left, which is the glyph.
    int glyph(List<int> row) => row.indexWhere((v) => v > 60);
    final open = glyph(await _row(tester, y));
    await tester.tapAt(const Offset(20, 650));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    // The button is at the right.
    expect(glyph(await _row(tester, y)), greaterThan(open + 2));
    await tester.pumpAndSettle();
  });

  testWidgets('of a long one goes only what could be seen', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 40, bottom: 60);
    await _pump(tester, items: 40);
    await tester.drag(find.text('Item 5'), const Offset(0, -300));
    await tester.pumpAndSettle();
    const rows = [20.0, 350.0, 690.0];
    // But for the button and the scroll bar, which are not the card's.
    Future<List<List<int>>> seen() async => [
      for (final y in rows) (await _row(tester, y)).sublist(0, 340),
    ];
    final before = await seen();
    expect(before.first.every((v) => v < 8), isTrue);
    await tester.tapAt(const Offset(5, 350));
    await tester.pump();
    await tester.pump();
    expect(find.byType(PanelArrival), findsNothing);
    for (final (i, row) in (await seen()).indexed) {
      for (final (x, v) in row.indexed) {
        expect(v, closeTo(before[i][x], 3));
      }
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
