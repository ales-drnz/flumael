import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoLocalizations;
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Every other widget test runs in `en`, where `MaterialApp`'s built-in
/// `DefaultMaterialLocalizations` fallback hides a wrong delegate list. With
/// `flutter_localizations`' delegates, which `material_ui` widgets cannot see,
/// the first `Scaffold` throws in every language but English.
void main() {
  Future<BuildContext> pumpIn(WidgetTester tester, Locale locale) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          appBar: AppBar(title: const Text('t')),
          body: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    return captured;
  }

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('material_ui widgets resolve their localizations in $locale', (
      tester,
    ) async {
      final context = await pumpIn(tester, locale);

      expect(tester.takeException(), isNull);
      expect(Localizations.localeOf(context), locale);
      expect(MaterialLocalizations.of(context), isNotNull);
      expect(CupertinoLocalizations.of(context), isNotNull);
      expect(AppLocalizations.of(context).localeName, locale.languageCode);
    });
  }
}
