import 'dart:async';
import 'dart:typed_data';

import 'package:flumael/player/audio/providers/spectrum_provider.dart';
import 'package:flumael/shared/widgets/library/music_visualizer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/rebuilds.dart';

const _colour = Color(0xFF39B8B0);

/// The bars, each [heights] tall in the 16 by 14 of the mark: 3.2 wide, 1.6
/// apart, centred.
PaintPattern _bars(List<double> heights) {
  var pattern = paints;
  for (final (i, h) in heights.indexed) {
    pattern = pattern
      ..rrect(
        rrect: RRect.fromRectAndRadius(
          Rect.fromLTWH(1.6 + i * 4.8, (14 - h) / 2, 3.2, h),
          const Radius.circular(2),
        ),
        color: _colour,
      );
  }
  return pattern;
}

void main() {
  late StreamController<Float32List> bands;
  late ValueNotifier<bool> seen;

  Future<void> pump(WidgetTester tester, {bool reduceMotion = false}) async {
    bands = StreamController.broadcast();
    addTearDown(bands.close);
    seen = ValueNotifier(true);
    addTearDown(seen.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [spectrumBandsProvider.overrideWith((_) => bands.stream)],
        child: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: Center(
            child: ValueListenableBuilder(
              valueListenable: seen,
              builder: (_, enabled, child) =>
                  TickerMode(enabled: enabled, child: child!),
              child: const MusicVisualizer(color: _colour),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> read(WidgetTester tester, List<double> values) async {
    bands.add(Float32List.fromList(values));
    await tester.pump();
    await tester.pump();
  }

  final bars = find.descendant(
    of: find.byType(MusicVisualizer),
    matching: find.byType(CustomPaint),
  );

  testWidgets('a reading paints, and builds and lays out nothing', (
    tester,
  ) async {
    await pump(tester);
    expect(bars, _bars([7.7, 14, 10.5]));
    final builds = await rebuildsDuring(() async {
      await read(tester, [0, 0.5, 1]);
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.renderObject(bars).debugNeedsLayout, isFalse);
      await tester.pump(const Duration(milliseconds: 60));
    });
    expect(bars, _bars([2.8, 8.4, 14]));
    expect(builds[MusicVisualizer], isNull);
    expect(builds[CustomPaint], isNull);
    // The last reading stays, with no frame asked for it.
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('silence is the rest profile', (tester) async {
    await pump(tester);
    await read(tester, [1, 1, 1]);
    await tester.pump(const Duration(milliseconds: 100));
    await read(tester, [0.01, 0, 0]);
    await tester.pump(const Duration(milliseconds: 100));
    expect(bars, _bars([7.7, 14, 10.5]));
  });

  testWidgets('out of sight it rests and listens to nothing', (tester) async {
    await pump(tester);
    await read(tester, [0, 0, 1]);
    expect(bands.hasListener, isTrue);
    seen.value = false;
    await tester.pumpAndSettle();
    expect(bands.hasListener, isFalse);
    expect(bars, _bars([7.7, 14, 10.5]));
    seen.value = true;
    await tester.pump();
    expect(bands.hasListener, isTrue);
  });

  testWidgets('under reduce motion too', (tester) async {
    await pump(tester, reduceMotion: true);
    expect(bands.hasListener, isFalse);
    expect(bars, _bars([7.7, 14, 10.5]));
  });
}
