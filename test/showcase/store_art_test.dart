@Tags(['showcase'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../tool/showcase/showcase.dart';
import 'showcase_covers.dart';

/// The stores' wide art: a wall of the showcase's covers, with no word and
/// nothing of the app's interface, as the Microsoft Store wants its own.
void main() {
  for (final (name, size, side) in [
    ('microsoft-store_hero', const Size(1920, 1080), 400.0),
    ('linux_banner', const Size(1920, 640), 300.0),
  ]) {
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const gap = 24.0;
      final step = side + gap;
      final columns = (size.width / step).ceil() + 1;
      final rows = (size.height / step).ceil() + 2;
      final covers = <ui.Image>[];
      await tester.runAsync(() async {
        for (var i = 0; i < 20; i++) {
          final bytes = await coverOf(i);
          final codec = await ui.instantiateImageCodec(bytes);
          covers.add((await codec.getNextFrame()).image);
        }
      });
      // The middle column stands in the middle, its neighbours half a cover
      // lower.
      final left = (size.width - columns * step + gap) / 2;
      final top = (size.height - side) / 2 - step * (rows ~/ 2);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: ColoredBox(
            color: const Color(0xFFE9E9EB),
            child: Stack(
              textDirection: TextDirection.ltr,
              children: [
                for (var x = 0; x < columns; x++)
                  for (var y = 0; y < rows; y++)
                    Positioned(
                      left: left + x * step,
                      top: top + y * step - (x.isOdd ? step / 2 : 0),
                      width: side,
                      height: side,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(side * .12),
                        child: RawImage(
                          image: covers[(x * 3 + y * 7) % covers.length],
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      );
      if (showcaseOut case final out?) {
        final wall =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await wall.toImage();
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('$out/$name.png').writeAsBytes(png!.buffer.asUint8List());
        });
      }
    });
  }
}
