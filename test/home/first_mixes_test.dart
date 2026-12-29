// The wait for the first mixes: the covers go through the stage, the words are
// said once, and the mixes take their place.

import 'dart:async';

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_slider.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/views/home/for_you/stage_section.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import 'home_harness.dart';

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    await loadRealFonts();
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  /// The covers in the stage, from the left.
  List<String> covers(WidgetTester tester) {
    final found = find.descendant(
      of: find.byType(StageSection),
      matching: find.byType(CommonImage),
    );
    final at = [
      for (final e in found.evaluate())
        (
          tester.getCenter(find.byElementPredicate((x) => x == e)).dx,
          ((e.widget as CommonImage).artwork! as SingleArtworkRef).itemId,
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final (_, id) in at) id];
  }

  for (final width in [390.0, 1000.0]) {
    testWidgets('the covers take turns, then the mixes come ($width)', (
      tester,
    ) async {
      final data = HomeData()
        ..mixes = 3
        ..serverId = 'test'
        ..mixesGate = Completer();
      WavySeekBar.animate = true;
      addTearDown(() => WavySeekBar.animate = false);
      await pumpHome(
        tester,
        data,
        sections: ['for_you'],
        width: width,
        settle: false,
      );
      final said = '${l10n.mixesFirstTitle}. ${l10n.mixesFirstBody}';
      expect(find.bySemanticsLabel(said), findsOneWidget);
      expect(covers(tester).first, 'al0');

      for (var i = 0; i < 62; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(covers(tester).first, 'al1');
      expect(find.bySemanticsLabel(said), findsOneWidget);
      final height = tester.getSize(find.byType(StageSection)).height;

      WavySeekBar.animate = false;
      data.mixesGate!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // The covers go on from where they were.
      expect(
        tester
            .widgetList<CommonImage>(find.byType(CommonImage))
            .map((w) => (w.artwork! as SingleArtworkRef).itemId),
        contains('al2'),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(said), findsNothing);
      expect(find.text('Mix 0'), findsOneWidget);
      expect(tester.getSize(find.byType(StageSection)).height, height);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('with nothing to show yet, the words stand alone', (
    tester,
  ) async {
    final data = HomeData()
      ..recent = []
      ..mixesGate = Completer();
    await pumpHome(tester, data, sections: ['for_you'], width: 1000);
    expect(covers(tester), isEmpty);
    expect(find.text(l10n.mixesFirstTitle), findsWidgets);
    data.mixesGate!.complete();
    await tester.pumpAndSettle();
  });
}
