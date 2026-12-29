// Figures and facts in slices: nothing is cut and no word breaks with large
// text, and at the usual size they stand as many on a line as before.

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/rows/slice_grid.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/pages/storage/widgets/erase_all_card.dart';
import 'package:flumael/views/settings/widgets/erase_card.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required double width,
  double scale = 1,
  Locale locale = const Locale('it'),
}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// The texts cut, or with a word wider than their room.
List<String> _broken(WidgetTester tester) => [
  for (final p in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  ))
    if (p.didExceedMaxLines ||
        p.getMinIntrinsicWidth(double.infinity) > p.size.width + 0.5)
      p.text.toPlainText(),
];

Widget _card() => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 16),
  child: Builder(
    builder: (context) => EraseCard(
      icon: AppIcons.history,
      title: 'Dati',
      hint: 'Tutto',
      figures: const [
        ('12.284', 'ascolti'),
        ('48,21 GB', 'di ascolto'),
        ('4.412', 'artisti'),
        ('12.284', 'brani'),
      ],
      action: 'Cancella la cronologia',
      onErase: () {},
    ),
  ),
);

/// How many of the grid's slices stand on its first line.
int _across(WidgetTester tester, Type slice) {
  final tops = [
    for (final e in find.byType(slice).evaluate())
      tester.getTopLeft(find.byElementPredicate((x) => x == e)).dy,
  ];
  return tops.where((y) => y == tops.first).length;
}

void main() {
  setUpAll(loadRealFonts);

  for (final width in [320.0, 360.0, 390.0]) {
    testWidgets('an erase card is read whole at twice the text, $width wide', (
      tester,
    ) async {
      await _pump(tester, _card(), width: width, scale: 2);
      expect(_broken(tester), isEmpty);
      final grid = tester.getRect(find.byType(SliceGrid));
      for (final figure in ['48,21 GB', '4.412']) {
        final r = tester.getRect(find.text(figure));
        expect(r.width, lessThan(grid.width / 2), reason: figure);
      }
      // A figure that shrank keeps its word on the line of the one beside.
      expect(
        tester.getCenter(find.text('ascolti')).dy,
        closeTo(tester.getCenter(find.text('di ascolto')).dy, 0.5),
      );
    });

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('what is erased breaks no word, $width wide, $locale', (
        tester,
      ) async {
        const parts = Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: EraseAllParts(notes: []),
        );
        await _pump(tester, parts, width: width, scale: 2, locale: locale);
        expect(_broken(tester), isEmpty);
        expect(_across(tester, SliceFact), 1);
        await _pump(tester, parts, width: width, locale: locale);
        expect(_across(tester, SliceFact), width < 340 ? 2 : 3);
      });
    }
  }

  testWidgets('at the usual size a figure is where a plain text would be', (
    tester,
  ) async {
    await _pump(tester, _card(), width: 390);
    expect(_across(tester, SliceFigure), 2);
    final figure = find.text('48,21 GB');
    // Not shrunk.
    expect(tester.getSize(figure), tester.getRect(figure).size);
    expect(
      tester.getSize(find.byType(SliceFigure).first).height,
      tester.getSize(figure).height +
          tester.getSize(find.text('ascolti')).height,
    );
  });
}
