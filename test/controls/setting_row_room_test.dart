import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/flumael/flumael_slider.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/rows/single_choice.dart';
import 'package:flumael/views/settings/widgets/setting_controls.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A setting's control stands beside its words wherever both fit, and under
/// them where they do not.
void main() {
  const steps = [
    (0, '128'),
    (1, '160'),
    (2, '192'),
    (3, '256'),
    (4, '320'),
    (5, '1M'),
    (6, '2M'),
    (7, 'Max'),
  ];

  Future<void> pump(WidgetTester tester, double width, {double scale = 1}) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 600);
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      MaterialApp(
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: scale,
          maxScaleFactor: scale,
          child: Scaffold(
            body: Column(
              children: [
                SettingRow(
                  title: 'Quality',
                  description: 'What is asked of the server',
                  control: FlumaelSegmented<int>(
                    segments: steps,
                    selected: 4,
                    onSelected: (_) {},
                  ),
                  stacked: SingleChoice<int>(
                    options: steps,
                    selected: 4,
                    onSelected: (_) {},
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  for (final (width, scale) in [(1200.0, 1.0), (1200.0, 1.3)]) {
    testWidgets('beside the words at $width × $scale', (tester) async {
      await pump(tester, width, scale: scale);
      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChoice<int>), findsNothing);
      final words = tester.getRect(find.text('What is asked of the server'));
      final control = tester.getRect(find.byType(FlumaelSegmented<int>));
      expect(control.left, greaterThan(words.right));
      // Whole, with nothing to scroll.
      final last = tester.getRect(find.text('Max'));
      expect(last.right, lessThanOrEqualTo(control.right));
    });
  }

  for (final (width, scale) in [(380.0, 1.0), (380.0, 1.3)]) {
    testWidgets('under the words at $width × $scale', (tester) async {
      await pump(tester, width, scale: scale);
      expect(tester.takeException(), isNull);
      expect(find.byType(FlumaelSegmented<int>), findsNothing);
      final words = tester.getRect(find.text('What is asked of the server'));
      final control = tester.getRect(find.byType(SingleChoice<int>));
      expect(control.top, greaterThan(words.bottom));
    });
  }

  testWidgets('a single choice is joined buttons on a line, and rows with a '
      'tick where they do not fit', (tester) async {
    final chosen = <int>[];
    for (final (width, scale, joined) in [
      (600.0, 1.0, true),
      (300.0, 1.0, false),
      (400.0, 2.0, false),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: scale,
            maxScaleFactor: scale,
            child: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: SingleChoice<int>(
                    options: steps,
                    selected: 4,
                    onSelected: chosen.add,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.byType(FlumaelSegmented<int>),
        joined ? findsOneWidget : findsNothing,
      );
      expect(
        find.byType(ChoiceRow),
        joined ? findsNothing : findsNWidgets(steps.length),
      );
      chosen.clear();
      await tester.tap(find.text(steps.first.$2));
      expect(chosen, [steps.first.$1]);
    }
  });

  testWidgets('a long value goes under the words, not over them', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const value = 'A name of a server as long as they come';
    Future<(Rect, Rect)> at(double width) async {
      tester.view.physicalSize = Size(width, 600);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SettingRow(title: 'Library', value: value, onTap: () {}),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      return (
        tester.getRect(find.text('Library')),
        tester.getRect(find.text(value)),
      );
    }

    final (title, beside) = await at(1200);
    expect(beside.left, greaterThan(title.right));
    final (above, under) = await at(360);
    expect(under.top, greaterThanOrEqualTo(above.bottom));
    expect(under.left, above.left);
  });

  testWidgets('a slider that goes both ways fills from zero', (tester) async {
    double? originOf(double min, double max) => tester
        .widget<FlumaelSlider>(
          find.byWidgetPredicate(
            (w) => w is FlumaelSlider && w.min == min && w.max == max,
          ),
        )
        .origin;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              for (final (min, max) in [(-12.0, 12.0), (0.5, 2.0)])
                SliderRow(
                  title: 'x',
                  value: 1,
                  min: min,
                  max: max,
                  format: (v) => '$v',
                  onChangeEnd: (_) {},
                ),
            ],
          ),
        ),
      ),
    );
    expect(originOf(-12, 12), 0);
    expect(originOf(0.5, 2), isNull);
  });
}
