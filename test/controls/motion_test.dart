// The small movements shared by every control: a glyph becoming another, a
// panel opening, the fill under the pointer, a section taking another's
// place; and what they do under reduce motion.

import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/flumael_slider.dart';
import 'package:flumael/shared/widgets/flumael/glyph_swap.dart';
import 'package:flumael/shared/widgets/flumael/panel_arrival.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

const _frame = Duration(milliseconds: 40);

double _scaleOf(WidgetTester tester, Finder of) => tester
    .widget<Transform>(
      find.ancestor(of: of, matching: find.byType(Transform)).first,
    )
    .transform
    .storage[0];

void main() {
  for (final reduce in [false, true]) {
    testWidgets('a glyph becomes another in place, '
        '${reduce ? 'only fading' : 'growing to its size'}', (tester) async {
      Widget button(IconData icon) => _app(
        FlumaelIconButton(icon: icon, onTap: () {}),
        reduce: reduce,
      );
      await tester.pumpWidget(button(AppIcons.favorite_line));
      final size = tester.getSize(find.byType(GlyphSwap));
      await tester.pumpWidget(button(AppIcons.favorite));
      await tester.pump(_frame);
      expect(find.byIcon(AppIcons.favorite_line), findsOneWidget);
      final arriving = find.byIcon(AppIcons.favorite);
      expect(
        _scaleOf(tester, arriving),
        reduce ? 1 : allOf(greaterThan(GlyphSwap.from), lessThan(1)),
      );
      expect(tester.widget<Icon>(arriving).color!.a, inExclusiveRange(0, 1));
      expect(tester.getSize(find.byType(GlyphSwap)), size);
      await tester.pumpAndSettle();
      expect(find.byIcon(AppIcons.favorite_line), findsNothing);
      expect(tester.widget<Icon>(arriving).color!.a, 1);
    });

    testWidgets('a panel opens from its corner, and answers at once '
        '(reduce motion $reduce)', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          PanelArrival(
            child: TextButton(
              onPressed: () => taps++,
              child: const Text('One'),
            ),
          ),
          reduce: reduce,
        ),
      );
      await tester.tap(find.text('One'));
      expect(taps, 1);
      await tester.pump(_frame);
      final scaled = find.descendant(
        of: find.byType(PanelArrival),
        matching: find.byWidgetPredicate(
          (w) => w is Transform && w.transform.entry(0, 0) < 1,
        ),
      );
      expect(scaled, reduce ? findsNothing : findsOneWidget);
      await tester.pumpAndSettle();
      expect(scaled, findsNothing);
    });

    testWidgets('a slider moves, or jumps under reduce motion '
        '($reduce)', (tester) async {
      var level = 0.1;
      late StateSetter set;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return Column(
                children: [
                  SizedBox(
                    width: 200,
                    child: FlumaelSlider(value: level, onChanged: (_) {}),
                  ),
                ],
              );
            },
          ),
          reduce: reduce,
        ),
      );
      set(() {
        level = 0.9;
      });
      await tester.pump();
      await tester.pump(_frame);
      expect(tester.hasRunningAnimations, !reduce);
      await tester.pumpAndSettle();
    });

    testWidgets('a phone sheet rises, or is there under reduce motion '
        '($reduce)', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late BuildContext ctx;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox();
            },
          ),
          reduce: reduce,
        ),
      );
      unawaited(
        showFlumaelSheet<void>(ctx, builder: (_) => const Text('Hello')),
      );
      await tester.pump();
      await tester.pump(_frame);
      final soon = tester.getTopLeft(find.text('Hello')).dy;
      await tester.pumpAndSettle();
      final end = tester.getTopLeft(find.text('Hello')).dy;
      expect(soon, reduce ? end : greaterThan(end));
      Navigator.of(ctx, rootNavigator: true).pop();
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsNothing);
    });
  }

  test('a surface goes the same way on a spring and on its curve, and never '
      'past its end', () {
    final spring = ArrivingSpring(FlumaelSprings.surface);
    final time =
        FlumaelSprings.surfaceTime.inMicroseconds /
        Duration.microsecondsPerSecond;
    var last = 0.0;
    for (var t = 0.0; t < 1; t += 0.02) {
      final x = FlumaelSprings.surfaceCurve.transform(t);
      expect(x, inInclusiveRange(last, 1));
      expect(x, closeTo(spring.x(t * time), 0.01));
      last = x;
    }
    expect(FlumaelSprings.surfaceCurve.transform(1), 1);
  });

  testWidgets('a glyph in another colour is the same glyph', (tester) async {
    Widget glyph(Color color) =>
        _app(GlyphSwap(AppIcons.add, size: 20, color: color));
    await tester.pumpWidget(glyph(Colors.black));
    await tester.pumpWidget(glyph(Colors.white));
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.widget<Icon>(find.byType(Icon)).color, Colors.white);
  });

  testWidgets('a menu opens by settling, and closed is no longer there', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        MenuButton(
          icon: AppIcons.more_horiz,
          menuBuilder: (_) => [
            AppMenuItem(icon: AppIcons.add, label: 'Add', onPressed: () {}),
          ],
        ),
      ),
    );
    await tester.tap(find.byType(MenuButton));
    await tester.pump();
    await tester.pump();
    expect(find.byType(PanelArrival), findsOneWidget);
    await tester.tap(find.text('Add'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(PanelArrival), findsNothing);
  });

  testWidgets('the fill under the pointer fades, a press shows at once', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Pressable(
          onTap: () {},
          overlayColor: Colors.black,
          pressedScale: 1,
          child: const SizedBox.square(dimension: 60),
        ),
      ),
    );
    final box = tester.renderObject<RenderCustomPaint>(
      find.descendant(
        of: find.byType(Pressable),
        matching: find.byType(CustomPaint),
      ),
    );
    // Hover shows only where there is a mouse.
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    double fill() {
      final seen = _Canvas();
      box.foregroundPainter!.paint(seen, box.size);
      return seen.alpha;
    }

    expect(fill(), 0);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(Pressable)));
    await tester.pump();
    await tester.pump(_frame);
    final soon = fill();
    await tester.pumpAndSettle();
    final hovered = fill();
    expect(soon, inExclusiveRange(0, hovered));
    await mouse.down(tester.getCenter(find.byType(Pressable)));
    await tester.pump(const Duration(milliseconds: 110));
    expect(fill(), greaterThan(hovered));
    await mouse.up();
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(fill(), 0);
  });
}

/// Hears the alpha a painter fills with.
class _Canvas implements Canvas {
  double alpha = 0;

  @override
  void drawRRect(RRect rrect, Paint paint) => alpha = paint.color.a;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
