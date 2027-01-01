// The design's rules that a source scan can hold:
// - one shadow, `FlumaelTokens.floating`, on what floats; no Material
//   elevation;
// - one Material: `package:material_ui`, never the framework's, whose
//   `Theme.of` silently finds no theme here;
// - colours are the tokens', except the marks that are not the design's;
// - one overflow glyph, the horizontal ⋯;
// - no middle dots, bullets or «» in a text: commas, or lines of their own;
// - spacing on one scale, and one rule for a control on a line's edge.
import 'dart:convert';
import 'dart:io';

import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/on_edge.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/widgets.dart';

import 'package:flutter_test/flutter_test.dart';

/// `path:line: source` for every code line of lib/ matching [pattern].
List<String> _lines(Pattern pattern) => [
  for (final f in Directory('lib').listSync(recursive: true))
    if (f is File && f.path.endsWith('.dart'))
      for (final (i, line) in f.readAsLinesSync().indexed)
        if (!line.trimLeft().startsWith('//') && line.contains(pattern))
          '${f.path}:${i + 1}: ${line.trim()}',
];

void main() {
  test('only what floats has a shadow, and it is the one', () {
    const floats = {
      'lib/shared/widgets/app_menu/app_menu.dart',
      'lib/shared/widgets/flumael/button_groups.dart',
      // The phone's player and sections.
      'lib/navigation/widgets/player_frame.dart',
    };
    final found = _lines(
      RegExp(
        r'BoxShadow\(|boxShadow:\s*[^n\s]|shadows:\s*[^n\s]|'
        r'[eE]levation:\s*(?!0\b)[\d.]',
      ),
    ).where((l) => !l.startsWith('lib/theme/flumael_tokens.dart'));
    expect(
      found.where(
        (l) =>
            !floats.contains(l.split(':').first) ||
            !l.contains('FlumaelTokens.floating'),
      ),
      isEmpty,
    );
  });

  test('Material and Cupertino come from the unbundled libraries', () {
    expect(
      _lines(RegExp(r'package:flutter/(material|cupertino)\.dart')),
      isEmpty,
    );
  });

  test('literal colours live in the theme', () {
    const allowed = {
      // The app icon's own, written by tool/app_icon/make.py.
      'lib/shared/widgets/icons/flumael_logo_paths.dart',
    };
    final found = _lines(
      RegExp(r'Color\(0x'),
    ).where((l) => !l.startsWith('lib/theme/')).toList();
    bool isAllowed(String l) => allowed.contains(l.split(':').first);
    expect(found.where((l) => !isAllowed(l)), isEmpty);
    // An allowance nothing uses fails too.
    expect(found.map((l) => l.split(':').first).toSet(), containsAll(allowed));
  });

  test('one overflow glyph: no vertical ⋯', () {
    expect(_lines('more_vert'), isEmpty);
  });

  test('no middle dots, bullets or guillemets in a text', () {
    final marks = RegExp('[·•«»]');
    // Room codes are typed with whatever stands between their letters.
    const parser = 'lib/infrastructure/room/room_identity.dart';
    expect(_lines(marks).where((l) => !l.startsWith(parser)), isEmpty);
    for (final language in ['en', 'it']) {
      final arb =
          jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync())
              as Map<String, dynamic>;
      expect(
        [
          for (final MapEntry(:key, :value) in arb.entries)
            if (value is String && value.contains(marks)) '$key: $value',
        ],
        isEmpty,
        reason: language,
      );
    }
  });

  test('spacing is on one scale', () {
    // 1 is a hairline's; everything else the tokens' steps.
    const scale = {0, 1, 2, 4, 6, 8, 12, 16, 20, 24, 28, 32, 36, 40, 48};
    final gaps = RegExp(
      r'SizedBox\((?:width|height): ([\d.]+)\)|'
      r'EdgeInsets(?:Directional)?\.\w+\(([^()]*)\)|'
      r'(?:spacing|runSpacing): ([\d.]+)',
    );
    final number = RegExp(r'(?<![\w.])\d+(?:\.\d+)?(?![\w.])');
    final off = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          for (final m in gaps.allMatches(f.readAsStringSync()))
            // A share of the text's size is no step.
            if (!m[0]!.contains('fontSize'))
              for (final n in number.allMatches(m[0]!))
                if (!scale.contains(num.parse(n[0]!))) '${f.path}: ${m[0]}',
    ];
    expect(off, isEmpty);
  });

  test('only OnEdge hangs a control outside its line', () {
    const allowed = {
      'lib/shared/widgets/flumael/on_edge.dart',
      // The page that rises.
      'lib/navigation/transitions/flumael_page_route.dart',
      // The first run: the bar that scrolls away, and who comes from behind.
      'lib/views/welcome/welcome_head.dart',
      'lib/views/welcome/taste/artist_wall.dart',
      // The page beside its header, rising as it opens.
      'lib/shared/widgets/detail/beside_sheet.dart',
      // The covers of a shelf, making room or closing up.
      'lib/shared/widgets/collection/moving_rail.dart',
      // The wall's bricks, making room.
      'lib/views/my_music/music_wall.dart',
      'lib/views/my_music/wall_brick.dart',
      // The whole page, pulled down by a finger.
      'lib/shared/widgets/flumael/page_pull.dart',
      // A row under the finger.
      'lib/shared/widgets/library/row_swipe.dart',
      // The search's results, arriving.
      'lib/views/search/search_results_view.dart',
      // The playing cover, under a finger and to the next one.
      'lib/player/widgets/player/track_deck.dart',
      // Its names, which go with it.
      'lib/player/widgets/player/track_words.dart',
      'lib/player/widgets/player/track_fade.dart',
      // The sung line on the sheet's edge, rising.
      'lib/player/widgets/player/phone_player.dart',
    };
    expect(
      _lines(
        'Transform.translate',
      ).where((l) => !allowed.contains(l.split(':').first)),
      isEmpty,
    );
  });

  test("a control at a row's end stays inside the row's fill", () {
    const child = SizedBox();
    for (final style in FlumaelButtonStyle.values) {
      expect(
        OnEdge.button(style: style, child: child).hang,
        lessThan(FlumaelTokens.rowInset),
      );
    }
    for (final size in [
      FlumaelTokens.controlS,
      FlumaelTokens.controlM,
      FlumaelTokens.controlL,
    ]) {
      expect(
        OnEdge.glyph(size: size, child: child).hang,
        lessThan(FlumaelTokens.rowInset),
      );
    }
    // And that fill inside a phone's window.
    expect(FlumaelTokens.rowInset, lessThan(FlumaelTokens.gutterNarrow));
  });
}
