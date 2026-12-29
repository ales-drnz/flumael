import 'dart:math' as math;

/// One colour group found by [kMeansPalette]: its centre in sRGB (0–255)
/// and the share of the picture's pixels that fell in it (0–1).
class ColorCluster {
  final int r;
  final int g;
  final int b;
  final double share;

  /// Where the centre stands from grey in CIELAB, where distances are
  /// perceptual.
  final double a;
  final double bb;

  const ColorCluster({
    required this.r,
    required this.g,
    required this.b,
    required this.share,
    required this.a,
    required this.bb,
  });

  /// Colourfulness: the distance from the grey axis in Lab.
  double get chroma => math.sqrt(a * a + bb * bb);

  int get argb => 0xFF000000 | (r << 16) | (g << 8) | b;

  @override
  String toString() =>
      'ColorCluster(#${argb.toRadixString(16).substring(2)}, '
      '${(share * 100).toStringAsFixed(1)} %)';
}

/// K-means clustering of a picture's pixels in CIELAB.
///
/// [rgba] is raw RGBA bytes (a decoded, already downscaled cover — 48 × 48
/// is plenty: the result does not change with more pixels, only the time).
/// Pixels mostly transparent are skipped. The centres start from
/// k-means++ with a fixed seed, so the same cover always gives the same
/// answer (no flicker between rebuilds); iterations stop when no centre
/// moves by more than [tolerance] Lab units, or after [maxIterations].
///
/// Returns the non-empty clusters, the most populous first. Pure Dart:
/// ~2,300 pixels × 5 centres × ≤ 20 rounds is well under a millisecond.
List<ColorCluster> kMeansPalette(
  List<int> rgba, {
  int k = 5,
  int maxIterations = 20,
  double tolerance = 0.5,
  int seed = 7,
}) {
  assert(rgba.length % 4 == 0);
  final points = <List<double>>[];
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue;
    points.add(_rgbToLab(rgba[i], rgba[i + 1], rgba[i + 2]));
  }
  if (points.isEmpty) return const [];
  final n = points.length;
  final kk = math.min(k, n);

  // k-means++: each next centre drawn with probability proportional to its
  // squared distance from the nearest centre already chosen.
  final rnd = math.Random(seed);
  final centres = <List<double>>[List.of(points[rnd.nextInt(n)])];
  final nearest = List<double>.filled(n, double.infinity);
  while (centres.length < kk) {
    final last = centres.last;
    var total = 0.0;
    for (var i = 0; i < n; i++) {
      final d = _dist2(points[i], last);
      if (d < nearest[i]) nearest[i] = d;
      total += nearest[i];
    }
    if (total == 0) break; // fewer distinct colours than k
    var pick = rnd.nextDouble() * total;
    var chosen = n - 1;
    for (var i = 0; i < n; i++) {
      pick -= nearest[i];
      if (pick <= 0) {
        chosen = i;
        break;
      }
    }
    centres.add(List.of(points[chosen]));
  }

  final assign = List<int>.filled(n, 0);
  for (var round = 0; round < maxIterations; round++) {
    // Assign every pixel to its nearest centre...
    for (var i = 0; i < n; i++) {
      var best = 0;
      var bestD = double.infinity;
      for (var c = 0; c < centres.length; c++) {
        final d = _dist2(points[i], centres[c]);
        if (d < bestD) {
          bestD = d;
          best = c;
        }
      }
      assign[i] = best;
    }
    // ...and move each centre to the mean of its pixels.
    final sums = List.generate(centres.length, (_) => [0.0, 0.0, 0.0]);
    final counts = List<int>.filled(centres.length, 0);
    for (var i = 0; i < n; i++) {
      final s = sums[assign[i]];
      final p = points[i];
      s[0] += p[0];
      s[1] += p[1];
      s[2] += p[2];
      counts[assign[i]]++;
    }
    var moved = 0.0;
    for (var c = 0; c < centres.length; c++) {
      if (counts[c] == 0) continue; // an empty cluster keeps its centre
      final next = [
        sums[c][0] / counts[c],
        sums[c][1] / counts[c],
        sums[c][2] / counts[c],
      ];
      moved = math.max(moved, math.sqrt(_dist2(next, centres[c])));
      centres[c] = next;
    }
    if (moved <= tolerance) break;
  }

  final counts = List<int>.filled(centres.length, 0);
  for (final c in assign) {
    counts[c]++;
  }
  final out = <ColorCluster>[];
  for (var c = 0; c < centres.length; c++) {
    if (counts[c] == 0) continue;
    final lab = centres[c];
    final (r, g, b) = _labToRgb(lab[0], lab[1], lab[2]);
    out.add(
      ColorCluster(
        r: r,
        g: g,
        b: b,
        share: counts[c] / n,
        a: lab[1],
        bb: lab[2],
      ),
    );
  }
  out.sort((x, y) => y.share.compareTo(x.share));
  return out;
}

/// The colour a cover is remembered by: the group with the best mix of
/// colourfulness and share. A white cover with a red sleeve stripe is red; a
/// grey photograph is its grey. Groups under 5 % of the picture (a logo, a
/// line of text) only count when nothing else is there.
ColorCluster? signatureColor(List<ColorCluster> clusters) {
  ColorCluster? best;
  var bestScore = -1.0;
  for (final c in clusters) {
    if (c.share < 0.05 && best != null) continue;
    final score = math.sqrt(c.share) * (0.3 + c.chroma / 45);
    if (score > bestScore) {
      bestScore = score;
      best = c;
    }
  }
  return best;
}

double _dist2(List<double> p, List<double> q) {
  final d0 = p[0] - q[0], d1 = p[1] - q[1], d2 = p[2] - q[2];
  return d0 * d0 + d1 * d1 + d2 * d2;
}

// sRGB (D65) ↔ CIELAB.

double _lin(int c) {
  final v = c / 255;
  return v <= 0.04045
      ? v / 12.92
      : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
}

int _gamma(double v) {
  final c = v <= 0.0031308
      ? v * 12.92
      : 1.055 * math.pow(v, 1 / 2.4).toDouble() - 0.055;
  return (c * 255).round().clamp(0, 255);
}

const _xn = 0.95047, _yn = 1.0, _zn = 1.08883;

double _f(double t) =>
    t > 0.008856 ? math.pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116;

double _fInv(double t) {
  final t3 = t * t * t;
  return t3 > 0.008856 ? t3 : (t - 16 / 116) / 7.787;
}

List<double> _rgbToLab(int r8, int g8, int b8) {
  final r = _lin(r8), g = _lin(g8), b = _lin(b8);
  final x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / _xn;
  final y = (0.2126 * r + 0.7152 * g + 0.0722 * b) / _yn;
  final z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / _zn;
  final fx = _f(x), fy = _f(y), fz = _f(z);
  return [116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)];
}

(int, int, int) _labToRgb(double l, double a, double b) {
  final fy = (l + 16) / 116;
  final fx = fy + a / 500;
  final fz = fy - b / 200;
  final x = _fInv(fx) * _xn, y = _fInv(fy) * _yn, z = _fInv(fz) * _zn;
  final r = 3.2406 * x - 1.5372 * y - 0.4986 * z;
  final g = -0.9689 * x + 1.8758 * y + 0.0415 * z;
  final bl = 0.0557 * x - 0.2040 * y + 1.0570 * z;
  return (_gamma(r.clamp(0, 1)), _gamma(g.clamp(0, 1)), _gamma(bl.clamp(0, 1)));
}
