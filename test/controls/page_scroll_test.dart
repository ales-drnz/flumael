// The way back to the top of a page: its arrow, when it comes and how long it
// stays, and what asks for the same.

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the arrow stays until the top is near, and goes there', (
    tester,
  ) async {
    // A tall window: three quarters of it would be a long way.
    tester.view.physicalSize = const Size(1000, 1300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: const Scaffold(
          body: PageScroll(
            slivers: [SliverToBoxAdapter(child: SizedBox(height: 6000))],
          ),
        ),
      ),
    );
    final arrow = find.byIcon(AppIcons.arrow_upward);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    Future<void> at(double pixels) async {
      position.jumpTo(pixels);
      await tester.pumpAndSettle();
    }

    await at(500);
    expect(arrow, findsNothing);
    await at(700);
    expect(arrow, findsOneWidget);
    for (final up in [500.0, 300.0, 120.0]) {
      await at(up);
      expect(arrow, findsOneWidget, reason: 'back up to $up');
    }
    await at(80);
    expect(arrow, findsNothing);

    await at(3000);
    await tester.tap(arrow);
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
    expect(arrow, findsNothing);

    // As pressing the section it is in does.
    await at(300);
    PageTop.ask();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(position.pixels, inExclusiveRange(0, 300));
    await tester.pumpAndSettle();
    expect(position.pixels, 0);

    // A page under another one is left where it was.
    await at(300);
    Navigator.of(
      tester.element(find.byType(PageScroll)),
    ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();
    PageTop.ask();
    await tester.pumpAndSettle();
    expect(position.pixels, 300);
  });
}
