import 'dart:math' as math;
import 'dart:ui';

/// The colour rules of the player's field: which colour a cover gives it,
/// which ink stands on it, and how a cover's colour is written on the page.

/// WCAG contrast ratio of two opaque colours.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

const Color _white = Color(0xFFFFFFFF);

/// The player's colour with no cover to take one from: near black.
const Color neutralField = Color(0xFF1B1A1D);

/// The colour of the cover drawn in the settings' pictures of the app, while
/// no cover that plays has one to give.
const Color exampleCover = Color(0xFF7A5BB8);

/// A tone of [cover]: lighter by a positive [by], darker by a negative.
Color coverTone(Color cover, double by) => by < 0
    ? Color.lerp(cover, const Color(0xFF000000), -by)!
    : Color.lerp(cover, _white, by)!;

/// The least contrast between a field and its ink: enough that the ink still
/// reads on a row of the sheet that stands on it.
const double fieldContrast = 6.6;

/// The dark ink of a light field: near black, warmed or cooled by the
/// field's own hue.
Color _darkInkOf(Color field) {
  final hsl = _hslOf(field);
  return _fromHsl(hsl.$1, math.min(hsl.$2, 0.75), 0.07);
}

/// The ink of [field]: white, or its own near-black, whichever reads.
Color fieldInk(Color field) {
  final dark = _darkInkOf(field);
  return contrast(field, dark) >= contrast(field, _white) ? dark : _white;
}

/// The share of [ink] (the field's own) that keeps [atLeast]:1 on [field],
/// from [wanted] up; or on a [row] that stands on it, nearer to the ink.
double fieldInkAlpha(
  Color field,
  double atLeast,
  double wanted, {
  Color? ink,
  Color? row,
}) {
  ink ??= fieldInk(field);
  for (var a = wanted; a < 1; a += 0.03) {
    final mixed = Color.alphaBlend(ink.withValues(alpha: a), field);
    if (contrast(mixed, row ?? field) >= atLeast) return a;
  }
  return 1;
}

/// The field, in the light theme, of a cover whose colour is [cover]: that
/// colour, moved only as far as its ink needs to read ([fieldContrast]) and
/// as far from the white page as the field needs to stand apart from it.
Color fieldFor(Color cover) {
  var (h, s, l) = _hslOf(cover);
  // A white cover on the white page: still a surface of its own.
  l = math.min(l, 0.86);
  var color = _fromHsl(h, s, l);
  // Mid tones read badly in either ink: go the way the ink already leans.
  final up = fieldInk(color) != _white;
  while (contrast(color, fieldInk(color)) < fieldContrast &&
      l > 0.02 &&
      l < 0.98) {
    l += up ? 0.01 : -0.01;
    color = _fromHsl(h, s, l);
  }
  return color;
}

/// [color] as text on [ground]: darkened (or lightened) until it reads.
Color readableOn(Color ground, Color color, {double atLeast = 4.5}) {
  final darker = ground.computeLuminance() > 0.18;
  var (h, s, l) = _hslOf(color);
  var out = color;
  while (contrast(out, ground) < atLeast && (darker ? l > 0 : l < 1)) {
    l = (l + (darker ? -0.01 : 0.01)).clamp(0.0, 1.0);
    out = _fromHsl(h, s, l);
  }
  return out;
}

/// Whether [color] has a hue to build a scheme from. A grey has none, only
/// the noise of its rounding.
bool hasHue(Color color) {
  final hi = math.max(color.r, math.max(color.g, color.b));
  final lo = math.min(color.r, math.min(color.g, color.b));
  return hi - lo > 0.05;
}

(double, double, double) _hslOf(Color c) {
  final r = c.r, g = c.g, b = c.b;
  final hi = math.max(r, math.max(g, b));
  final lo = math.min(r, math.min(g, b));
  final d = hi - lo;
  final l = (hi + lo) / 2;
  if (d == 0) return (0, 0, l);
  final s = d / (1 - (2 * l - 1).abs());
  final h = hi == r
      ? ((g - b) / d) % 6
      : hi == g
      ? (b - r) / d + 2
      : (r - g) / d + 4;
  return (h * 60, s.clamp(0.0, 1.0), l);
}

Color _fromHsl(double h, double s, double l) {
  final c = (1 - (2 * l - 1).abs()) * s;
  final x = c * (1 - ((h / 60) % 2 - 1).abs());
  final m = l - c / 2;
  final (r, g, b) = switch (h ~/ 60) {
    0 => (c, x, 0.0),
    1 => (x, c, 0.0),
    2 => (0.0, c, x),
    3 => (0.0, x, c),
    4 => (x, 0.0, c),
    _ => (c, 0.0, x),
  };
  return Color.from(alpha: 1, red: r + m, green: g + m, blue: b + m);
}
