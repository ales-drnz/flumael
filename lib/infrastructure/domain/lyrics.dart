/// LRC / ELRC parsing.
///
/// Pure Dart on purpose — no Flutter, no Riverpod, no I/O. Every rule in
/// here is a claim about what a lyrics file means, and the whole point of
/// keeping the layer inert is that `test/lyrics/` can pin those claims
/// without a server, a player or a widget tree.
///
/// The shapes this has to survive, measured over the ~3.7k `.lrc` files
/// of a large real library plus what the Plex and Jellyfin media hubs
/// hand back:
///
/// ```text
/// [ti:…]                       metadata tags — skipped, except [offset:]
/// [00:12.34]text               plain synced line (the overwhelming majority)
/// [00:12.3]/[00:12.345]        1- and 3-digit fractions
/// [00:12]                      no fraction at all
/// [00:12.34][01:30.00]text     one line, several timestamps (a repeated chorus)
/// [00:12.34]<00:12.34>word …   ELRC word cues
/// …<00:14.02>                  a trailing cue with no text: the line's END
/// [00:12.34]translation
/// [00:12.34]<…>original        two lines sharing a timestamp: bilingual file
/// text with no timestamp       an unsynced file, or a stray line inside a synced one
/// ```
library;

/// One timed segment of a word-synced line.
///
/// `text` keeps its surrounding whitespace verbatim: the renderer groups
/// syllables back into words by looking for those spaces, so trimming
/// here would glue every word of the line together.
class LyricsSyllable {
  final Duration startTime;
  final Duration? endTime;
  final String text;

  const LyricsSyllable({
    required this.startTime,
    this.endTime,
    required this.text,
  });

  LyricsSyllable copyWith({Duration? endTime}) => LyricsSyllable(
    startTime: startTime,
    endTime: endTime ?? this.endTime,
    text: text,
  );
}

/// One line of lyrics.
///
/// [syllables] is empty for a line-synced or unsynced line; [text] is
/// always the full line, so a consumer that doesn't care about word
/// timing can render [text] alone and never look at the syllables.
class LyricsLine {
  final Duration startTime;

  /// When the line stops being sung, if the file says so — the trailing
  /// ELRC cue. Null on a plain LRC line, where the only honest answer is
  /// "when the next line starts".
  final Duration? endTime;

  final List<LyricsSyllable> syllables;
  final String text;

  /// The same line in another language, when the file carries one. See
  /// [LyricsDocument.hasTranslations] for how it is recognised.
  final String? translation;

  /// False for a line that carried no timestamp at all. In an unsynced
  /// document every line is false, and [startTime] is meaningless.
  final bool isSynced;

  const LyricsLine({
    required this.startTime,
    this.endTime,
    this.syllables = const [],
    required this.text,
    this.translation,
    this.isSynced = true,
  });

  bool get hasWordSync => syllables.isNotEmpty;

  LyricsLine copyWith({String? translation}) => LyricsLine(
    startTime: startTime,
    endTime: endTime,
    syllables: syllables,
    text: text,
    translation: translation ?? this.translation,
    isSynced: isSynced,
  );
}

/// A parsed lyrics file, plus the three facts the UI has to branch on.
class LyricsDocument {
  final List<LyricsLine> lines;

  /// At least one line carries a timestamp. When false the view must not
  /// track a current line: with every line at [Duration.zero] a
  /// "last line at or before the position" search picks the *last* line
  /// for any position, and the screen auto-scrolls to the bottom and
  /// stays there.
  final bool isSynced;

  /// At least one line carries word cues.
  final bool hasWordSync;

  /// At least one line carries a translation.
  final bool hasTranslations;

  const LyricsDocument({
    required this.lines,
    required this.isSynced,
    required this.hasWordSync,
    required this.hasTranslations,
  });

  static const empty = LyricsDocument(
    lines: [],
    isSynced: false,
    hasWordSync: false,
    hasTranslations: false,
  );

  bool get isEmpty => lines.isEmpty;
}

// ─── Grammar ────────────────────────────────────────────────────────────

/// `[mm:ss]`, `[mm:ss.c]`, `[mm:ss.cc]`, `[mm:ss.mmm]`, and the `:` spelling
/// of the fraction separator that some taggers emit.
final RegExp _lineTimestamp = RegExp(
  r'\[(\d{1,3}):([0-5]?\d)(?:[.:](\d{1,3}))?\]',
);

/// ELRC word cue, same tolerance as the line timestamp.
final RegExp _wordCue = RegExp(r'<(\d{1,3}):([0-5]?\d)(?:[.:](\d{1,3}))?>');

/// `[ar:…]`, `[ti:…]`, `[offset:…]` — a whole line, key made of letters.
final RegExp _metadataTag = RegExp(r'^\[([a-zA-Z#]+)\s*:\s*([^\]]*)\]$');

/// A file is read as bilingual only when the pairing is *systematic*.
/// Three coincidental collisions in a 60-line file are two lines sung at
/// once, not a translation, and folding them would silently drop one.
const double _bilingualPairingRatio = 0.6;
const int _bilingualMinPairs = 4;

/// Which entry of a same-timestamp group is the original, when no entry
/// carries word cues to settle it.
///
/// Measured over a large real library: of 296 bilingual files, 155 can be
/// decided by the cue rule below and all 155 put the original **second**;
/// the remaining 141 have no cues anywhere and follow the same order
/// (translation first). So the fallback follows the corpus, not the
/// opposite convention some tools use — and it only ever applies to a file
/// that has no word timing at all.
const bool _originalIsLastInGroup = true;

// ─── Parsing ────────────────────────────────────────────────────────────

/// Parse an LRC / ELRC document.
///
/// Never throws: anything unrecognised degrades to an unsynced line rather
/// than being dropped, because a file we half-understand still has words
/// the user wants to read.
LyricsDocument parseLyrics(String? rawData) {
  if (rawData == null) return LyricsDocument.empty;

  // A UTF-8 BOM survives every well-behaved decoder as U+FEFF, and it sits
  // exactly where the first `[` has to be — leaving it in downgrades the
  // whole first line to unsynced.
  var raw = rawData.startsWith('﻿') ? rawData.substring(1) : rawData;
  raw = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

  var offset = Duration.zero;
  final parsed = <LyricsLine>[];

  for (final rawLine in raw.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;

    final tag = _metadataTag.firstMatch(line);
    if (tag != null) {
      // `[offset:+250]` / `[offset:-250]` shifts every timestamp, in ms.
      // Positive means the lyrics are late and must be pulled forward, per
      // the de-facto spec — hence the subtraction.
      if (tag.group(1)!.toLowerCase() == 'offset') {
        final ms = int.tryParse(tag.group(2)!.trim().replaceFirst('+', ''));
        if (ms != null) offset = Duration(milliseconds: -ms);
      }
      continue;
    }

    // Leading timestamps, one or more. `[t1][t2]text` is one line sung at
    // two points; it becomes two lines here so the rest of the pipeline
    // never has to know about the plural form.
    final starts = <Duration>[];
    var cursor = 0;
    while (true) {
      final m = _lineTimestamp.matchAsPrefix(line, cursor);
      if (m == null) break;
      starts.add(_durationOf(m.group(1)!, m.group(2)!, m.group(3)) + offset);
      cursor = m.end;
    }

    final body = line.substring(cursor);
    if (starts.isEmpty) {
      final text = body.replaceAll(_wordCue, '').trim();
      if (text.isEmpty) continue;
      parsed.add(
        LyricsLine(startTime: Duration.zero, text: text, isSynced: false),
      );
      continue;
    }

    for (final start in starts) {
      final clamped = start < Duration.zero ? Duration.zero : start;
      parsed.add(_buildLine(clamped, body));
    }
  }

  if (parsed.isEmpty) return LyricsDocument.empty;

  final isSynced = parsed.any((l) => l.isSynced);
  final lines = isSynced ? _mergeTranslations(_stableSort(parsed)) : parsed;

  return LyricsDocument(
    lines: lines,
    isSynced: isSynced,
    hasWordSync: lines.any((l) => l.hasWordSync),
    hasTranslations: lines.any((l) => l.translation != null),
  );
}

/// Body → text + syllables.
LyricsLine _buildLine(Duration start, String body) {
  final cues = _wordCue.allMatches(body).toList();
  final text = body.replaceAll(_wordCue, '').trim();

  if (cues.isEmpty) {
    return LyricsLine(startTime: start, text: text);
  }

  final syllables = <LyricsSyllable>[];
  Duration? endTime;

  // Text before the first cue is sung from the line's own start — a cue
  // list that doesn't begin at character 0 is common when the first word
  // is punctuation or an opening bracket.
  final prefix = body.substring(0, cues.first.start);
  if (prefix.trim().isNotEmpty) {
    syllables.add(LyricsSyllable(startTime: start, text: prefix));
  }

  for (var i = 0; i < cues.length; i++) {
    final cue = cues[i];
    final cueStart = _durationOf(cue.group(1)!, cue.group(2)!, cue.group(3));
    final segmentEnd = i + 1 < cues.length ? cues[i + 1].start : body.length;
    final segment = body.substring(cue.end, segmentEnd);

    // A cue with nothing after it closes the line rather than opening a
    // syllable. Very common (26k lines in a library of 3.7k files); kept as a
    // syllable it would render as an empty word AND leave the last real
    // syllable with no end, so its fill would run on a 500 ms guess.
    if (segment.trim().isEmpty && i == cues.length - 1) {
      endTime = cueStart;
      continue;
    }
    if (segment.isEmpty) continue;

    syllables.add(LyricsSyllable(startTime: cueStart, text: segment));
  }

  for (var i = 0; i < syllables.length - 1; i++) {
    syllables[i] = syllables[i].copyWith(endTime: syllables[i + 1].startTime);
  }
  if (syllables.isNotEmpty && endTime != null) {
    syllables[syllables.length - 1] = syllables.last.copyWith(endTime: endTime);
  }

  return LyricsLine(
    startTime: start,
    endTime: endTime,
    syllables: syllables,
    text: text,
  );
}

Duration _durationOf(String minutes, String seconds, String? fraction) {
  // "3" is 300 ms, "34" is 340 ms, "345" is 345 ms — pad, don't parse raw.
  final ms = fraction == null
      ? 0
      : int.parse(fraction.padRight(3, '0').substring(0, 3));
  return Duration(
    minutes: int.parse(minutes),
    seconds: int.parse(seconds),
    milliseconds: ms,
  );
}

/// Sort by start time, keeping the file's order among equal timestamps —
/// `List.sort` is not stable, and the translation pairing below reads
/// exactly that order.
List<LyricsLine> _stableSort(List<LyricsLine> lines) {
  final indexed = <(int, LyricsLine)>[
    for (var i = 0; i < lines.length; i++) (i, lines[i]),
  ];
  indexed.sort((a, b) {
    final c = a.$2.startTime.compareTo(b.$2.startTime);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$2];
}

/// Fold consecutive same-timestamp lines into one line plus a translation.
List<LyricsLine> _mergeTranslations(List<LyricsLine> lines) {
  final groups = <List<LyricsLine>>[];
  for (final line in lines) {
    if (groups.isNotEmpty &&
        line.isSynced &&
        groups.last.first.isSynced &&
        groups.last.first.startTime == line.startTime) {
      groups.last.add(line);
    } else {
      groups.add([line]);
    }
  }

  final paired = groups.where((g) => g.length > 1).length;
  if (paired < _bilingualMinPairs ||
      paired / groups.length < _bilingualPairingRatio) {
    return lines;
  }

  // Doc-level vote: the cue rule decides one group, and that verdict then
  // covers the groups it can't reach. A file mixes the two orders only if
  // it was assembled by hand, and guessing per-group would then flip the
  // languages back and forth down the screen.
  int? votedOriginal;
  for (final g in groups) {
    if (g.length != 2) continue;
    final a = g[0].hasWordSync, b = g[1].hasWordSync;
    if (a == b) continue;
    votedOriginal = a ? 0 : 1;
    break;
  }

  final merged = <LyricsLine>[];
  for (final g in groups) {
    if (g.length == 1) {
      merged.add(g.first);
      continue;
    }
    final originalIndex = votedOriginal != null && votedOriginal < g.length
        ? votedOriginal
        : (_originalIsLastInGroup ? g.length - 1 : 0);
    final original = g[originalIndex];
    final translation = [
      for (var i = 0; i < g.length; i++)
        if (i != originalIndex) g[i].text,
    ].where((t) => t.isNotEmpty).join('\n');
    merged.add(
      translation.isEmpty
          ? original
          : original.copyWith(translation: translation),
    );
  }
  return merged;
}
