// The control family from the keyboard, a screen reader and a finger.
//
// Whatever is built on `Pressable` is reached with Tab, pressed with Enter or
// Space, and shows a focus ring; a labelled pill is read once; a loading button
// does not fire; the section tabs have a tap action for a screen reader, and a
// slider is a slider.

import 'dart:ui' show Tristate;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/flumael_slider.dart';
import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/section_tabs.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child, {double textScale = 1}) => MaterialApp(
  theme: AppTheme.light,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(body: Center(child: child)),
    ),
  ),
);

void main() {
  group('keyboard', () {
    testWidgets('Tab reaches every control; Enter and Space press it', (
      tester,
    ) async {
      final log = <String>[];
      await tester.pumpWidget(
        _app(
          Wrap(
            children: [
              FlumaelButton(label: 'Play', onTap: () => log.add('button')),
              FlumaelIconButton(
                icon: AppIcons.skip_next,
                tooltip: 'Next',
                onTap: () => log.add('icon'),
              ),
              FlumaelChip(label: 'Songs', onTap: () => log.add('chip')),
            ],
          ),
        ),
      );

      for (final (key, expected) in [
        (LogicalKeyboardKey.enter, 'button'),
        (LogicalKeyboardKey.space, 'icon'),
        (LogicalKeyboardKey.enter, 'chip'),
      ]) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(key);
        await tester.pump(const Duration(milliseconds: 200));
        expect(log.last, expected);
      }
      expect(log, ['button', 'icon', 'chip']);
    });

    testWidgets('disabled is skipped; loading keeps focus but does not fire', (
      tester,
    ) async {
      var fired = 0;
      await tester.pumpWidget(
        _app(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FlumaelButton(label: 'Off', onTap: null),
              FlumaelButton(label: 'Busy', loading: true, onTap: () => fired++),
            ],
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(
        find.ancestor(
          of: find.byWidget(focused.widget),
          matching: find.text('Off'),
        ),
        findsNothing,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.tap(find.text('Busy'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(fired, 0);
    });

    testWidgets('the focus shows for the keyboard only, never after a tap', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Pressable(
            onTap: () {},
            builder: (context, s) => Text(s.focused ? 'ring' : 'none'),
          ),
        ),
      );
      await tester.tap(find.text('none'));
      await tester.pump();
      expect(find.text('none'), findsOneWidget, reason: 'a tap shows no ring');

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(find.text('ring'), findsOneWidget);
    });

    testWidgets('a switch toggles on Space', (tester) async {
      var on = false;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => FlumaelSwitch(
              value: on,
              semanticLabel: 'Reduce motion',
              onChanged: (v) => setState(() => on = v),
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(on, isTrue);
    });

    testWidgets('Enter on a destructive confirm cancels', (tester) async {
      bool? answer;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => FlumaelButton(
              label: 'Delete',
              onTap: () async => answer = await showDestructiveConfirm(
                context,
                title: 'Delete it?',
                confirmLabel: 'Delete for good',
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete for good'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Delete for good'), findsNothing);
      expect(answer, isFalse);
    });

    testWidgets('a segmented choice is made with Tab and Space, and says '
        'which one is chosen', (tester) async {
      final handle = tester.ensureSemantics();
      var chosen = 'Low';
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => FlumaelSegmented<String>(
              segments: const [('Low', 'Low'), ('High', 'High')],
              selected: chosen,
              onSelected: (v) => setState(() => chosen = v),
            ),
          ),
        ),
      );
      Tristate selected(String label) => tester
          .getSemantics(find.text(label))
          .getSemanticsData()
          .flagsCollection
          .isSelected;
      expect(selected('Low'), Tristate.isTrue);
      expect(selected('High'), Tristate.isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(chosen, 'High');
      expect(selected('High'), Tristate.isTrue);
      expect(selected('Low'), Tristate.isFalse);
      handle.dispose();
    });

    testWidgets('a slider steps with the arrows, and ends each step', (
      tester,
    ) async {
      var value = 0.5;
      final ends = <double>[];
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            child: StatefulBuilder(
              builder: (context, setState) => FlumaelSlider(
                value: value,
                divisions: 10,
                onChanged: (v) => setState(() => value = v),
                onChangeEnd: ends.add,
              ),
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(value, closeTo(0.6, 1e-9));
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(value, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(value, 1);
      expect(ends, hasLength(3));
    });
  });

  group('screen reader', () {
    testWidgets('a labelled button is read once', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(FlumaelButton(label: 'Save', icon: AppIcons.check, onTap: () {})),
      );
      final node = tester.getSemantics(find.text('Save'));
      expect(node.label, 'Save');
      expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
      handle.dispose();
    });

    testWidgets('a section tab can be pressed, not only read', (tester) async {
      final handle = tester.ensureSemantics();
      var pressed = -1;
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 500,
            child: SectionTabs(
              labels: const ['Albums', 'Artists'],
              selected: 0,
              onSelected: (i) => pressed = i,
            ),
          ),
        ),
      );
      final node = tester.getSemantics(find.bySemanticsLabel('Artists'));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      tester.semantics.tap(find.semantics.byLabel('Artists'));
      await tester.pump();
      expect(pressed, 1);
      handle.dispose();
    });

    testWidgets('a slider is adjustable, with its label and value', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var value = 0.4;
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            child: StatefulBuilder(
              builder: (context, setState) => FlumaelSlider(
                value: value,
                semanticLabel: 'Volume',
                onChanged: (v) => setState(() => value = v),
              ),
            ),
          ),
        ),
      );
      final data = tester
          .getSemantics(find.bySemanticsLabel('Volume'))
          .getSemanticsData();
      expect(data.flagsCollection.isSlider, isTrue);
      expect(data.value, '40%');
      expect(data.hasAction(SemanticsAction.increase), isTrue);
      expect(data.hasAction(SemanticsAction.decrease), isTrue);
      handle.dispose();
    });

    testWidgets('a switch says its name and its state', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          FlumaelSwitch(
            value: true,
            semanticLabel: 'Reduce motion',
            onChanged: (_) {},
          ),
        ),
      );
      final data = tester
          .getSemantics(find.bySemanticsLabel('Reduce motion'))
          .getSemanticsData();
      expect(data.flagsCollection.isToggled, Tristate.isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });

    testWidgets('a text field is read with its label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            child: FlumaelTextField(
              label: 'Server address',
              controller: TextEditingController(),
            ),
          ),
        ),
      );
      final field = tester.getSemantics(find.byType(EditableText));
      expect(field.label, contains('Server address'));
      handle.dispose();
    });
  });

  group('touch', () {
    testWidgets('a chip takes a 48 pt finger on a phone', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(FlumaelChip(label: 'All', onTap: () => taps++)),
      );
      final r = tester.getRect(find.byType(FlumaelChip));
      expect(r.height, FlumaelTokens.controlM);
      // 3 pt above its top edge: outside the chip, inside a 48 pt target.
      await tester.tapAt(Offset(r.center.dx, r.top - 3));
      await tester.pump(const Duration(milliseconds: 200));
      expect(taps, 1);
      // And as much below it.
      await tester.tapAt(Offset(r.center.dx, r.bottom + 3));
      await tester.pump(const Duration(milliseconds: 200));
      expect(taps, 2);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('large text', () {
    testWidgets('badges, chips and fields grow instead of clipping', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const FlumaelBadge(label: '24 bit'),
                FlumaelChip(label: 'Songs', onTap: () {}),
                FlumaelTextField(
                  label: 'Name',
                  controller: TextEditingController(text: 'Casa'),
                ),
              ],
            ),
          ),
          textScale: 2,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(FlumaelBadge)).height, greaterThan(20));
      expect(
        tester.getSize(find.byType(FlumaelChip)).height,
        greaterThan(FlumaelTokens.controlS),
      );
    });
  });
}
