// The colour rules, as arithmetic: what reads on the page in both themes,
// and on the player's field whatever colour a cover gives it. No widget, so
// a failure names the pair outright.

import 'package:flumael/theme/field_color.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/for_you/stage_section.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

Color _over(Color fg, Color bg) => Color.alphaBlend(fg, bg);

String _hex(Color c) => '#${c.toARGB32().toRadixString(16).substring(2)}';

void _expectReads(Color fg, Color bg, double atLeast, String what) => expect(
  contrast(_over(fg, bg), bg),
  greaterThanOrEqualTo(atLeast),
  reason: '$what on ${_hex(bg)}',
);

/// What every set of tokens promises, on the page and on the field.
void _expectReadable(FlumaelTokens t, String on) {
  _expectReads(t.ink, t.ground, 4.5, '$on: ink');
  _expectReads(t.inkMuted, t.ground, 4.5, '$on: inkMuted');
  _expectReads(t.inkQuiet, t.ground, 3, '$on: inkQuiet');
  _expectReads(t.danger, t.ground, 4.5, '$on: danger');
  // What stands on an ink fill is the ground.
  _expectReads(t.ground, t.ink, 4.5, '$on: ground');
}

/// Covers of every kind: pale, dark, washed out and saturated, all round
/// the wheel, and the greys.
Iterable<Color> _covers() sync* {
  for (var hue = 0.0; hue < 360; hue += 15) {
    for (final s in [0.15, 0.5, 1.0]) {
      for (final l in [0.03, 0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 0.98]) {
        yield HSLColor.fromAHSL(1, hue, s, l).toColor();
      }
    }
  }
  yield* _greys();
}

Iterable<Color> _greys() sync* {
  for (var i = 0; i <= 10; i++) {
    yield HSLColor.fromAHSL(1, 0, 0, i / 10).toColor();
  }
}

void main() {
  for (final t in [FlumaelTokens.light, FlumaelTokens.dark]) {
    group(t.brightness.name, () {
      test('the inks read on the page', () => _expectReadable(t, 'page'));

      test('ink and inkMuted read on the soft fill and on a menu', () {
        for (final surface in [_over(t.soft, t.ground), t.raised]) {
          _expectReads(t.ink, surface, 7, 'ink');
          _expectReads(t.inkMuted, surface, 4.5, 'inkMuted');
        }
      });

      test('disabled ink is dimmer than any text', () {
        final disabled = contrast(_over(t.inkDisabled, t.ground), t.ground);
        expect(disabled, lessThan(contrast(t.inkQuiet, t.ground)));
      });
    });
  }

  group("a cover's own set", () {
    for (final b in Brightness.values) {
      final page = b == Brightness.light
          ? FlumaelTokens.light
          : FlumaelTokens.dark;

      test('reads in every cover colour, on the ${b.name} page', () {
        for (final cover in _covers()) {
          final set = FlumaelTokens.cover(cover, b);
          final name = 'cover ${_hex(cover)}';
          // The page stays the page: only the accents are the cover's.
          expect(set.ground, page.ground, reason: name);
          expect(set.ink, page.ink, reason: name);
          for (final (on, fill, what) in [
            (set.onPrimary, set.primary, 'primary'),
            (set.onPrimaryContainer, set.primaryContainer, 'primaryContainer'),
            (
              set.onSecondaryContainer,
              set.secondaryContainer,
              'secondaryContainer',
            ),
          ]) {
            _expectReads(on, fill, 4.5, '$name, $what');
          }
          final card = set.onContainer;
          _expectReads(card.ink, card.ground, 4.5, '$name, card ink');
          _expectReads(card.inkMuted, card.ground, 4.5, '$name, card muted');
          _expectReads(card.onPrimary, card.primary, 4.5, '$name, card play');
          final header = set.onHeader;
          _expectReads(header.ink, header.ground, 7, '$name, header ink');
          _expectReads(header.inkMuted, header.ground, 4.5, '$name, header');
          _expectReads(header.primary, header.ground, 3, '$name, header play');
          // Beside the player, and on the window: neither's colour.
          final field = FlumaelTokens.field(cover, b).ground;
          if (b == Brightness.dark) {
            expect(
              header.ground.computeLuminance(),
              lessThan(field.computeLuminance() * 0.6),
              reason: '$name, header beside the player',
            );
          }
        }
      });

      test('is no more vivid than the cover, on the ${b.name} page', () {
        double chroma(Color c) => Hct.fromInt(c.toARGB32()).chroma;
        // A pale sky, a beige wall, a slate, an ivory page.
        for (final cover in const [
          Color(0xFFC0D7DA),
          Color(0xFFEAD0C2),
          Color(0xFF414E58),
          Color(0xFFF0E8D5),
        ]) {
          final set = FlumaelTokens.cover(cover, b);
          final most = chroma(cover) * 1.15 + 2;
          for (final c in [set.primary, set.primaryContainer]) {
            expect(chroma(c), lessThan(most), reason: _hex(cover));
          }
        }
        // One that is vivid keeps the scheme's own.
        final red = FlumaelTokens.cover(const Color(0xFFD21F26), b);
        expect(chroma(red.primary), greaterThan(28));
      });

      test('is worked out once for a colour, on the ${b.name} page', () {
        const navy = Color(0xFF1D3557);
        expect(
          FlumaelTokens.cover(navy, b),
          same(FlumaelTokens.cover(const Color(0xFF1D3557), b)),
        );
        expect(FlumaelTokens.cover(null, b), same(page));
      });
    }

    test('the way from one set to another ends on it', () {
      final a = FlumaelTokens.light;
      final z = FlumaelTokens.cover(const Color(0xFFE63946), Brightness.light);
      expect(FlumaelTokens.lerp(a, z, 0).primary, a.primary);
      expect(FlumaelTokens.lerp(a, z, 1).primary, z.primary);
    });
  });

  group('the page roles', () {
    for (final t in [FlumaelTokens.light, FlumaelTokens.dark]) {
      test('${t.brightness.name}: every fill has an ink that reads', () {
        for (final (on, fill, what) in [
          (t.onPrimary, t.primary, 'primary'),
          (t.onSecondaryContainer, t.secondaryContainer, 'secondaryContainer'),
          (t.onErrorContainer, t.errorContainer, 'errorContainer'),
          (t.onSurface, t.surfaceContainerHighest, 'highest'),
          (t.onSurfaceVariant, t.surfaceContainerHighest, 'highest, variant'),
          (t.onInverseSurface, t.inverseSurface, 'inverse'),
        ]) {
          _expectReads(on, fill, 4.5, what);
        }
        // An edge that says where a control is.
        _expectReads(t.outline, t.surface, 3, 'outline');
      });
    }
  });

  group("the app in an album's colour", () {
    for (final b in Brightness.values) {
      final grey = b == Brightness.light
          ? FlumaelTokens.light
          : FlumaelTokens.dark;

      test('reads whatever the cover, in the ${b.name} theme', () {
        for (final cover in _covers()) {
          final name = 'cover ${_hex(cover)}';
          final (page, frame) = AlbumTones.of(cover, b);
          for (final t in [page, page.onPhone, frame]) {
            _expectReadable(t, name);
            for (final surface in [
              t.surfaceContainerLow,
              t.surfaceContainer,
              t.surfaceContainerHigh,
              t.surfaceContainerHighest,
            ]) {
              _expectReads(t.ink, surface, 7, '$name, ink');
              _expectReads(t.inkMuted, surface, 4.5, '$name, muted');
            }
            _expectReads(t.danger, t.surfaceContainerHigh, 4.5, '$name, red');
            _expectReads(t.onPrimary, t.primary, 7, '$name, primary');
            _expectReads(
              t.onSecondaryContainer,
              t.secondaryContainer,
              7,
              '$name, chosen',
            );
          }
        }
      });

      test('a grey cover invents no colour, in the ${b.name} theme', () {
        for (final cover in _greys()) {
          expect(AlbumTones.of(cover, b).$1, same(grey));
        }
        expect(AlbumTones.of(null, b), (grey, grey));
      });

      test('the window is more coloured than the page, in the ${b.name} '
          'theme', () {
        const teal = Color(0xFF39B8B0);
        final (page, frame) = AlbumTones.of(teal, b);
        double colour(Color c) => HSVColor.fromColor(c).saturation;
        expect(
          colour(frame.surfaceContainer),
          greaterThan(colour(page.surfaceContainer)),
        );
        // Another album's page keeps this ground, with its own accents.
        const red = Color(0xFFE63946);
        final other = page.accentedBy(red);
        expect(other.ground, page.ground);
        expect(other.primary, FlumaelTokens.cover(red, b).primary);
      });
    }
  });

  group('the player field', () {
    for (final b in Brightness.values) {
      test('reads in every cover colour, on the ${b.name} page', () {
        for (final cover in _covers()) {
          final field = FlumaelTokens.field(cover, b);
          for (final (t, on) in [(field, 'field'), (field.onSheet, 'sheet')]) {
            final name = 'cover ${_hex(cover)}, $on';
            _expectReadable(t, name);
            // The queue's rows, the info's, a room's people.
            _expectReads(t.ink, t.surfaceContainer, 4.5, '$name, row');
            _expectReads(t.inkMuted, t.surfaceContainer, 4.5, '$name, muted');
          }
        }
      });

      // A colour stands apart by its hue; a white cover on the white page,
      // or a black one on the dark page, has only its tone.
      test('a grey cover is a surface of its own on the ${b.name} page', () {
        final page = b == Brightness.light
            ? FlumaelTokens.light.ground
            : FlumaelTokens.dark.ground;
        for (final cover in _greys()) {
          final field = FlumaelTokens.field(cover, b).ground;
          expect(
            contrast(field, page),
            greaterThan(1.3),
            reason: 'cover ${_hex(cover)}: field ${_hex(field)}',
          );
        }
      });
    }

    test('a colour that already reads is kept as it is', () {
      const navy = Color(0xFF1D3557);
      final field = fieldFor(navy);
      expect(_hex(field), _hex(navy));
    });
  });

  // The playing track's title in a list.
  test('the field colour written on the page reads', () {
    for (final t in [FlumaelTokens.light, FlumaelTokens.dark]) {
      for (final cover in _covers()) {
        final field = FlumaelTokens.field(cover, t.brightness).ground;
        _expectReads(readableOn(t.ground, field), t.ground, 4.5, _hex(field));
      }
    }
  });

  test('the words of the stage read where they end, on the thinnest of the '
      'veil and whatever the cover has there', () {
    for (final b in Brightness.values) {
      for (final cover in _covers()) {
        final t = FlumaelTokens.cover(cover, b).onContainer;
        final veil = t.ground.withValues(alpha: StageMetrics.veilAtWords);
        for (final under in [Colors.black, Colors.white, cover]) {
          final ground = _over(veil, under);
          final name = '${b.name}, ${_hex(cover)} over ${_hex(under)}';
          _expectReads(t.ink, ground, 4.5, '$name: ink');
        }
      }
    }
  });
}
