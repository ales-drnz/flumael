import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_path_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/shared/widgets/image/artwork_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Scrolling back over covers already seen must not decode them again.
///
/// Two things make a second pass over a grid free:
///
/// - a cover decodes at the size it is drawn. At its stored 512 px it takes ~1
///   MiB, and the 100 MiB image cache would hold about a hundred;
/// - the bytes provider keeps a cover for a while after its row left the
///   screen. A fresh buffer is a new `MemoryImage` key: a guaranteed miss.
void main() {
  group('decode width', () {
    test('matches the drawn size, in 64 px steps', () {
      expect(ArtworkImage.decodeWidthFor(56, 2), 128); // list tile
      expect(ArtworkImage.decodeWidthFor(48, 3), 192);
      expect(ArtworkImage.decodeWidthFor(170, 2), 384); // grid card
      expect(ArtworkImage.decodeWidthFor(33, 1), 64);
    });

    test('never at or above the stored 512 px', () {
      expect(ArtworkImage.decodeWidthFor(256, 2), isNull);
      expect(ArtworkImage.decodeWidthFor(300, 2), isNull);
    });

    test('unknown sizes decode as stored', () {
      expect(ArtworkImage.decodeWidthFor(double.infinity, 2), isNull);
      expect(ArtworkImage.decodeWidthFor(0, 2), isNull);
    });

    testWidgets('a list-tile cover is decoded at tile size', (tester) async {
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final bytes = Uint8List.fromList(_png1x1);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            artworkBytesProvider.overrideWith((ref, arg) async => bytes),
          ],
          child: const MaterialApp(
            home: Center(
              child: ArtworkImage(
                artwork: ArtworkRef(serverId: 's', itemId: 'a'),
                width: 56,
                height: 56,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final image = tester.widget<Image>(find.byType(Image)).image;
      expect(image, isA<ResizeImage>());
      expect((image as ResizeImage).width, 128);
    });
  });

  group('the large copy', () {
    const art = ArtworkRef(serverId: 's', itemId: 'a');
    final kept = Uint8List.fromList(_png1x1);
    final large = Uint8List.fromList(_png1x1);

    Future<int> pump(WidgetTester tester, Widget image) async {
      var asked = 0;
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            artworkBytesProvider.overrideWith((ref, arg) async => kept),
            largeArtworkBytesProvider.overrideWith((ref, arg) async {
              asked++;
              return large;
            }),
          ],
          child: MaterialApp(home: Center(child: image)),
        ),
      );
      await tester.pumpAndSettle();
      return asked;
    }

    MemoryImage drawn(WidgetTester tester) {
      final image = tester.widgetList<Image>(find.byType(Image)).last.image;
      return (image is ResizeImage ? image.imageProvider : image)
          as MemoryImage;
    }

    testWidgets('takes the place of a cover drawn large, whole', (
      tester,
    ) async {
      final asked = await pump(
        tester,
        const ArtworkImage(artwork: art, width: 400, height: 400),
      );
      expect(asked, 1); // 1200 px, at the test's three to one
      expect(drawn(tester).bytes, same(large));
      expect(tester.takeException(), isNull);
    });

    testWidgets('comes over a cover already in memory with no fade', (
      tester,
    ) async {
      final lands = Completer<Uint8List?>();
      final container = ProviderContainer(
        overrides: [
          artworkBytesProvider.overrideWith((ref, arg) async => kept),
          largeArtworkBytesProvider.overrideWith((ref, arg) => lands.future),
        ],
      );
      addTearDown(container.dispose);
      Widget app(Widget? image) => UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: Center(child: image)),
      );
      await tester.pumpWidget(app(null));
      await tester.runAsync(
        () => precacheImage(
          MemoryImage(kept),
          tester.element(find.byType(Center).first),
        ),
      );
      await tester.pumpWidget(
        app(const ArtworkImage(artwork: art, width: 400, height: 400)),
      );
      await tester.pumpAndSettle();
      expect(drawn(tester).bytes, same(kept));

      lands.complete(large);
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        for (final o in tester.widgetList<AnimatedOpacity>(
          find.descendant(
            of: find.byType(ArtworkImage),
            matching: find.byType(AnimatedOpacity),
          ),
        )) {
          expect(o.opacity, 1);
        }
      }
      expect(drawn(tester).bytes, same(large));
    });

    testWidgets('is not asked for by a small one, a hidden one or a blend', (
      tester,
    ) async {
      for (final image in const [
        ArtworkImage(artwork: art, width: 200, height: 200),
        ArtworkImage(artwork: art, width: 400, height: 400, sharp: false),
        ArtworkImage(
          artwork: ArtworkRef.composite(
            serverId: 's',
            compositeId: 'c',
            sourceItemIds: ['a', 'b'],
          ),
          width: 400,
          height: 400,
        ),
      ]) {
        expect(await pump(tester, image), 0);
        expect(drawn(tester).bytes, same(kept));
      }
    });
  });

  group('the fade', () {
    /// The opacity right after the cover came, [wait] after its first frame.
    Future<double> opacityAfter(WidgetTester tester, Duration wait) async {
      final bytes = Completer<Uint8List?>();
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            artworkBytesProvider.overrideWith((ref, arg) => bytes.future),
          ],
          child: const MaterialApp(
            home: Center(
              child: ArtworkImage(
                artwork: ArtworkRef(serverId: 's', itemId: 'a'),
                width: 56,
                height: 56,
              ),
            ),
          ),
        ),
      );
      await tester.pump(wait);
      bytes.complete(Uint8List.fromList(_png1x1));
      await tester.pump();
      // The decode is the engine's: real time, none of the test's.
      bool drawn() => tester
          .widgetList<RawImage>(find.byType(RawImage))
          .any((raw) => raw.image != null);
      for (var i = 0; i < 50 && !drawn(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(drawn(), isTrue);
      await tester.pump(const Duration(milliseconds: 1));
      final fade = find.descendant(
        of: find.byType(ArtworkImage),
        matching: find.byType(FadeTransition),
      );
      final opacity = fade.evaluate().isEmpty
          ? 1.0
          : tester.widget<FadeTransition>(fade).opacity.value;
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(fade, findsNothing);
      return opacity;
    }

    testWidgets('is not for a cover that was here, only for one that comes', (
      tester,
    ) async {
      expect(await opacityAfter(tester, const Duration(milliseconds: 40)), 1);
      expect(
        await opacityAfter(tester, const Duration(milliseconds: 400)),
        lessThan(0.1),
      );
    });
  });

  group('bytes grace period', () {
    late Directory dir;
    late File file;
    const ref = ArtworkRef(serverId: 's', itemId: 'cover');

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('artwork_grace');
      file = File('${dir.path}/cover.jpg')..writeAsBytesSync([1, 2, 3, 4]);
    });
    tearDown(() => dir.delete(recursive: true));

    ProviderContainer container() {
      final c = ProviderContainer(
        overrides: [
          artworkPathProvider.overrideWith((ref, arg) async => file.path),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    Future<Uint8List?> readOnce(ProviderContainer c) async {
      final sub = c.listen(artworkBytesProvider(ref), (_, _) {});
      final bytes = await c.read(artworkBytesProvider(ref).future);
      sub.close();
      return bytes;
    }

    test('a cover scrolled away and back is the same buffer', () async {
      final c = container();
      final first = await readOnce(c);
      // Long enough for an auto-dispose to have happened.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final again = await readOnce(c);

      expect(first, isNotNull);
      // Identity, not equality: the buffer IS the image-cache key.
      expect(identical(first, again), isTrue);
    });

    test(
      'the grace restarts on every scroll-away, not just the first',
      () async {
        artworkBytesGrace = const Duration(milliseconds: 200);
        addTearDown(() => artworkBytesGrace = const Duration(seconds: 60));
        final c = container();
        final first = await readOnce(c);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        // Back on screen for longer than the grace…
        final sub = c.listen(artworkBytesProvider(ref), (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 300));
        sub.close();
        // …then away again, briefly: still within this second grace.
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final again = await readOnce(c);

        expect(identical(first, again), isTrue);
      },
    );

    test('released once the grace runs out', () async {
      artworkBytesGrace = const Duration(milliseconds: 100);
      addTearDown(() => artworkBytesGrace = const Duration(seconds: 60));
      final c = container();
      final first = await readOnce(c);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      final again = await readOnce(c);

      expect(identical(first, again), isFalse);
    });

    test('invalidation still yields fresh bytes', () async {
      final c = container();
      final first = await readOnce(c);
      c.invalidate(artworkBytesProvider);
      final again = await readOnce(c);

      // The "clear cache" invariant: a re-fetched file must never be
      // served from the old buffer.
      expect(identical(first, again), isFalse);
    });
  });
}

/// A 1×1 transparent PNG.
const _png1x1 = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];
