import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// While `submit` runs, the text input sheet cannot be dismissed: Cancel, Esc or
// a tap on the barrier would resolve to null while the playlist is created
// anyway.
void main() {
  late Completer<String?> pending;
  String? result;
  var resolved = false;

  Future<void> open(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    pending = Completer<String?>();
    result = null;
    resolved = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () async {
                  result = await showTextInputSheet(
                    context,
                    title: 'New playlist',
                    label: 'Name',
                    confirmLabel: 'Create',
                    submit: (_) => pending.future,
                  );
                  resolved = true;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Road trip');
    await tester.tap(find.text('Create'));
    await tester.pump();
  }

  Future<void> tryToDismiss(WidgetTester tester) async {
    await tester.tap(find.text('Cancel'), warnIfMissed: false);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    // The barrier, well away from the sheet.
    await tester.tapAt(const Offset(4, 4));
    // Not pumpAndSettle: the busy button's spinner never settles.
    await tester.pump(const Duration(milliseconds: 600));
  }

  for (final (name, size) in [
    ('desktop dialog', const Size(1000, 800)),
    ('phone sheet', const Size(400, 800)),
  ]) {
    testWidgets('$name: busy, it stays until submit is done', (tester) async {
      await open(tester, size);
      await tryToDismiss(tester);
      expect(resolved, isFalse);
      expect(find.text('New playlist'), findsOneWidget);

      pending.complete(null);
      await tester.pumpAndSettle();
      expect(resolved, isTrue);
      expect(result, 'Road trip');
      expect(find.text('New playlist'), findsNothing);
    });

    testWidgets('$name: after a failure it can be dismissed again', (
      tester,
    ) async {
      await open(tester, size);
      pending.complete('Server said no');
      await tester.pumpAndSettle();
      expect(find.text('Server said no'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(resolved, isTrue);
      expect(result, isNull);
    });
  }
}
