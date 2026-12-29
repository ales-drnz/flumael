// The list of shortcuts: the platform's own keys, and words for the ones
// drawn as symbols.
import 'package:flumael/shared/widgets/shortcuts/key_cap.dart';
import 'package:flumael/shared/widgets/shortcuts/shortcuts_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../player/player_harness.dart';

void main() {
  Future<void> open(WidgetTester tester) async {
    await pumpPlayer(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showShortcuts(context),
          child: const Text('open'),
        ),
      ),
      size: const Size(1000, 1000),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  for (final (platform, main, other) in [
    (TargetPlatform.linux, 'Ctrl', 'Command'),
    (TargetPlatform.macOS, 'Command', 'Ctrl'),
  ]) {
    testWidgets('on ${platform.name} it shows $main', (tester) async {
      await open(tester);
      final labels = {
        for (final k in tester.widgetList<KeyCap>(find.byType(KeyCap))) k.label,
      };
      expect(labels, contains(main));
      expect(labels, isNot(contains(other)));
      expect(labels, contains('Left arrow'));
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(platform));
  }
}
