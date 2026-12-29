import 'package:flumael/infrastructure/room/growing_wait.dart';
import 'package:flumael/infrastructure/room/wire_values.dart';
import 'package:flutter_test/flutter_test.dart';

/// What keeps a peer from asking too often, or from filling the memory.
void main() {
  group('GrowingWait', () {
    late DateTime now;
    late GrowingWait wait;

    setUp(() {
      now = DateTime(2026);
      wait = GrowingWait(
        first: const Duration(seconds: 10),
        longest: const Duration(seconds: 30),
        max: 2,
        now: () => now,
      );
    });

    /// How many seconds are left for [key].
    int left(String key) {
      final from = now;
      var s = 0;
      while (wait.holds(key)) {
        now = from.add(Duration(seconds: ++s));
      }
      now = from;
      return s;
    }

    int grown(String key) {
      wait.grow(key);
      return left(key);
    }

    test('it doubles, up to its longest', () {
      expect(wait.holds('a'), isFalse);
      final waits = [for (var i = 0; i < 4; i++) grown('a')];
      expect(waits, [10, 20, 30, 30]);
    });

    test('forgotten, it starts again', () {
      wait
        ..grow('a')
        ..grow('a')
        ..forget('a');
      expect(wait.holds('a'), isFalse);
      wait.grow('a');
      expect(left('a'), 10);
    });

    test('the oldest key goes first', () {
      wait
        ..grow('a')
        ..grow('b')
        ..grow('c');
      expect(wait.holds('a'), isFalse);
      expect(wait.holds('b') && wait.holds('c'), isTrue);
    });
  });

  test('a rate starts again when its window is over', () {
    var now = DateTime(2026);
    final rate = RateLimit(
      most: 2,
      window: const Duration(minutes: 1),
      now: () => now,
    );
    expect([for (var i = 0; i < 3; i++) rate.take('a')], [true, true, false]);
    expect(rate.take('b'), isTrue);
    now = now.add(const Duration(minutes: 1));
    expect(rate.take('a'), isTrue);
  });

  test('a full map keeps what it has, and takes its news', () {
    final into = {'a': 1, 'b': 2};
    expect(keepBounded(into, 'c', 3, max: 2), isFalse);
    expect(keepBounded(into, 'a', 9, max: 2), isTrue);
    expect(into, {'a': 9, 'b': 2});
  });

  test('a number that is not one is nothing', () {
    expect(wireInt(double.nan), isNull);
    expect(wireInt(double.infinity), isNull);
    expect(wireInt('7'), isNull);
    expect(wireInt(7.4), 7);
  });
}
