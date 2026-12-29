import 'package:flumael/shared/widgets/flumael/equal_buttons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _a = Key('a');
const _b = Key('b');

Future<void> _pump(
  WidgetTester tester,
  double room, {
  bool start = false,
  bool middle = false,
}) => tester.pumpWidget(
  Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: room,
        child: EqualButtons(
          start: start,
          middle: middle,
          children: const [
            IntrinsicWidth(key: _a, child: SizedBox(width: 90, height: 40)),
            IntrinsicWidth(key: _b, child: SizedBox(width: 140, height: 40)),
          ],
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('side by side they are as wide as the widest, at the end', (
    tester,
  ) async {
    await _pump(tester, 400);
    expect(tester.getRect(find.byKey(_b)).right, 400);
    expect(tester.getSize(find.byKey(_a)), tester.getSize(find.byKey(_b)));
    expect(
      tester.getRect(find.byKey(_b)).left -
          tester.getRect(find.byKey(_a)).right,
      8,
    );
    await _pump(tester, 400, start: true);
    expect(tester.getRect(find.byKey(_a)).left, 0);
    await _pump(tester, 400, middle: true);
    expect(
      tester.getRect(find.byKey(_a)).left,
      400 - tester.getRect(find.byKey(_b)).right,
    );
  });

  testWidgets('without the room they are stacked, the answer on top', (
    tester,
  ) async {
    await _pump(tester, 200);
    final a = tester.getRect(find.byKey(_a));
    final b = tester.getRect(find.byKey(_b));
    expect((a.width, b.width), (200, 200));
    expect(a.top - b.bottom, 8);
  });
}
