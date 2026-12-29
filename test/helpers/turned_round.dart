import 'package:flutter_test/flutter_test.dart';

/// What [at] measures is on its way: [turn] sends it back, and it must slow
/// down first. A way begun anew from rest would move back at once.
Future<void> expectKeepsItsSpeed(
  WidgetTester tester,
  double Function() at,
  Future<void> Function() turn,
) async {
  const step = Duration(milliseconds: 2);
  final before = at();
  await tester.pump(step);
  final turned = at();
  final speed = turned - before;
  expect(speed, isNot(0), reason: 'it is moving');
  await turn();
  await tester.pump();
  expect(at(), moreOrLessEquals(turned, epsilon: 0.01), reason: 'no jump');
  await tester.pump(step);
  final after = (at() - turned) / speed;
  expect(after, inExclusiveRange(0.2, 1.05), reason: 'it goes on, slower');
}
