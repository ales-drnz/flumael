import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_transcoder.dart';
import 'package:flumael/shared/utils/cover_color.dart';
import 'package:flumael/shared/utils/engine_pictures.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// `transcodeArtwork` is what every SMB / Local cover goes through before it
/// reaches the cache. The engine codecs it uses only run for real inside
/// `runAsync`, so every case does.
void main() {
  Uint8List jpeg(int w, int h) => img.encodeJpg(
    img.Image(width: w, height: h)..clear(img.ColorRgb8(200, 40, 90)),
  );
  Uint8List png(int w, int h) => img.encodePng(
    img.Image(width: w, height: h)..clear(img.ColorRgb8(10, 120, 200)),
  );

  Future<img.Image> transcode(WidgetTester tester, Uint8List input) async {
    final out = await tester.runAsync(() => transcodeArtwork(input));
    expect(out, isNotNull);
    // Always a JPEG, whatever went in — the cache files are `.jpg`.
    expect(out!.sublist(0, 2), [0xFF, 0xD8]);
    return img.decodeJpg(out)!;
  }

  testWidgets('a large cover comes out with its shortest side at 512', (
    tester,
  ) async {
    final out = await transcode(tester, jpeg(3000, 2000));
    expect(out.height, artworkCacheSize);
    expect(out.width, 768); // aspect ratio kept, nothing cropped or padded
  });

  testWidgets('a PNG is re-encoded as JPEG', (tester) async {
    final out = await transcode(tester, png(1500, 1500));
    expect(out.width, artworkCacheSize);
    expect(out.height, artworkCacheSize);
  });

  testWidgets('a small cover is not upscaled', (tester) async {
    final out = await transcode(tester, jpeg(300, 300));
    expect(out.width, 300);
    expect(out.height, 300);
  });

  testWidgets('colour survives the round trip', (tester) async {
    final out = await transcode(tester, jpeg(1200, 1200));
    final p = out.getPixel(256, 256);
    expect(p.r, closeTo(200, 6));
    expect(p.g, closeTo(40, 6));
    expect(p.b, closeTo(90, 6));
  });

  testWidgets('bytes that are not an image give null, not a throw', (
    tester,
  ) async {
    final out = await tester.runAsync(
      () => transcodeArtwork(Uint8List.fromList(List.filled(64, 7))),
    );
    expect(out, isNull);
  });

  test('an app started by the widget is out of sight', () {
    for (final ios in [true, false]) {
      expect(phoneDecodesIn(null, ios: ios), isFalse);
      expect(phoneDecodesIn(AppLifecycleState.paused, ios: ios), isFalse);
      expect(phoneDecodesIn(AppLifecycleState.resumed, ios: ios), isTrue);
    }
    // What iOS says to a window that it made and nobody sees.
    expect(phoneDecodesIn(AppLifecycleState.inactive, ios: true), isFalse);
    // Beside another app, on Android.
    expect(phoneDecodesIn(AppLifecycleState.inactive, ios: false), isTrue);
  });

  group('with the app out of sight, without the engine', () {
    setUp(() => debugEngineDecodes = false);
    tearDown(() => debugEngineDecodes = null);

    testWidgets('a cover is as large, and a JPEG', (tester) async {
      final out = await transcode(tester, png(1500, 1000));
      expect(out.height, artworkCacheSize);
      expect(out.width, 768);
    });

    testWidgets('a picture for a friend is a square', (tester) async {
      final out = await tester.runAsync(
        () => transcodeSquareThumbnail(jpeg(600, 400)),
      );
      final square = img.decodeJpg(out!)!;
      expect((square.width, square.height), (256, 256));
    });

    testWidgets('most covers have the colour that the engine finds', (
      tester,
    ) async {
      final covers = Directory('test/showcase/covers')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.webp'))
          .toList();
      expect(covers, isNotEmpty);
      // Where two colours weigh the same, a pixel decides between them.
      var same = 0;
      for (final file in covers) {
        // As the cache keeps them.
        debugEngineDecodes = true;
        final kept = (await tester.runAsync(
          () => transcodeArtwork(file.readAsBytesSync()),
        ))!;
        final engine = await tester.runAsync(() => coverColorOf(kept));
        debugEngineDecodes = false;
        final dart = await tester.runAsync(() => coverColorOf(kept));
        final far = [
          (engine!.r - dart!.r).abs(),
          (engine.g - dart.g).abs(),
          (engine.b - dart.b).abs(),
        ].reduce(math.max);
        if (far < 0.05) same++;
      }
      expect(same / covers.length, greaterThan(0.9));
    });
  });
}
