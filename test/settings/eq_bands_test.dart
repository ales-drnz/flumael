import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/views/settings/pages/playback/widgets/eq_bands.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// The equalizer's bands: usable from the keyboard, one adjustable node per band,
// and a touch drag that starts away from the knobs scrolls the page instead of
// grabbing the nearest band. A gesture taken away never commits.
void main() {
  const bands = [
    '31',
    '62',
    '125',
    '250',
    '500',
    '1k',
    '2k',
    '4k',
    '8k',
    '16k',
  ];
  const width = 400.0;
  const height = 250.0;
  late List<List<double>> commits;

  Future<ScrollController> pump(
    WidgetTester tester, {
    bool enabled = true,
  }) async {
    tester.view.physicalSize = const Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    commits = [];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ListView(
            controller: scroll,
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                width: width,
                height: height,
                child: EqBands(
                  gains: List.filled(10, 0),
                  bands: bands,
                  enabled: enabled,
                  onChangeEnd: commits.add,
                ),
              ),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      ),
    );
    return scroll;
  }

  // Band i's knob at 0 dB, in their own layout.
  Offset knob(int i) => Offset(22 + i * (width - 44) / 9, (height - 44) / 2);

  testWidgets('Tab focuses it; arrows pick a band and move it', (tester) async {
    await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(commits, hasLength(1));
    expect(commits.single[2], 0.5);
    expect(commits.single.where((g) => g != 0), hasLength(1));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(commits.last[2], -0.5);
  });

  testWidgets('each band is an adjustable node with its value', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    final node = find.bySemanticsLabel('1k Hz band');
    expect(node, findsOneWidget);
    final data = tester.getSemantics(node).getSemanticsData();
    expect(data.flagsCollection.isSlider, isTrue);
    expect(data.value, '0.0 dB');
    expect(data.increasedValue, '+0.5 dB');
    expect(data.hasAction(SemanticsAction.increase), isTrue);

    final band = tester.getSemantics(node);
    band.owner!.performAction(band.id, SemanticsAction.increase);
    await tester.pump();
    expect(commits.single[5], 0.5);
    handle.dispose();
  });

  testWidgets('a touch drag away from the knobs scrolls, and sets nothing', (
    tester,
  ) async {
    final scroll = await pump(tester);
    // Between the first two bands, well above the 0 dB line.
    await tester.dragFrom(
      Offset((knob(0).dx + knob(1).dx) / 2, 20),
      const Offset(0, -150),
    );
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(commits, isEmpty);
  });

  testWidgets('a touch drag on a knob moves its band, committed once', (
    tester,
  ) async {
    final scroll = await pump(tester);
    await tester.dragFrom(knob(3), const Offset(0, -40));
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
    expect(commits, hasLength(1));
    expect(commits.single[3], greaterThan(0));
    expect(commits.single.where((g) => g != 0), hasLength(1));
  });

  testWidgets('a cancelled drag puts the curve back, uncommitted', (
    tester,
  ) async {
    await pump(tester);
    final g = await tester.startGesture(knob(4));
    await g.moveBy(const Offset(0, -30));
    await g.moveBy(const Offset(0, -30));
    await tester.pump();
    await g.cancel();
    await tester.pumpAndSettle();
    expect(commits, isEmpty);
  });

  testWidgets('off, it takes no focus and no drag', (tester) async {
    await pump(tester, enabled: false);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.dragFrom(knob(2), const Offset(0, -40));
    await tester.pumpAndSettle();
    expect(commits, isEmpty);
  });
}
