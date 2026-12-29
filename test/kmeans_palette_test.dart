import 'package:flumael/shared/utils/kmeans_palette.dart';
import 'package:flutter_test/flutter_test.dart';

/// [count] pixels of one colour, as RGBA bytes.
List<int> _px(int r, int g, int b, int count, {int a = 255}) => [
  for (var i = 0; i < count; i++) ...[r, g, b, a],
];

void main() {
  group('kMeansPalette', () {
    test('finds two flat colours and their shares', () {
      final rgba = [..._px(220, 40, 40, 300), ..._px(30, 60, 200, 100)];
      final c = kMeansPalette(rgba, k: 2);
      expect(c, hasLength(2));
      expect(c.first.share, closeTo(0.75, 1e-9));
      expect(c.last.share, closeTo(0.25, 1e-9));
      // The centres come back where they were (Lab round trip).
      expect((c.first.r - 220).abs(), lessThanOrEqualTo(1));
      expect((c.first.g - 40).abs(), lessThanOrEqualTo(1));
      expect((c.last.b - 200).abs(), lessThanOrEqualTo(1));
    });

    test('groups near shades together, apart from a far colour', () {
      final rgba = [
        ..._px(200, 30, 30, 100),
        ..._px(210, 40, 35, 100),
        ..._px(20, 180, 60, 100),
      ];
      final c = kMeansPalette(rgba, k: 2);
      expect(c, hasLength(2));
      expect(c.first.share, closeTo(2 / 3, 1e-9));
      expect(c.first.r, greaterThan(150));
      expect(c.last.g, greaterThan(150));
    });

    test('the same picture gives the same answer every time', () {
      final rgba = [
        for (var i = 0; i < 2304; i++) ...[
          (i * 37) % 256,
          (i * 91) % 256,
          (i * 13) % 256,
          255,
        ],
      ];
      final a = kMeansPalette(rgba);
      final b = kMeansPalette(rgba);
      expect(a.map((c) => (c.argb, c.share)), b.map((c) => (c.argb, c.share)));
      expect(a.fold(0.0, (s, c) => s + c.share), closeTo(1, 1e-9));
    });

    test('skips transparent pixels; one colour is one cluster', () {
      final rgba = [..._px(10, 200, 10, 50), ..._px(255, 0, 0, 500, a: 0)];
      final c = kMeansPalette(rgba);
      expect(c, hasLength(1));
      expect(c.single.share, 1);
      expect(c.single.g, greaterThan(190));
    });

    test('nothing visible, nothing found', () {
      expect(kMeansPalette(_px(0, 0, 0, 10, a: 0)), isEmpty);
      expect(kMeansPalette(const []), isEmpty);
    });
  });

  group('signatureColor', () {
    test('a small vivid part beats a large grey one', () {
      final rgba = [
        ..._px(245, 245, 245, 800), // a white cover
        ..._px(210, 30, 40, 200), // with a red stripe
      ];
      final c = signatureColor(kMeansPalette(rgba))!;
      expect(c.r, greaterThan(180));
      expect(c.g, lessThan(80));
    });

    test('a speck does not name the cover', () {
      final rgba = [
        ..._px(70, 80, 95, 960), // slate
        ..._px(255, 0, 0, 20), // a logo: 2 %
      ];
      final c = signatureColor(kMeansPalette(rgba, k: 2))!;
      expect(c.b, greaterThan(c.r));
    });

    test('a grey photograph is its grey, a one-colour cover its colour', () {
      final grey = signatureColor(kMeansPalette(_px(120, 120, 120, 400)))!;
      expect((grey.r - 120).abs(), lessThanOrEqualTo(1));
      final violet = signatureColor(kMeansPalette(_px(120, 60, 160, 400)))!;
      expect(violet.b, greaterThan(violet.g));
    });

    test('nothing to draw from', () {
      expect(signatureColor(const []), isNull);
    });
  });
}
