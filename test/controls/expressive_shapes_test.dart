import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/button_groups.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Material's own measures, which the app's controls are drawn to.
void main() {
  Widget page(Widget child, {Brightness brightness = Brightness.light}) =>
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: brightness == Brightness.light ? AppTheme.light : AppTheme.dark,
        home: Scaffold(body: Center(child: child)),
      );

  ControlShape? shapeOf(WidgetTester tester, String label) => tester
      .widget<Pressable>(
        find.ancestor(of: find.text(label), matching: find.byType(Pressable)),
      )
      .shape;

  testWidgets('a filter is 32 high, its corner 12 until it is on', (
    tester,
  ) async {
    await tester.pumpWidget(
      page(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FlumaelChip(label: 'Off', onTap: () {}),
            FlumaelChip(label: 'On', selected: true, onTap: () {}),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byType(FlumaelChip).first).height, 32);
    expect(shapeOf(tester, 'Off'), const ControlShape.rounded(12));
    expect(shapeOf(tester, 'On'), const ControlShape.rounded(16));
  });

  testWidgets('a line of filters is felt from 48', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      page(
        ChipLine(
          children: [FlumaelChip(label: 'All', onTap: () => taps++)],
        ),
      ),
    );
    final r = tester.getRect(find.byType(FlumaelChip));
    await tester.tapAt(Offset(r.center.dx, r.top - 3));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tapAt(Offset(r.center.dx, r.bottom + 3));
    await tester.pump(const Duration(milliseconds: 200));
    expect(taps, 2);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('what is chosen in a group is a pill, in the middle too', (
    tester,
  ) async {
    await tester.pumpWidget(
      page(
        ConnectedButtonGroup<int>(
          items: const [
            GroupItem(0, 'A'),
            GroupItem(1, 'B'),
            GroupItem(2, 'C'),
          ],
          selected: 1,
          onSelected: (_) {},
        ),
      ),
    );
    final chosen = shapeOf(tester, 'B')!.corners!;
    expect(chosen.topLeft, chosen.topRight);
    expect(chosen.topLeft.x, greaterThanOrEqualTo(20));
  });

  testWidgets('a field has Material\'s corner and its line while written in', (
    tester,
  ) async {
    final text = TextEditingController();
    addTearDown(text.dispose);
    await tester.pumpWidget(
      page(FlumaelTextField(label: 'Name', controller: text)),
    );
    final d = tester.widget<TextField>(find.byType(TextField)).decoration!;
    expect(d.filled, isTrue);
    final line = d.focusedBorder! as OutlineInputBorder;
    expect(
      line.borderRadius,
      BorderRadius.circular(FlumaelTokens.radiusControl),
    );
    expect(line.borderSide.width, 2);
    expect(tester.getSize(find.byType(TextField)).height, 56);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'on a window\'s dialog every fill is seen, ${brightness.name}',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        late Color segment, control, inSegment;
        late FillSurface level;
        await tester.pumpWidget(
          page(
            brightness: brightness,
            Builder(
              builder: (context) => TextButton(
                onPressed: () => showFlumaelSheet<void>(
                  context,
                  builder: (context) {
                    level = FillLevel.of(context);
                    segment = FillLevel.segment(context);
                    control = FillLevel.control(context);
                    return FillLevel(
                      surface: FillSurface.segment,
                      child: Builder(
                        builder: (context) {
                          inSegment = FillLevel.control(context);
                          return const SizedBox(height: 80, width: 600);
                        },
                      ),
                    );
                  },
                ),
                child: const Text('open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        final t = FlumaelTokens.of(tester.element(find.text('open')));
        expect(level, FillSurface.dialog);
        expect({t.surfaceContainerHigh, segment, control}, hasLength(3));
        expect(inSegment, isNot(segment));
      },
    );
  }
}
