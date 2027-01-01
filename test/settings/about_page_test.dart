// The information page holds together on a phone, in a wide window and with
// large text, and says when a page did not open.

import 'dart:io';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/project_links.dart';
import 'package:flumael/shared/widgets/rows/slice_grid.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/pages/info/about_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _browser = BasicMessageChannel<Object?>(
  'plugins.flutter.io/url_launcher',
  StandardMessageCodec(),
);

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(1280, 1600),
  double scale = 1,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  PackageInfo.setMockInitialValues(
    appName: 'Flumael',
    packageName: 'x',
    version: '0.1.0',
    buildNumber: '1',
    buildSignature: '',
  );
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      // ignore: riverpod_lint/scoped_providers_should_specify_dependencies -- a test's root scope
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: const AboutPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    for (final (size, scale) in [
      (const Size(320, 2600), 1.0),
      (const Size(390, 4000), 1.6),
      (const Size(700, 2000), 1.0),
      (const Size(1280, 2600), 1.6),
    ]) {
      testWidgets(
        '${locale.languageCode}: fits ${size.width.toInt()} at $scale',
        (tester) async {
          await _pump(tester, size: size, scale: scale, locale: locale);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final (width, scale, across) in [
    (320.0, 1.0, 2),
    (390.0, 1.0, 2),
    (320.0, 2.0, 1),
  ]) {
    testWidgets('the privacy facts, $across in a line, $width at $scale', (
      tester,
    ) async {
      await _pump(tester, size: Size(width, 6000), scale: scale);
      final tops = [
        for (var i = 0; i < 4; i++)
          tester.getTopLeft(find.byType(SliceFact).at(i)).dy,
      ];
      expect(tops.where((y) => y == tops.first), hasLength(across));
    });
  }

  testWidgets('the whole privacy text is behind its row', (tester) async {
    await _pump(tester);
    final whole = AppLocalizations.of(
      tester.element(find.byType(AboutPage)),
    ).privacyBody;
    expect(find.text(whole), findsNothing);
    await tester.tap(find.text('The full text'));
    await tester.pumpAndSettle();
    expect(find.text(whole), findsOneWidget);
  });

  for (final (locale, page) in [
    ('en', 'PRIVACY.md'),
    ('it', 'PRIVACY.it.md'),
  ]) {
    test('the $locale privacy page is one of the project', () {
      expect(ProjectLinks.privacy(locale), endsWith('/$page'));
      expect(File(page).existsSync(), isTrue);
    });
  }

  testWidgets('a page no browser opens is said', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      _browser.name,
      (_) async => null,
    );
    await _pump(tester);
    await tester.tap(find.text('Guide'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't open the page"), findsOneWidget);
  });
}
