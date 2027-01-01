// The wheel: it starts on no value, and turns by finger, press, keyboard and
// screen reader.

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/wheel_picker.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  int? chosen;
  Future<void> open(
    WidgetTester tester, {
    double scale = 1,
    double height = 800,
  }) async {
    chosen = null;
    // Tall enough for five lines.
    tester.view.physicalSize = Size(400, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: scale,
          maxScaleFactor: scale,
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 160,
                child: WheelPicker(
                  name: 'Letter',
                  values: const ['Alpha', 'Beta', 'Gamma', 'Delta'],
                  onChanged: (i) => chosen = i,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('a drag, a press and the way back to nothing', (tester) async {
    await open(tester);
    expect(chosen, isNull);
    await tester.drag(find.byType(WheelPicker), const Offset(0, -88));
    await tester.pumpAndSettle();
    expect(chosen, 1);
    final middle = tester.getCenter(find.byType(WheelPicker));
    await tester.tapAt(middle + const Offset(0, 2 * WheelPicker.line));
    await tester.pumpAndSettle();
    expect(chosen, 3);
    await tester.drag(find.byType(WheelPicker), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(chosen, isNull);
  });

  testWidgets('the keyboard, once it is in it', (tester) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(chosen, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(chosen, 3);
  });

  testWidgets('a screen reader hears one control and its value', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    final node = tester.getSemantics(find.byType(WheelPicker));
    expect(node.label, 'Letter');
    expect(node.value, 'Not chosen');
    expect(node.increasedValue, 'Alpha');
    node.owner!.performAction(node.id, SemanticsAction.increase);
    await tester.pumpAndSettle();
    expect(chosen, 0);
    expect(tester.getSemantics(find.byType(WheelPicker)).value, 'Alpha');
    handle.dispose();
  });

  testWidgets('large text fits', (tester) async {
    await open(tester, scale: 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a low window has three lines', (tester) async {
    await open(tester, height: 400);
    expect(
      tester.getSize(find.byType(WheelPicker)).height,
      3 * WheelPicker.line,
    );
    await open(tester);
    expect(
      tester.getSize(find.byType(WheelPicker)).height,
      5 * WheelPicker.line,
    );
  });
}
