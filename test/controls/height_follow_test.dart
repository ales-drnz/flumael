import 'dart:io';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/views/settings/pages/playback/widgets/effect_row.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget page(Widget? child, {required bool reduced}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: Column(
        children: [
          HeightFollow(child: child),
          const Text('under'),
        ],
      ),
    ),
  );
  const box = SizedBox(height: 80, width: double.infinity);
  double under(WidgetTester tester) => tester.getTopLeft(find.text('under')).dy;

  testWidgets('what is under it moves along', (tester) async {
    await tester.pumpWidget(page(null, reduced: false));
    expect(under(tester), 0);
    await tester.pumpWidget(page(box, reduced: false));
    await tester.pump(const Duration(milliseconds: 60));
    expect(under(tester), inExclusiveRange(0, 80));
    await tester.pumpAndSettle();
    expect(under(tester), 80);
  });

  testWidgets('with reduced motion it is there at once', (tester) async {
    await tester.pumpWidget(page(null, reduced: true));
    await tester.pumpWidget(page(box, reduced: true));
    expect(tester.takeException(), isNull);
    expect(under(tester), 80);
  });

  /// How much of the content is seen, from the layer it is painted in.
  double shown(WidgetTester tester) {
    final layers = tester.layers.whereType<OpacityLayer>();
    return layers.isEmpty ? 1 : layers.last.alpha! / 255;
  }

  const ms = Duration(milliseconds: 1);

  testWidgets('what closes stays, fading, until its space is gone', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final content = SizedBox(
      height: 80,
      child: TextButton(
        focusNode: focus,
        onPressed: () => taps++,
        child: const Text('inside'),
      ),
    );
    await tester.pumpWidget(page(content, reduced: false));
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    expect(find.semantics.byLabel('inside'), findsOne);

    await tester.pumpWidget(page(null, reduced: false));
    expect(under(tester), 80, reason: 'it starts from where it was');
    await tester.pump(ms * 30);
    expect(find.text('inside'), findsOneWidget);
    expect(under(tester), inExclusiveRange(0, 80));
    expect(shown(tester), inExclusiveRange(0, 1));
    expect(focus.hasFocus, isFalse);
    expect(find.semantics.byLabel('inside'), findsNothing);
    await tester.tapAt(const Offset(400, 10));
    expect(taps, 0);

    // Faded before the space is closed.
    await tester.pump(FlumaelMotion.micro - ms * 30);
    expect(under(tester), greaterThan(0));
    await tester.pump(FlumaelMotion.swapOut - FlumaelMotion.micro + ms * 20);
    await tester.pump();
    expect(under(tester), 0);
    expect(find.text('inside'), findsNothing);
    semantics.dispose();
  });

  testWidgets('what opens is seen from its first third', (tester) async {
    await tester.pumpWidget(page(null, reduced: false));
    await tester.pumpWidget(page(const _Counter(), reduced: false));
    await tester.pump(ms * 70);
    expect(under(tester), greaterThan(0));
    expect(tester.renderObject(find.byType(HeightFollow)), paintsNothing);
    await tester.pump(ms * 90);
    expect(shown(tester), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(shown(tester), 1);
    expect(under(tester), 80);
  });

  testWidgets('turned round on the way, it goes on from where it is', (
    tester,
  ) async {
    await tester.pumpWidget(page(const _Counter(), reduced: false));
    await tester.tap(find.byType(_Counter));
    await tester.pumpWidget(page(null, reduced: false));
    await tester.pump(ms * 40);
    final (height, opacity) = (under(tester), shown(tester));
    expect(height, inExclusiveRange(0, 80));

    await tester.pumpWidget(page(const _Counter(), reduced: false));
    expect(under(tester), closeTo(height, 0.01));
    expect(shown(tester), closeTo(opacity, 0.01));
    await tester.pump(ms * 40);
    expect(under(tester), greaterThan(height));
    expect(shown(tester), greaterThan(opacity));
    await tester.pumpAndSettle();
    expect(under(tester), 80);
    expect(find.text('1'), findsOneWidget, reason: 'its state was lost');

    // And opening, closed again.
    await tester.pumpWidget(page(null, reduced: false));
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(const _Counter(), reduced: false));
    await tester.pump(ms * 100);
    final opened = under(tester);
    await tester.pumpWidget(page(null, reduced: false));
    expect(under(tester), closeTo(opened, 0.01));
    await tester.pumpAndSettle();
    expect(under(tester), 0);
    expect(find.byType(_Counter), findsNothing);
  });

  testWidgets('a content that stays and changes size is followed', (
    tester,
  ) async {
    await tester.pumpWidget(page(box, reduced: false));
    await tester.pumpWidget(
      page(const SizedBox(height: 160, width: double.infinity), reduced: false),
    );
    await tester.pump(ms * 60);
    expect(under(tester), inExclusiveRange(80, 160));
    await tester.pumpAndSettle();
    expect(under(tester), 160);
  });

  testWidgets('with reduced motion it is gone at once', (tester) async {
    await tester.pumpWidget(page(box, reduced: true));
    await tester.pumpWidget(page(null, reduced: true));
    expect(under(tester), 0);
    expect(tester.hasRunningAnimations, isFalse);

    // Turned on while it closes: nothing goes on moving.
    await tester.pumpWidget(page(box, reduced: false));
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(null, reduced: false));
    await tester.pump(ms * 40);
    await tester.pumpWidget(page(null, reduced: true));
    expect(under(tester), 0);
  });

  for (final reduced in [false, true]) {
    testWidgets("an effect's figures open and close "
        '(reduced motion $reduced)', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: Scaffold(
            body: Column(
              children: [
                EffectRow(
                  title: 'Effect',
                  description: 'What it does',
                  value: true,
                  onChanged: (_) {},
                  steps: [(label: 'Light', chosen: true, set: () {})],
                  byHand: const [SizedBox(height: 80, child: Text('figures'))],
                ),
                const Text('under'),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(AppIcons.keyboard_arrow_down));
      await tester.pumpAndSettle();
      final closed = under(tester);
      double turn() => tester
          .widget<RotationTransition>(
            find
                .ancestor(
                  of: find.byIcon(AppIcons.expand_more),
                  matching: find.byType(RotationTransition),
                )
                .first,
          )
          .turns
          .value;
      Future<void> toggle() async {
        await tester.tap(find.byIcon(AppIcons.expand_more));
        await tester.pump();
        // The card's own space, which holds this one, follows it a frame
        // behind and never the other way.
        final way = [under(tester)];
        for (var i = 0; i < 4; i++) {
          await tester.pump(ms * 16);
          way.add(under(tester));
        }
        final sorted = [...way]..sort();
        expect(way, anyOf(equals(sorted), equals([...sorted.reversed])));
      }

      await toggle();
      if (reduced) {
        expect(under(tester), closed + 80);
        expect(turn(), 0.5);
      } else {
        expect(under(tester), inExclusiveRange(closed, closed + 80));
        expect(turn(), inExclusiveRange(0, 0.5));
      }
      await tester.pumpAndSettle();
      expect(under(tester), closed + 80);

      await toggle();
      expect(find.text('figures'), reduced ? findsNothing : findsOneWidget);
      expect(turn(), reduced ? 0 : inExclusiveRange(0, 0.5));
      await tester.pumpAndSettle();
      expect(under(tester), closed);
      expect(find.text('figures'), findsNothing);
    });
  }

  test('it is the only AnimatedSize', () {
    final users = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => f.readAsStringSync().contains('AnimatedSize('))
        .map((f) => f.uri.pathSegments.last);
    expect(users, ['height_follow.dart']);
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _taps++),
    child: ColoredBox(
      color: Colors.white,
      child: SizedBox(
        height: 80,
        width: double.infinity,
        child: Text('$_taps'),
      ),
    ),
  );
}
