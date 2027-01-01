import 'dart:io';

import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Material paints a switch's icon by itself, with the font's own line: a
/// line taller than the glyph's square would set the tick too low.
void main() {
  setUpAll(() async {
    final bytes = File('assets/icons/AppIcons.ttf').readAsBytesSync();
    await (FontLoader(
      AppIcons.family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });

  test('a line of the icon font is as tall as its glyphs', () {
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(AppIcons.check.codePoint),
        style: const TextStyle(fontFamily: AppIcons.family, fontSize: 100),
      ),
    )..layout();
    addTearDown(painter.dispose);
    expect(painter.size, const Size(100, 100));
  });

  testWidgets('the tick is in the middle of the handle', (tester) async {
    const key = Key('switch');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Material(
          child: Center(
            child: RepaintBoundary(
              key: key,
              child: FlumaelSwitch(value: true, onChanged: (_) {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    const scale = 8.0;
    final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
    final (width, height, pixels) = (await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: scale);
      final data = await image.toByteData();
      return (image.width, image.height, data!);
    }))!;

    // The handle stands 16 from the track's end, in the middle of its height.
    int at(int x, int y) => pixels.getUint8((y * width + x) * 4);
    final cy = height ~/ 2;
    final track = [
      for (var x = 0; x < width; x++)
        if (pixels.getUint8((cy * width + x) * 4 + 3) > 250) x,
    ];
    final cx = track.last + 1 - (16 * scale).round();
    // A square that stays in the handle, 24 across.
    final reach = (8 * scale).round();
    final handle = at(cx - reach, cy);
    var (left, right, top, bottom) = (width, 0, height, 0);
    for (var y = cy - reach; y < cy + reach; y++) {
      for (var x = cx - reach; x < cx + reach; x++) {
        if ((at(x, y) - handle).abs() < 100) continue;
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
    }
    expect(bottom, greaterThan(top), reason: 'a tick is drawn');
    expect((left + right + 1) / 2 / scale, closeTo(cx / scale, 0.6));
    expect((top + bottom + 1) / 2 / scale, closeTo(cy / scale, 0.6));
  });
}
