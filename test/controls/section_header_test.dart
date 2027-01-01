import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<Size> note(WidgetTester tester, String title, String note) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(width: 353, child: SectionHeader(title, note: note)),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text(note)).right, 353 + (800 - 353) / 2);
    return tester.getSize(find.text(note));
  }

  testWidgets('a note takes the width of its words, two fifths at most', (
    tester,
  ) async {
    final short = await note(tester, 'Salvati in automatico', '9 MB');
    expect(short.width, lessThan(80));
    final long = await note(
      tester,
      'Salvati',
      'una nota molto lunga che non sta su una sola riga',
    );
    expect(long.width, lessThanOrEqualTo(353 * 2 / 5));
  });
}
