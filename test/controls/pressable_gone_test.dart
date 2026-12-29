import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A control can leave the screen under the finger: its gesture is cancelled
/// while its subtree is being taken down.
void main() {
  testWidgets('a control removed while it is held', (tester) async {
    Widget app({required bool shown}) => MaterialApp(
      theme: AppTheme.light,
      home: Center(
        child: shown
            ? Pressable(
                onTap: () {},
                shape: const ControlShape.pill(),
                pressedShape: const ControlShape.rounded(8),
                child: const SizedBox.square(dimension: 80),
              )
            : const SizedBox(),
      ),
    );
    await tester.pumpWidget(app(shown: true));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(Pressable)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(app(shown: false));
    expect(tester.takeException(), isNull);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
