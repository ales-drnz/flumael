// A composite's quadrant sources are decoded with their aspect ratio kept
// (shortest side at half the cache size), so the cover crop sees the real
// picture. Pinning both sides to 256 would squash every cover that is not
// square.

import 'package:flumael/infrastructure/servers/shared/artwork/composite_artwork_blender.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a wide cover keeps its shape, shortest side 256', () {
    final s = quadrantDecodeSize(1600, 1000);
    expect(s.height, 256);
    expect(s.width, 410);
  });

  test('a tall cover keeps its shape too', () {
    final s = quadrantDecodeSize(500, 1000);
    expect((s.width, s.height), (256, 512));
  });

  test('a small cover is never upscaled', () {
    final s = quadrantDecodeSize(200, 120);
    expect((s.width, s.height), (200, 120));
  });
}
