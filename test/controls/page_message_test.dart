import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A page with nothing says so in the middle of what is left of it.
void main() {
  const message = PageMessage(
    icon: AppIcons.headphones,
    title: 'Nothing here',
    message: 'It will be here.',
  );
  const dock = 156.0;

  Future<void> pump(
    WidgetTester tester,
    Widget page, {
    double keyboard = 0,
  }) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(393, 852),
            padding: EdgeInsets.only(bottom: keyboard == 0 ? dock : 0),
            viewInsets: EdgeInsets.only(bottom: keyboard),
          ),
          child: page,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The air over the message, from [above], and under it.
  (double, double) air(WidgetTester tester, double above, double taken) {
    final words = tester.getRect(
      find
          .descendant(
            of: find.byType(PageMessage),
            matching: find.byType(Column),
          )
          .first,
    );
    return (words.top - above, 852 - taken - words.bottom);
  }

  for (final (head, keyboard) in [
    (0.0, 0.0),
    (200.0, 0.0),
    (470.0, 0.0),
    (120.0, 300.0),
  ]) {
    testWidgets('under $head, with a keyboard of $keyboard', (tester) async {
      await pump(
        tester,
        Scaffold(
          resizeToAvoidBottomInset: false,
          body: PageScroll(
            slivers: [
              SliverToBoxAdapter(child: SizedBox(height: head)),
              const SliverPageMessage(child: message),
            ],
          ),
        ),
        keyboard: keyboard,
      );
      final (over, under) = air(tester, head, keyboard == 0 ? dock : keyboard);
      expect(over, moreOrLessEquals(under, epsilon: 1));
      // Without its icon only where there is little room.
      final low = head > 400;
      expect(
        find.byIcon(AppIcons.headphones),
        low ? findsNothing : findsOneWidget,
      );
      if (!low) {
        final position = tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position;
        expect(position.maxScrollExtent, 0);
      }
    });
  }

  testWidgets('in a page of the settings, under its title', (tester) async {
    await pump(
      tester,
      const SettingsPage(title: 'Title', sections: [], message: message),
    );
    final (over, under) = air(tester, 0, dock);
    final title = over - under;
    // What is over it more is the title, which ends over it.
    expect(title, greaterThan(tester.getBottomLeft(find.text('Title')).dy - 1));
    expect(title, lessThan(tester.getBottomLeft(find.text('Title')).dy + 40));
  });
}
