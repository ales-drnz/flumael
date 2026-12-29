// Reduce motion (the setting, or the system's flag): movement takes no time, a
// swap of surface becomes a plain fade (FlumaelMotion). Each case runs with the
// flag off too, so it proves the assertion can fail.

import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/section_tabs.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app({required bool reduce, required Widget home}) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: AppTheme.light,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
    child: child!,
  ),
  home: home,
);

void main() {
  group('section tabs', () {
    // The row scrolls the chosen name into view: at once under reduce
    // motion, over a few frames otherwise.
    for (final reduce in [false, true]) {
      testWidgets('the chosen name is brought into view '
          '(reduce motion ${reduce ? 'on' : 'off'})', (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        Future<void> pump(int selected) => tester.pumpWidget(
          _app(
            reduce: reduce,
            home: Scaffold(
              body: SectionTabs(
                labels: const ['Albums', 'Artists', 'Songs', 'Genres'],
                selected: selected,
                onSelected: (_) {},
              ),
            ),
          ),
        );
        double offset() => tester
            .state<ScrollableState>(find.byType(Scrollable))
            .position
            .pixels;

        await pump(0);
        await tester.pumpAndSettle();
        expect(offset(), 0);
        await pump(3);
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 16));
        final soon = offset();
        await tester.pumpAndSettle();
        final end = offset();
        expect(end, greaterThan(0));
        expect(soon, reduce ? end : lessThan(end));
      });
    }
  });

  group('the desktop sheet', () {
    for (final reduce in [false, true]) {
      testWidgets(
        'reduce motion ${reduce ? 'on: a plain fade' : 'off: it '
                  'settles from smaller'}',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          late BuildContext ctx;
          await tester.pumpWidget(
            _app(
              reduce: reduce,
              home: Scaffold(
                body: Builder(
                  builder: (context) {
                    ctx = context;
                    return const SizedBox.expand();
                  },
                ),
              ),
            ),
          );
          unawaited(
            showFlumaelSheet<void>(ctx, builder: (_) => const Text('Hello')),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          final scale = tester
              .widget<ScaleTransition>(
                find
                    .ancestor(
                      of: find.text('Hello'),
                      matching: find.byType(ScaleTransition),
                    )
                    .first,
              )
              .scale
              .value;
          if (reduce) {
            expect(scale, 1.0);
            // A micro fade: done by its end.
            await tester.pump(FlumaelMotion.micro);
            final fade = tester.widget<FadeTransition>(
              find
                  .ancestor(
                    of: find.text('Hello'),
                    matching: find.byType(FadeTransition),
                  )
                  .first,
            );
            expect(fade.opacity.value, 1.0);
          } else {
            expect(scale, lessThan(1.0));
          }
          await tester.pumpAndSettle();
        },
      );
    }
  });
}
