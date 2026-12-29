import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// An emoji typed in a name or a lyric keeps its colours: without the systems'
/// colour fonts asked first, Linux draws a red heart as a plain glyph.
void main() {
  test('every text asks the systems emoji in colour first', () {
    for (final size in [11.0, 14.0, 28.0, 45.0]) {
      for (final weight in [FontWeight.w400, FontWeight.w700]) {
        expect(
          FlumaelTokens.text(size, weight: weight).fontFamilyFallback,
          FlumaelTokens.emojiFonts,
        );
      }
    }
  });
}
