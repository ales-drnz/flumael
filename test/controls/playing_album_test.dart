// The mark of the playing album: its bars are the engine's spectrum, on the
// cover and in the album's row, and nothing listens for them unseen.
import 'dart:async';
import 'dart:typed_data';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/player/audio/providers/spectrum_provider.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/shared/widgets/library/music_visualizer.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../library/library_harness.dart';

const _album = MediaEntity(id: 'al1', name: 'A', type: MediaItemType.album);
const _other = MediaEntity(id: 'al2', name: 'B', type: MediaItemType.album);
const _track = MediaEntity(
  id: 't1',
  name: 'T',
  type: MediaItemType.song,
  albumId: 'al1',
);

final _bars = find.descendant(
  of: find.byType(MusicVisualizer),
  matching: find.byType(CustomPaint),
);

/// The three bars in 16 by 14, at these shares of the height.
PaintPattern _at(List<double> shares) {
  var pattern = paints;
  for (final share in shares) {
    pattern = pattern
      ..something((method, args) {
        if (method != #drawRRect) return false;
        final height = (args.first as RRect).height;
        return (height - share * 14).abs() < 0.01
            ? true
            : throw 'a bar of $height, not ${share * 14}';
      });
  }
  return pattern;
}

void main() {
  late StreamController<Float32List> bands;

  setUp(() => bands = StreamController.broadcast());
  tearDown(() => bands.close());

  Future<void> pump(WidgetTester tester, Widget child, {bool still = false}) =>
      pumpLibrary(
        tester,
        MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: Center(child: SizedBox(width: 400, height: 520, child: child)),
        ),
        playing: _track,
        overrides: [spectrumBandsProvider.overrideWith((_) => bands.stream)],
      );

  for (final (name, child) in [
    ('cover', const CoverCard(entity: _album)),
    ('row', const EntityRow(entity: _album, place: RowPlace.only)),
  ]) {
    testWidgets('the bars on its $name follow the sound', (tester) async {
      await pump(tester, child);
      expect(_bars, _at([0.55, 1, 0.75]));
      bands.add(Float32List.fromList([0, 0.5, 1]));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_bars, _at([0.2, 0.6, 1]));
    });

    testWidgets('out of sight its $name listens to nothing', (tester) async {
      final seen = ValueNotifier(true);
      addTearDown(seen.dispose);
      await pump(
        tester,
        ValueListenableBuilder(
          valueListenable: seen,
          builder: (_, on, child) => TickerMode(enabled: on, child: child!),
          child: child,
        ),
      );
      expect(bands.hasListener, isTrue);
      seen.value = false;
      await settle(tester);
      expect(bands.hasListener, isFalse);
    });

    testWidgets('under reduce motion its $name stands still', (tester) async {
      await pump(tester, child, still: true);
      expect(bands.hasListener, isFalse);
      expect(_bars, _at([0.55, 1, 0.75]));
    });
  }

  testWidgets('another album has none', (tester) async {
    await pump(tester, const CoverCard(entity: _other));
    expect(_bars, findsNothing);
  });
}
