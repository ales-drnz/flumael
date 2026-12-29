// The theme a message fades by is the message's alone.

import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/message_place.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final shielded in [true, false]) {
    testWidgets('a reader of the theme in the page '
        '${shielded ? 'is not built' : 'without its own theme is built'} '
        'by a fade', (tester) async {
      final player = AnimationController(vsync: tester, value: 0);
      addTearDown(player.dispose);
      var builds = 0;
      final reader = Builder(
        builder: (context) {
          Theme.of(context);
          builds++;
          return const Text('page');
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => MessagePlace(
              place: 'page',
              inset: EdgeInsets.zero,
              player: player,
              child: Scaffold(
                body: shielded
                    ? Theme(data: Theme.of(context), child: reader)
                    : reader,
              ),
            ),
          ),
        ),
      );
      showAppMessage(
        ScaffoldMessenger.of(tester.element(find.text('page'))),
        'Added',
      );
      await tester.pumpAndSettle();
      builds = 0;
      player.value = 0.5;
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final ground = Theme.of(
        tester.element(find.byType(SnackBar)),
      ).snackBarTheme.backgroundColor!;
      expect(ground.a, 0);
      expect(builds, shielded ? 0 : greaterThan(5));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });
  }
}
