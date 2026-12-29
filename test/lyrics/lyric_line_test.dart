// The lyric line renders on its own: colour, active state and the translation
// mode all arrive as parameters, so these are plain widget tests with no
// player, palette or preferences behind them.
import 'package:flumael/infrastructure/domain/lyrics.dart';
import 'package:flumael/player/providers/lyrics_settings_provider.dart';
import 'package:flumael/player/widgets/lyrics/lyric_line.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

LyricsLine _plain({String? translation}) => LyricsLine(
  startTime: const Duration(seconds: 1),
  text: 'original line',
  translation: translation,
);

LyricsLine _wordSynced({String? translation}) => LyricsLine(
  startTime: const Duration(seconds: 1),
  endTime: const Duration(seconds: 4),
  text: 'alpha beta gamma',
  translation: translation,
  syllables: const [
    LyricsSyllable(
      startTime: Duration(seconds: 1),
      endTime: Duration(seconds: 2),
      text: 'alpha ',
    ),
    LyricsSyllable(
      startTime: Duration(seconds: 2),
      endTime: Duration(seconds: 3),
      text: 'beta ',
    ),
    LyricsSyllable(
      startTime: Duration(seconds: 3),
      endTime: Duration(seconds: 4),
      text: 'gamma',
    ),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  LyricsLine line, {
  required LyricsTranslationMode mode,
  bool isActive = true,
  Duration position = const Duration(seconds: 1),
  double width = 800,
  ThemeData? theme,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(
        body: SizedBox(
          width: width,
          child: LyricLine(
            line: line,
            isActive: isActive,
            fontSize: 32,
            translationMode: mode,
            positionNotifier: ValueNotifier(position),
          ),
        ),
      ),
    ),
  );
}

double _fontSizeOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.fontSize ??
    DefaultTextStyle.of(tester.element(find.text(text))).style.fontSize!;

void main() {
  group('translation modes', () {
    testWidgets('below shows both, with the gloss well under the original', (
      tester,
    ) async {
      await _pump(
        tester,
        _plain(translation: 'la traduzione'),
        mode: LyricsTranslationMode.below,
      );

      expect(find.text('original line'), findsOneWidget);
      expect(find.text('la traduzione'), findsOneWidget);

      // Under, not beside.
      final original = tester.getTopLeft(find.text('original line'));
      final translation = tester.getTopLeft(find.text('la traduzione'));
      expect(translation.dy, greaterThan(original.dy));
      expect(translation.dx, original.dx);

      // A translation near the original's size is the failure mode: the
      // eye stops being able to tell which line it is following.
      expect(
        _fontSizeOf(tester, 'la traduzione'),
        lessThan(_fontSizeOf(tester, 'original line') * 0.7),
      );
    });

    testWidgets('hidden shows the original alone', (tester) async {
      await _pump(
        tester,
        _plain(translation: 'la traduzione'),
        mode: LyricsTranslationMode.hidden,
      );
      expect(find.text('original line'), findsOneWidget);
      expect(find.text('la traduzione'), findsNothing);
    });

    testWidgets('replace swaps the words out entirely', (tester) async {
      await _pump(
        tester,
        _plain(translation: 'la traduzione'),
        mode: LyricsTranslationMode.replace,
      );
      expect(find.text('original line'), findsNothing);
      expect(find.text('la traduzione'), findsOneWidget);
    });

    testWidgets('a line with no translation is unaffected by the mode', (
      tester,
    ) async {
      for (final mode in LyricsTranslationMode.values) {
        await _pump(tester, _plain(), mode: mode);
        expect(find.text('original line'), findsOneWidget);
      }
    });

    testWidgets('the gloss dims with its own line, not on its own clock', (
      tester,
    ) async {
      // The tint arrives through AnimatedDefaultTextStyle, so it is on the
      // inherited style rather than on the Text widget itself.
      Color colorOf() => DefaultTextStyle.of(
        tester.element(find.text('la traduzione')),
      ).style.color!;

      await _pump(
        tester,
        _plain(translation: 'la traduzione'),
        mode: LyricsTranslationMode.below,
      );
      await tester.pumpAndSettle();
      final t = FlumaelTokens.of(tester.element(find.text('la traduzione')));
      // Ink on the line being sung, muted on the others — the system's two
      // text inks, not an alpha of a colour taken off the cover.
      expect(colorOf(), t.ink);

      await _pump(
        tester,
        _plain(translation: 'la traduzione'),
        mode: LyricsTranslationMode.below,
        isActive: false,
      );
      await tester.pumpAndSettle();
      expect(colorOf(), t.inkMuted);
    });

    testWidgets('a word-synced line keeps its syllables and gains a gloss', (
      tester,
    ) async {
      await _pump(
        tester,
        _wordSynced(translation: 'la traduzione'),
        mode: LyricsTranslationMode.below,
      );
      expect(find.byType(Wrap), findsWidgets);
      expect(find.textContaining('beta'), findsOneWidget);
      expect(find.text('la traduzione'), findsOneWidget);
    });

    testWidgets('replace on a word-synced line drops the per-word fill', (
      tester,
    ) async {
      await _pump(
        tester,
        _wordSynced(translation: 'la traduzione'),
        mode: LyricsTranslationMode.replace,
      );
      // The cues time the original's words; there is nothing to fill.
      expect(find.text('alpha '), findsNothing);
      expect(find.byType(ClipRect), findsNothing);
    });
  });

  group('word grouping', () {
    test('a cue keeps its trailing space and closes the word', () {
      final words = lyricWords(_wordSynced().syllables);
      expect(words.map((w) => w.map((s) => s.text).join()), [
        'alpha ',
        'beta ',
        'gamma',
      ]);
    });

    test('syllables inside one word stay in one group', () {
      const syllables = [
        LyricsSyllable(startTime: Duration(seconds: 1), text: 'inter'),
        LyricsSyllable(startTime: Duration(seconds: 2), text: 'rupted '),
        LyricsSyllable(startTime: Duration(seconds: 3), text: 'word'),
      ];
      final words = lyricWords(syllables);
      // A Wrap over bare syllables would be free to break between "inter"
      // and "rupted"; grouping is what stops it.
      expect(words, hasLength(2));
      expect(words.first.map((s) => s.text), ['inter', 'rupted ']);
    });

    test('a cue covering two words is split into both', () {
      const syllables = [
        LyricsSyllable(startTime: Duration(seconds: 1), text: 'two words '),
      ];
      final words = lyricWords(syllables);
      expect(words.map((w) => w.single.text), ['two ', 'words ']);
      // Inexact by construction: both halves inherit the cue's timing.
      expect(words.last.single.startTime, const Duration(seconds: 1));
    });

    testWidgets('a word breaks only when it alone is wider than the line', (
      tester,
    ) async {
      await _pump(
        tester,
        _wordSynced(),
        mode: LyricsTranslationMode.hidden,
        width: 200,
      );
      // One run for the line, and one inside it for each word.
      expect(
        find.descendant(of: find.byType(Wrap), matching: find.byType(Wrap)),
        findsNWidgets(3),
      );

      LyricsSyllable cue(String text) =>
          LyricsSyllable(startTime: const Duration(seconds: 1), text: text);
      final line = LyricsLine(
        startTime: const Duration(seconds: 1),
        text: 'ab interrupted',
        syllables: [cue('ab '), cue('inter'), cue('rupted')],
      );
      double top(String text) => tester.getTopLeft(find.text(text).first).dy;
      // There is room for "ab inter", and not for the rest of its word.
      await _pump(tester, line, mode: LyricsTranslationMode.hidden, width: 380);
      expect(top('inter'), greaterThan(top('ab ')));
      expect(top('rupted'), top('inter'));

      await _pump(tester, line, mode: LyricsTranslationMode.hidden, width: 210);
      expect(top('rupted'), greaterThan(top('inter')));
      expect(tester.takeException(), isNull);
    });

    test('Chinese and Japanese break between characters, not before what '
        'closes', () {
      List<String> of(String text) => [
        for (final word in lyricWords([
          LyricsSyllable(
            startTime: const Duration(seconds: 1),
            endTime: const Duration(seconds: 3),
            text: text,
          ),
        ]))
          word.map((s) => s.text).join(),
      ];
      expect(of('「夜に駆ける」、'), ['「夜', 'に', '駆', 'け', 'る」、']);
      expect(of('きっと love me'), ['きっ', 'と ', 'love ', 'me']);
      expect(of('사랑해요 너를'), ['사랑해요 ', '너를']);
    });

    test('a cue of several characters fills through them in its own time', () {
      final parts = lyricWords(const [
        LyricsSyllable(
          startTime: Duration(seconds: 1),
          endTime: Duration(seconds: 3),
          text: '夜空',
        ),
      ]).expand((w) => w).toList();
      expect(
        [for (final p in parts) (p.startTime.inSeconds, p.endTime!.inSeconds)],
        [(1, 2), (2, 3)],
      );
    });

    testWidgets('a long line with no spaces stays inside', (tester) async {
      await _pump(
        tester,
        LyricsLine(
          startTime: const Duration(seconds: 1),
          text: '夜' * 20,
          syllables: [
            for (var i = 0; i < 20; i++)
              LyricsSyllable(
                startTime: Duration(seconds: i + 1),
                text: '夜',
              ),
          ],
        ),
        mode: LyricsTranslationMode.hidden,
        width: 340,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(LyricLine)).width, lessThan(341));
    });
  });

  group('syllable fill', () {
    Color colorOf(WidgetTester tester, String text) =>
        tester.widget<Text>(find.text(text)).style!.color!;

    testWidgets('fills the syllable being sung and nothing after it', (
      tester,
    ) async {
      await _pump(
        tester,
        _wordSynced(),
        mode: LyricsTranslationMode.hidden,
        position: const Duration(milliseconds: 2500),
      );
      final t = FlumaelTokens.of(tester.element(find.text('alpha ')));
      expect(colorOf(tester, 'alpha '), t.ink); // done
      expect(colorOf(tester, 'gamma'), t.inkQuiet); // not yet

      // Half way: the quiet word, and its first half again in full ink.
      expect(
        tester.widgetList<Text>(find.text('beta ')).map((w) => w.style!.color),
        [t.inkQuiet, t.ink],
      );
      final clip = tester.widget<ClipRect>(find.byType(ClipRect));
      expect(clip.clipper!.getClip(const Size(100, 10)).width, 50);
    });

    testWidgets('a half-sung word is read once', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        _wordSynced(),
        mode: LyricsTranslationMode.hidden,
        position: const Duration(milliseconds: 2500),
      );
      expect(
        find.semantics.byLabel(RegExp('beta.*beta', dotAll: true)),
        findsNothing,
      );
      expect(find.semantics.byLabel(RegExp('beta')), findsOne);
      semantics.dispose();
    });

    testWidgets('an inactive line is never filled', (tester) async {
      await _pump(
        tester,
        _wordSynced(),
        mode: LyricsTranslationMode.hidden,
        isActive: false,
        position: const Duration(seconds: 4),
      );
      final t = FlumaelTokens.of(tester.element(find.text('alpha ')));
      for (final word in ['alpha ', 'beta ', 'gamma']) {
        expect(colorOf(tester, word), t.inkQuiet);
      }
      expect(find.byType(ClipRect), findsNothing);
    });
  });

  testWidgets('an empty line reserves a gap, not a blank text line', (
    tester,
  ) async {
    await _pump(
      tester,
      const LyricsLine(startTime: Duration(seconds: 1), text: ''),
      mode: LyricsTranslationMode.below,
    );
    // A bare timestamp marks an instrumental break. Rendering it as text
    // would hold a full 32pt line height open for nothing.
    expect(find.byType(Text), findsNothing);
    expect(tester.getSize(find.byType(LyricLine)).height, 0);
  });

  group('the line being sung is in ink, the others quiet', () {
    for (final (label, theme) in [
      ('light', AppTheme.light),
      ('dark', AppTheme.dark),
    ]) {
      testWidgets(label, (tester) async {
        Color lineColor() => DefaultTextStyle.of(
          tester.element(find.text('original line')),
        ).style.color!;
        for (final active in [true, false]) {
          await _pump(
            tester,
            _plain(),
            mode: LyricsTranslationMode.hidden,
            isActive: active,
            theme: theme,
          );
          await tester.pumpAndSettle();
          final t = FlumaelTokens.of(
            tester.element(find.text('original line')),
          );
          expect(lineColor(), active ? t.ink : t.inkQuiet);
        }
      });
    }
  });
}
