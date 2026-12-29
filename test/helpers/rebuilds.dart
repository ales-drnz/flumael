import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The elements built while [body] runs, by the type of their widget.
Future<Map<Type, int>> rebuildsDuring(Future<void> Function() body) async {
  final counts = <Type, int>{};
  final before = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (element, _) {
    final type = element.widget.runtimeType;
    counts[type] = (counts[type] ?? 0) + 1;
  };
  try {
    await body();
  } finally {
    debugOnRebuildDirtyWidget = before;
  }
  return counts;
}

/// Frame by frame for [time].
Future<void> pumpFrames(WidgetTester tester, Duration time) async {
  const frame = Duration(milliseconds: 16);
  for (var at = Duration.zero; at < time; at += frame) {
    await tester.pump(frame);
  }
}
