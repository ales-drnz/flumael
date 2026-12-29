import 'dart:ui';

import 'package:flumael/shared/services/desktop_window.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(SharedPreferences, WindowPlacementStore)> store([
    Map<String, Object> saved = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    return (prefs, WindowPlacementStore(prefs));
  }

  test(
    'a window never placed opens in the middle at the default size',
    () async {
      final (_, placement) = await store();
      expect(placement.size, WindowPlacementStore.defaultSize);
      expect(placement.position, isNull);
    },
  );

  test('the first size is a computer\'s, and never larger than the screen', () {
    expect(WindowPlacementStore.firstSize(null), const Size(1280, 800));
    expect(
      WindowPlacementStore.firstSize(const Size(1920, 1080)),
      const Size(1280, 800),
    );
    expect(
      WindowPlacementStore.firstSize(const Size(1280, 800)),
      const Size(1280, 704),
    );
    // Under the least size the window keeps that one.
    expect(
      WindowPlacementStore.firstSize(const Size(1024, 600)),
      const Size(1024, 700),
    );
  });

  test('a saved size stays, whatever the screen', () async {
    final (prefs, _) = await store({
      'window_width': 800.0,
      'window_height': 800.0,
    });
    final placement = WindowPlacementStore(
      prefs,
      screen: const Size(1920, 1080),
    );
    expect(placement.size, const Size(800, 800));
  });

  testWidgets('a drag is saved once, where it ended', (tester) async {
    final (prefs, placement) = await store();
    var reads = 0;
    for (var i = 1; i <= 20; i++) {
      placement.windowChanged(() {
        reads++;
        return (position: Offset(i * 10, i * 5), size: Size(800.0 + i, 900));
      });
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(prefs.getDouble('window_width'), isNull);

    await tester.pump(placement.delay);
    expect(reads, 1);
    expect(placement.size, const Size(820, 900));
    expect(placement.position, const Offset(200, 100));
  });

  testWidgets('a maximized or minimized window keeps the place before it', (
    tester,
  ) async {
    final (_, placement) = await store({
      'window_width': 1100.0,
      'window_height': 760.0,
      'window_x': 40.0,
      'window_y': 30.0,
    });
    placement.windowChanged(() => null);
    await tester.pump(placement.delay);
    placement.windowChanged(
      () => (position: const Offset(-32000, -32000), size: Size.zero),
    );
    await tester.pump(placement.delay);

    expect(placement.size, const Size(1100, 760));
    expect(placement.position, const Offset(40, 30));
  });
}
