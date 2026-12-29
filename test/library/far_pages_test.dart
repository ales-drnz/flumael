// The pages of a list read out of order: only where the rows stopped, once
// each, and nothing after the list became another one.
import 'dart:async';

import 'package:flumael/shared/controllers/far_pages.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<int> asked;
  late List<Object> errors;
  Completer<void>? gate;
  var fail = false;

  FarPages<int> make() {
    final far = FarPages<int>(
      fetchPage: (start) async {
        asked.add(start);
        await gate?.future;
        if (fail) throw StateError('no');
        return [for (var i = start; i < start + 50 && i < 960; i++) i];
      },
      onError: (e, _) => errors.add(e),
    );
    addTearDown(far.dispose);
    return far;
  }

  setUp(() {
    asked = [];
    errors = [];
    gate = null;
    fail = false;
  });

  testWidgets('rows that go by ask for nothing, where they stop is read once', (
    tester,
  ) async {
    final far = make();
    for (var i = 0; i < 900; i++) {
      far.want(i);
    }
    expect(asked, isEmpty);
    await tester.pump(const Duration(milliseconds: 100));
    expect(asked, [750, 800, 850]);
    expect(far.at(899), 899);
    expect(far.at(0), isNull);
    far.want(899);
    await tester.pump(const Duration(milliseconds: 100));
    expect(asked, hasLength(3));
  });

  testWidgets('a short last page has nothing past its end', (tester) async {
    final far = make()..want(955);
    await tester.pump(const Duration(milliseconds: 100));
    expect(far.at(959), 959);
    expect(far.at(960), isNull);
  });

  testWidgets('a page that lands after the list changed is dropped', (
    tester,
  ) async {
    gate = Completer();
    final far = make()..want(100);
    await tester.pump(const Duration(milliseconds: 100));
    far.clear();
    gate!.complete();
    await tester.pump();
    expect(far.at(100), isNull);
  });

  testWidgets('a failure is said, and the page can be asked for again', (
    tester,
  ) async {
    fail = true;
    final far = make()..want(100);
    await tester.pump(const Duration(milliseconds: 100));
    expect(errors, hasLength(1));
    fail = false;
    far.want(100);
    await tester.pump(const Duration(milliseconds: 100));
    expect(far.at(100), 100);
  });
}
