import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/flumael/search_pill.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A press anywhere in a field's box is a press on the field.
void main() {
  Future<void> pump(WidgetTester tester, Widget field, {double text = 1}) =>
      tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: text,
            maxScaleFactor: text,
            child: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(40),
                children: [field],
              ),
            ),
          ),
        ),
      );

  final fields = <(String, double, Widget Function())>[
    (
      'a form',
      56,
      () => FlumaelTextField(
        label: 'Name',
        labelled: false,
        placeholder: 'Casa',
        controller: TextEditingController(),
      ),
    ),
    (
      'a search in a sheet',
      48,
      () => SearchPill(
        hint: 'Search',
        controller: TextEditingController(),
        onChanged: (_) {},
      ),
    ),
  ];

  for (final (name, height, field) in fields) {
    testWidgets('the whole box of $name takes the keyboard', (tester) async {
      await pump(tester, field());
      final box = tester.getRect(find.byType(field().runtimeType));
      expect(box.height, height);
      for (final at in [
        box.topCenter + const Offset(0, 4),
        box.bottomCenter - const Offset(0, 4),
        box.centerLeft + const Offset(6, 0),
      ]) {
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
        expect(tester.testTextInput.isVisible, isFalse);
        await tester.tapAt(at);
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.testTextInput.isVisible, isTrue, reason: '$at of $box');
      }
    });

    testWidgets('$name keeps its height until the words need more', (
      tester,
    ) async {
      await pump(tester, field(), text: 1.5);
      expect(tester.getSize(find.byType(field().runtimeType)).height, height);
      expect(tester.takeException(), isNull);
    });
  }
}
