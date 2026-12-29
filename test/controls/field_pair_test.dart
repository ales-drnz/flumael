// FieldPair: two fields side by side when the row has room for both, one under
// the other otherwise. It is decided on the row's own width, and what is being
// typed (and the focus) survives the switch.

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/field_pair.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final user = TextEditingController();
  final pass = TextEditingController();

  Future<void> pump(WidgetTester tester, double width) => tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: FieldPair(
              first: FlumaelTextField(label: 'User', controller: user),
              second: FlumaelTextField(label: 'Password', controller: pass),
            ),
          ),
        ),
      ),
    ),
  );

  Rect field(WidgetTester tester, String label) => tester.getRect(
    find.ancestor(
      of: find.text(label),
      matching: find.byType(FlumaelTextField),
    ),
  );

  testWidgets('side by side from 2 × 280 + the gap, stacked below', (
    tester,
  ) async {
    const threshold = 2 * FieldPair.minFieldWidth + FlumaelTokens.itemGap;

    await pump(tester, threshold);
    final u = field(tester, 'User');
    final p = field(tester, 'Password');
    expect(u.top, p.top, reason: 'one row');
    expect(u.width, FieldPair.minFieldWidth, reason: 'equal halves');

    await pump(tester, threshold - 1);
    final u2 = field(tester, 'User');
    final p2 = field(tester, 'Password');
    expect(p2.top, greaterThan(u2.bottom), reason: 'stacked');
    expect(u2.width, threshold - 1, reason: 'each the whole row');
  });

  testWidgets('what is typed and the focus survive the switch', (tester) async {
    await pump(tester, 800);
    await tester.tap(find.byType(TextField).first);
    await tester.enterText(find.byType(TextField).first, 'ales');
    final before = tester.state(find.byType(FlumaelTextField).first);

    await pump(tester, 400);
    expect(user.text, 'ales');
    expect(
      tester.state(find.byType(FlumaelTextField).first),
      same(before),
      reason: 'the same field, moved — not rebuilt',
    );
    final focused = FocusManager.instance.primaryFocus;
    expect(
      focused?.context
          ?.findAncestorWidgetOfExactType<FlumaelTextField>()
          ?.label,
      'User',
    );
  });
}
