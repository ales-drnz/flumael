// A segmented choice shows every value it can, and a row's value takes only
// the room it needs.

import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';

Widget _app(Widget child, {required double width, double scale = 1}) =>
    MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: Align(alignment: Alignment.topLeft, child: child),
            ),
          ),
        ),
      ),
    );

void main() {
  setUpAll(loadRealFonts);

  const labels = ['Off', '64', '128', '192', '256', '320', 'Max'];

  Widget segmented(String selected, {List<String> labels = labels}) =>
      FlumaelSegmented<String>(
        segments: [for (final l in labels) (l, l)],
        selected: selected,
        onSelected: (_) {},
      );

  double scrolled(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;
  double range(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable))
      .position
      .maxScrollExtent;

  testWidgets('with room it is as wide as its words', (tester) async {
    await tester.pumpWidget(_app(segmented('Off'), width: 780));
    expect(
      tester.getSize(find.byType(FlumaelSegmented<String>)).width,
      lessThan(560),
    );
    expect(range(tester), 0);
  });

  testWidgets('without, its values share what there is and all show', (
    tester,
  ) async {
    await tester.pumpWidget(_app(segmented('Off'), width: 330));
    final box = tester.getRect(find.byType(FlumaelSegmented<String>));
    expect(box.width, 330);
    expect(range(tester), 0);
    var end = box.left;
    for (final l in labels) {
      final word = tester.getRect(find.text(l));
      expect(word.left, greaterThan(end), reason: l);
      end = word.right;
    }
    expect(end, lessThan(box.right));
  });

  testWidgets('where a word cannot fit its share, the chosen one is in view', (
    tester,
  ) async {
    await tester.pumpWidget(_app(segmented('Max'), width: 200));
    await tester.pumpAndSettle();
    expect(range(tester), greaterThan(0));
    expect(tester.getRect(find.text('Max')).right, lessThan(200));
    await tester.pumpWidget(_app(segmented('Off'), width: 200));
    await tester.pumpAndSettle();
    expect(scrolled(tester), 0);
  });

  testWidgets("a row's value takes the width it needs", (tester) async {
    const title = 'A setting with quite a long name';
    await tester.pumpWidget(
      _app(SettingRow(title: title, value: 'On', onTap: () {}), width: 330),
    );
    // More than half the row: a title takes the room the value leaves.
    expect(tester.getSize(find.text(title)).width, greaterThan(200));
    for (final value in ['On', 'A value that is much too long for the row']) {
      await tester.pumpWidget(
        _app(
          SettingRow(title: title, value: value, onTap: () {}),
          width: 330,
          scale: 2,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.text(title)).width, greaterThan(100));
    }
  });
}
