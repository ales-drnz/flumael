import 'package:flumael/infrastructure/domain/lyrics.dart';
import 'package:flumael/player/providers/lyrics_settings_provider.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The size of a lyric in a panel [width] wide: 25 on a phone, 40 beside a
/// cover on a desktop.
double lyricFontSize(double width) => (width * 0.072).clamp(25.0, 40.0);

/// How much larger the line being sung is drawn, out of its left edge. It is
/// laid out like the others, so that no line breaks anew or moves.
const double lyricSungScale = 1.06;

/// A line's height, and the space above and below it.
const double lyricLineHeight = 1.2;
double lyricLinePadding(double fontSize) => fontSize * 0.29;

TextStyle _lyricStyle(double size, Color color) => FlumaelTokens.text(
  size,
  weight: FontWeight.w700,
  height: lyricLineHeight,
  color: color,
);

/// One line: the words, and the translation under them when the file has
/// one and the user asked to see it. The line being sung is in full ink, the
/// others quiet; in an unsynced file every line is.
class LyricLine extends StatelessWidget {
  final LyricsLine line;
  final bool isActive;

  final double fontSize;
  final LyricsTranslationMode translationMode;
  final ValueNotifier<Duration> positionNotifier;

  const LyricLine({
    super.key,
    required this.line,
    required this.isActive,
    required this.fontSize,
    required this.translationMode,
    required this.positionNotifier,
  });

  @override
  Widget build(BuildContext context) {
    final translation = line.translation;
    final showsTranslation =
        translation != null && translationMode != LyricsTranslationMode.hidden;
    final replaced =
        showsTranslation && translationMode == LyricsTranslationMode.replace;

    // An empty line is an instrumental gap the file marked with a bare
    // timestamp. Blank text would reserve a whole line's height for
    // nothing.
    if (line.text.isEmpty && !showsTranslation) {
      return const SizedBox(width: double.infinity);
    }

    final children = <Widget>[
      if (replaced)
        // The cues time the original's words, so there is nothing to
        // highlight syllable by syllable here — the line lights as a whole.
        _PlainLine(text: translation, isActive: isActive, size: fontSize)
      else if (line.syllables.isEmpty)
        _PlainLine(text: line.text, isActive: isActive, size: fontSize)
      // Only the ACTIVE line follows the per-frame position notifier;
      // inactive lines render a constant 0 fill (their fillProgress is 0
      // for any position when !isActive), so their widget stays
      // byte-identical across frames.
      else if (isActive)
        ValueListenableBuilder<Duration>(
          valueListenable: positionNotifier,
          builder: (context, position, _) => _SyllableLine(
            line: line,
            position: position,
            isActive: true,
            size: fontSize,
          ),
        )
      else
        _SyllableLine(
          line: line,
          position: Duration.zero,
          isActive: false,
          size: fontSize,
        ),
      if (showsTranslation && !replaced) ...[
        SizedBox(height: fontSize * 0.16),
        _TranslationText(
          text: translation,
          isActive: isActive,
          size: fontSize * 0.55,
        ),
      ],
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }
}

/// A line with no word timing: it changes as a whole.
class _PlainLine extends StatelessWidget {
  final String text;
  final bool isActive;
  final double size;

  const _PlainLine({
    required this.text,
    required this.isActive,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return AnimatedDefaultTextStyle(
      duration: FlumaelMotion.swapIn,
      style: _lyricStyle(size, isActive ? t.ink : t.inkQuiet),
      child: Text(text),
    );
  }
}

/// The gloss under a line, a long way smaller: it follows the line, not the
/// position.
class _TranslationText extends StatelessWidget {
  final String text;
  final bool isActive;
  final double size;

  const _TranslationText({
    required this.text,
    required this.isActive,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return AnimatedDefaultTextStyle(
      duration: FlumaelMotion.swapIn,
      style: FlumaelTokens.text(
        size,
        weight: FontWeight.w500,
        height: 1.25,
        color: isActive ? t.ink : t.inkMuted,
      ),
      child: Text(text),
    );
  }
}

/// Word-synced line — purely renders fill progress computed from the
/// position passed in by the parent. No subscriptions, no state.
class _SyllableLine extends StatelessWidget {
  final LyricsLine line;
  final Duration position;
  final bool isActive;
  final double size;

  const _SyllableLine({
    required this.line,
    required this.position,
    required this.isActive,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    // Syllables are laid out per WORD, not per syllable. A Wrap over bare
    // syllables breaks the line wherever it runs out of room — including
    // in the middle of a word, since a cue usually covers a fragment.
    final words = lyricWords(line.syllables);

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final word in words)
          // One run, unless the word alone is wider than the line.
          Wrap(
            children: [
              for (final syllable in word)
                _SyllableWord(
                  text: syllable.text,
                  fillProgress: _fillOf(syllable),
                  size: size,
                ),
            ],
          ),
      ],
    );
  }

  double _fillOf(LyricsSyllable s) {
    if (!isActive || position < s.startTime) return 0.0;
    final end = _endOf(s);
    if (position >= end) return 1.0;
    final window = end - s.startTime;
    if (window.inMicroseconds <= 0) return 1.0;
    return ((position - s.startTime).inMicroseconds / window.inMicroseconds)
        .clamp(0.0, 1.0);
  }
}

/// endTime is set from the next cue, or from the line's closing cue. The 500 ms
/// guess is the last resort for a file that has neither.
Duration _endOf(LyricsSyllable s) =>
    s.endTime ?? (s.startTime + const Duration(milliseconds: 500));

/// Split a cue list into unbreakable words.
///
/// A cue's text carries its own trailing space, so a word ends at the
/// first segment that ends in whitespace. A single cue covering two words
/// is split into both, which gives them the same timing — inexact, but
/// the alternative is a two-word atom that can overflow the screen.
///
/// Chinese and Japanese write no spaces: a line may break beside each of their
/// characters, but not before what closes or after what opens. A cue of several
/// is split at them, each with its share of the time, so that it fills as one.
List<List<LyricsSyllable>> lyricWords(List<LyricsSyllable> syllables) {
  final words = <List<LyricsSyllable>>[];
  var current = <LyricsSyllable>[];

  for (final syllable in syllables) {
    for (final segment in _segments(syllable.text)) {
      for (final piece in _pieces(syllable, segment)) {
        if (current.isNotEmpty &&
            _breaks(current.last.text.runes.last, piece.text.runes.first)) {
          words.add(current);
          current = <LyricsSyllable>[];
        }
        current.add(piece);
      }
      if (segment.endsWith(' ') || segment.endsWith('\u00a0')) {
        words.add(current);
        current = <LyricsSyllable>[];
      }
    }
  }
  if (current.isNotEmpty) words.add(current);
  return words;
}

/// `"alpha beta "` → `["alpha ", "beta "]`; leading whitespace stays
/// attached to the run that follows it.
final RegExp _segmentPattern = RegExp(r'\s*\S+\s*|\s+');

Iterable<String> _segments(String text) =>
    _segmentPattern.allMatches(text).map((m) => m.group(0)!);

/// [segment] of [cue], cut wherever the line may break.
Iterable<LyricsSyllable> _pieces(LyricsSyllable cue, String segment) sync* {
  final runes = segment.runes.toList();
  final cuts = [
    0,
    for (var i = 1; i < runes.length; i++)
      if (_breaks(runes[i - 1], runes[i])) i,
    runes.length,
  ];
  if (cuts.length == 2) {
    yield LyricsSyllable(
      startTime: cue.startTime,
      endTime: cue.endTime,
      text: segment,
    );
    return;
  }
  // These characters are twice as wide as a letter.
  int width(int from, int to) => runes
      .sublist(from, to)
      .fold(0, (sum, rune) => sum + (_isIdeographic(rune) ? 2 : 1));
  final window = _endOf(cue) - cue.startTime;
  final whole = width(0, runes.length);
  Duration at(int cut) => cue.startTime + window * (width(0, cut) / whole);
  for (var i = 1; i < cuts.length; i++) {
    yield LyricsSyllable(
      startTime: at(cuts[i - 1]),
      endTime: at(cuts[i]),
      text: String.fromCharCodes(runes, cuts[i - 1], cuts[i]),
    );
  }
}

/// Whether a line may break between two characters with no space there.
bool _breaks(int before, int after) =>
    (_isIdeographic(before) || _isIdeographic(after)) &&
    !_opening.contains(before) &&
    !_closing.contains(after);

/// Chinese and Japanese characters, their punctuation and full-width forms.
/// Not Korean, which has spaces.
bool _isIdeographic(int rune) =>
    rune >= 0x2e80 && rune <= 0x312f || // radicals, punctuation, kana
    rune >= 0x31f0 && rune <= 0x31ff || // small katakana
    rune >= 0x3400 && rune <= 0x9fff ||
    rune >= 0xf900 && rune <= 0xfaff ||
    rune >= 0xff00 && rune <= 0xff9f ||
    rune >= 0x20000 && rune <= 0x3ffff;

/// What stays with the character after it, and with the one before.
final Set<int> _opening = '([{“‘「『（［｛【〈《〔｢'.runes.toSet();
final Set<int> _closing =
    ' \u00a0)]}”’,.!?:;…」』）］｝】〉》〕｣、。，．！？：；・～〜ー々ゝゞヽヾ\u3000\u3099\u309a'
            'ぁぃぅぇぉっゃゅょゎゕゖァィゥェォッャュョヮヵヶ'
        .runes
        .toSet();

/// A syllable, its sung part in full ink over the quiet whole.
class _SyllableWord extends StatelessWidget {
  final String text;
  final double fillProgress;
  final double size;

  const _SyllableWord({
    required this.text,
    required this.fillProgress,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    if (fillProgress <= 0 || fillProgress >= 1) {
      return Text(
        text,
        style: _lyricStyle(size, fillProgress >= 1 ? t.ink : t.inkQuiet),
      );
    }
    return Stack(
      children: [
        Text(text, style: _lyricStyle(size, t.inkQuiet)),
        ExcludeSemantics(
          child: ClipRect(
            clipper: _FillClipper(fillProgress),
            child: Text(text, style: _lyricStyle(size, t.ink)),
          ),
        ),
      ],
    );
  }
}

class _FillClipper extends CustomClipper<Rect> {
  final double progress;
  const _FillClipper(this.progress);

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * progress, size.height);

  @override
  bool shouldReclip(_FillClipper old) => old.progress != progress;
}
