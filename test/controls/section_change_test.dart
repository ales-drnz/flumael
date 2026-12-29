// A section takes the place of another in one way everywhere: the old one is
// gone from the tree at once and only its picture steps aside, the new one
// comes from the side it is on, and nothing round them moves.

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/section_change.dart';
import 'package:flumael/shared/widgets/flumael/section_tabs.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);
const _size = Size(400, 600);

final _all = GlobalKey();

/// What is on screen at [at]: the parts of red and of blue over white.
Future<({double red, double blue})> _seen(
  WidgetTester tester,
  Offset at,
) async {
  final box = _all.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await box.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data;
  });
  final i = (at.dy.floor() * _size.width.toInt() + at.dx.floor()) * 4;
  final r = bytes!.getUint8(i) / 255;
  final b = bytes.getUint8(i + 2) / 255;
  return (red: 1 - b, blue: 1 - r);
}

Widget _app(
  Widget child, {
  bool reduce = false,
  bool seen = true,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: AppTheme.light,
  home: MediaQuery(
    data: MediaQueryData(size: _size, disableAnimations: reduce),
    child: Directionality(
      textDirection: direction,
      child: TickerMode(
        enabled: seen,
        child: RepaintBoundary(
          key: _all,
          child: ColoredBox(color: Colors.white, child: child),
        ),
      ),
    ),
  ),
);

Widget _box(int i) => SectionChange(
  of: i,
  place: i,
  child: SizedBox.expand(
    key: ValueKey('section $i'),
    child: ColoredBox(color: i.isEven ? _red : _blue),
  ),
);

void _window(WidgetTester tester) {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Duration _ms(int n) => Duration(milliseconds: n);

void main() {
  testWidgets('the old one steps aside, then the new one comes from its side', (
    tester,
  ) async {
    _window(tester);
    await tester.pumpWidget(_app(_box(0)));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(_app(_box(1)));

    // Of the old one there is only the picture, whole in the first frame.
    expect(find.byKey(const ValueKey('section 0')), findsNothing);
    expect(await _seen(tester, const Offset(200, 300)), (red: 1.0, blue: 0.0));

    await tester.pump(_ms(40));
    final early = await _seen(tester, const Offset(200, 300));
    expect(early.red, closeTo(0.75, 0.02));
    expect(early.blue, 0);
    // Three of its twelve to the left: nothing of it at the other edge.
    expect(
      (await _seen(tester, const Offset(395, 300))).red,
      closeTo(0.75, .02),
    );
    expect((await _seen(tester, const Offset(398, 300))).red, 0);

    // Never two of them to be read.
    await tester.pump(_ms(50));
    final middle = await _seen(tester, const Offset(200, 300));
    expect(middle.red, 0);
    expect(middle.blue, greaterThan(0));
    // It comes from the right, and says that it is where it will be.
    expect((await _seen(tester, const Offset(4, 300))).blue, 0);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('section 1'))),
      Offset.zero,
    );

    await tester.pump(_ms(100));
    expect((await _seen(tester, const Offset(200, 300))).blue, greaterThan(.9));
    await tester.pump(_ms(70));
    expect(await _seen(tester, const Offset(0, 300)), (red: 0.0, blue: 1.0));
    await tester.pump(_ms(1));
    expect(tester.hasRunningAnimations, isFalse);
  });

  for (final (from, to, direction, right) in [
    (0, 1, TextDirection.ltr, true),
    (1, 0, TextDirection.ltr, false),
    (0, 1, TextDirection.rtl, false),
    (1, 0, TextDirection.rtl, true),
  ]) {
    testWidgets('from $from to $to in ${direction.name} it comes from the '
        '${right ? 'right' : 'left'}', (tester) async {
      _window(tester);
      await tester.pumpWidget(_app(_box(from), direction: direction));
      await tester.pumpWidget(_app(_box(to), direction: direction));
      await tester.pump(_ms(90));
      double of(({double red, double blue}) c) => to.isEven ? c.red : c.blue;
      final left = of(await _seen(tester, const Offset(2, 300)));
      final end = of(await _seen(tester, const Offset(397, 300)));
      expect(left > 0, !right);
      expect(end > 0, right);
    });
  }

  testWidgets('under reduce motion one fades, then the other', (tester) async {
    _window(tester);
    await tester.pumpWidget(_app(_box(0), reduce: true));
    await tester.pumpWidget(_app(_box(1), reduce: true));
    await tester.pump(_ms(45));
    for (final x in [0.0, 399.0]) {
      final early = await _seen(tester, Offset(x, 300));
      expect(early.red, closeTo(0.4, 0.02));
      expect(early.blue, 0);
    }
    await tester.pump(_ms(60));
    for (final x in [0.0, 399.0]) {
      final late = await _seen(tester, Offset(x, 300));
      expect(late.red, 0);
      expect(late.blue, closeTo(0.4, 0.02));
    }
    await tester.pump(FlumaelMotion.micro);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a quick second choice starts from what is seen', (tester) async {
    _window(tester);
    await tester.pumpWidget(_app(_box(0)));
    await tester.pumpWidget(_app(_box(1)));
    await tester.pump(_ms(100));
    final before = (await _seen(tester, const Offset(200, 300))).blue;
    expect(before, inExclusiveRange(0, 1));
    await tester.pumpWidget(_app(_box(2)));
    final after = await _seen(tester, const Offset(200, 300));
    expect(after.blue, closeTo(before, 0.02));
    expect(after.red, 0);
    await tester.pumpAndSettle();
    expect(await _seen(tester, const Offset(0, 300)), (red: 1.0, blue: 0.0));
  });

  testWidgets('one that nobody saw change is in place', (tester) async {
    _window(tester);
    await tester.pumpWidget(_app(_box(0), seen: false));
    await tester.pumpWidget(_app(_box(1)));
    expect(tester.hasRunningAnimations, isFalse);
    expect(await _seen(tester, const Offset(0, 300)), (red: 0.0, blue: 1.0));
  });

  group('the sections of a page', () {
    Widget page(int i, {double height = 2000}) => _app(
      Material(
        color: Colors.white,
        child: SectionedPage(
          selected: i,
          onSelected: (_) {},
          sections: [
            for (final (n, color) in [_red, _blue].indexed)
              (
                'Tab $n',
                (_) => PageScroll(
                  slivers: [
                    SliverToBoxAdapter(
                      child: SizedBox(
                        key: ValueKey('body $n'),
                        height: height,
                        child: ColoredBox(color: color),
                      ),
                    ),
                    const SliverToBoxAdapter(child: Text('End')),
                  ],
                ),
              ),
          ],
        ),
      ),
    );

    testWidgets('move under tabs that stay', (tester) async {
      _window(tester);
      await tester.pumpWidget(page(0));
      await tester.pumpAndSettle();
      final tabs = tester.state(find.byType(SectionTabs));
      final top = tester.getTopLeft(find.byKey(const ValueKey('body 0'))).dy;
      final under = Offset(200, top + 10);

      await tester.pumpWidget(page(1));
      expect(find.byKey(const ValueKey('body 0')), findsNothing);
      expect(tester.state(find.byType(SectionTabs)), same(tabs));
      expect(await _seen(tester, under), (red: 1.0, blue: 0.0));
      await tester.pump(_ms(40));
      expect((await _seen(tester, under)).red, closeTo(0.75, 0.02));
      // Nothing of either over the tabs.
      final over = await _seen(tester, Offset(200, top - 2));
      expect(over, (red: 0.0, blue: 0.0));
      await tester.pumpAndSettle();
      expect(await _seen(tester, under), (red: 0.0, blue: 1.0));
    });

    testWidgets('leave from where they were read, never over the tabs', (
      tester,
    ) async {
      _window(tester);
      await tester.pumpWidget(page(0));
      await tester.pumpAndSettle();
      final top = tester.getTopLeft(find.byKey(const ValueKey('body 0'))).dy;
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.pumpWidget(page(1));
      await tester.pump(_ms(16));
      expect((await _seen(tester, Offset(200, top + 5))).red, greaterThan(.9));
      expect(await _seen(tester, Offset(200, top - 2)), (red: 0.0, blue: 0.0));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('the slivers of a section go with it, the others stay', (
    tester,
  ) async {
    _window(tester);
    Widget page(int i) => _app(
      CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
          SectionChange.slivers(
            of: i,
            place: i,
            slivers: [
              for (var n = 0; n < (i == 0 ? 30 : 1); n++)
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 100,
                    child: ColoredBox(color: i == 0 ? _red : _blue),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    await tester.pumpWidget(page(0));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -350));
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(1));
    // Shorter, it starts at the page's top: the old one fades under it.
    await tester.pump(_ms(16));
    expect((await _seen(tester, const Offset(200, 500))).red, greaterThan(.9));
    expect((await _seen(tester, const Offset(200, 50))).red, 0);
    await tester.pumpAndSettle();
    expect(await _seen(tester, const Offset(200, 150)), (red: 0.0, blue: 1.0));
    expect((await _seen(tester, const Offset(200, 500))).red, 0);
  });
}
