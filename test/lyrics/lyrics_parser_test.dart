// Pure-Dart parser tests — no Flutter binding, no server, no DB.
//
// The sample text is deliberately nonsense: every claim here is about
// timing and structure, and using real lyrics would make the fixtures
// harder to read, not easier.
import 'package:flumael/infrastructure/domain/lyrics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('timestamps', () {
    test('parses the two-digit-centisecond form the library actually uses', () {
      final doc = parseLyrics('[01:02.34]alpha');
      expect(doc.isSynced, isTrue);
      expect(
        doc.lines.single.startTime,
        const Duration(minutes: 1, seconds: 2, milliseconds: 340),
      );
      expect(doc.lines.single.text, 'alpha');
    });

    test('a fraction is padded, not read as an integer', () {
      expect(
        parseLyrics('[00:01.5]a').lines.single.startTime,
        const Duration(milliseconds: 1500),
      );
      expect(
        parseLyrics('[00:01.05]a').lines.single.startTime,
        const Duration(milliseconds: 1050),
      );
      expect(
        parseLyrics('[00:01.005]a').lines.single.startTime,
        const Duration(milliseconds: 1005),
      );
    });

    test('accepts a missing fraction and the colon spelling of it', () {
      expect(
        parseLyrics('[00:07]a').lines.single.startTime,
        const Duration(seconds: 7),
      );
      expect(
        parseLyrics('[00:07:50]a').lines.single.startTime,
        const Duration(seconds: 7, milliseconds: 500),
      );
    });

    test('minutes past 59 stay minutes', () {
      expect(
        parseLyrics('[75:00.00]a').lines.single.startTime,
        const Duration(minutes: 75),
      );
    });

    test('one line with several timestamps becomes several lines', () {
      final doc = parseLyrics('[00:10.00][01:20.00]chorus');
      expect(doc.lines, hasLength(2));
      expect(doc.lines.map((l) => l.text), everyElement('chorus'));
      expect(doc.lines.last.startTime, const Duration(minutes: 1, seconds: 20));
    });

    test('lines are ordered by time, keeping file order among equals', () {
      final doc = parseLyrics('[00:20.00]second\n[00:10.00]first');
      expect(doc.lines.map((l) => l.text), ['first', 'second']);
    });
  });

  group('metadata tags', () {
    test('are skipped without becoming lyric lines', () {
      final doc = parseLyrics('[ar:Someone]\n[ti:Something]\n[00:01.00]alpha');
      expect(doc.lines, hasLength(1));
      expect(doc.lines.single.text, 'alpha');
    });

    test('[offset:] shifts every timestamp, positive meaning "earlier"', () {
      final doc = parseLyrics('[offset:+500]\n[00:10.00]alpha');
      expect(
        doc.lines.single.startTime,
        const Duration(seconds: 9, milliseconds: 500),
      );
    });

    test('an offset can never push a line before zero', () {
      final doc = parseLyrics('[offset:+5000]\n[00:01.00]alpha');
      expect(doc.lines.single.startTime, Duration.zero);
    });
  });

  group('word cues', () {
    test('splits a line into syllables and keeps the spaces between them', () {
      final doc = parseLyrics('[00:01.00]<00:01.00>alpha <00:01.50>beta');
      final line = doc.lines.single;
      expect(doc.hasWordSync, isTrue);
      expect(line.syllables.map((s) => s.text), ['alpha ', 'beta']);
      // The whole line is still readable without looking at the syllables.
      expect(line.text, 'alpha beta');
    });

    test('a syllable ends where the next one starts', () {
      final line = parseLyrics(
        '[00:01.00]<00:01.00>a <00:01.50>b',
      ).lines.single;
      expect(line.syllables.first.endTime, const Duration(milliseconds: 1500));
    });

    test(
      'a trailing cue with no text is the line end, not an empty syllable',
      () {
        final line = parseLyrics(
          '[00:01.00]<00:01.00>alpha <00:01.50>beta<00:02.00>',
        ).lines.single;
        expect(line.syllables, hasLength(2));
        expect(line.syllables.last.text, 'beta');
        expect(line.endTime, const Duration(seconds: 2));
        // …and it gives the last syllable a real end instead of a guess.
        expect(line.syllables.last.endTime, const Duration(seconds: 2));
      },
    );

    test('text before the first cue is sung from the line start', () {
      final line = parseLyrics('[00:01.00]("<00:01.20>alpha').lines.single;
      expect(line.syllables.first.text, '("');
      expect(line.syllables.first.startTime, const Duration(seconds: 1));
      expect(line.text, '("alpha');
    });

    test('the plain text of a word-synced line is the words, not the cues', () {
      // replaceAll takes r'$4' as a literal in Dart: a parser that used it
      // would read "$4$4$4" on every such line.
      final line = parseLyrics(
        '[00:01.00]<00:01.00>alpha <00:01.50>beta',
      ).lines.single;
      expect(line.text, isNot(contains(r'$')));
      expect(line.text, 'alpha beta');
    });
  });

  group('unsynced documents', () {
    test('are reported as unsynced instead of being timestamped to zero', () {
      final doc = parseLyrics('alpha\nbeta\ngamma');
      expect(doc.isSynced, isFalse);
      expect(doc.lines, hasLength(3));
      expect(doc.lines.every((l) => !l.isSynced), isTrue);
    });

    test('a BOM does not cost the first line its timestamp', () {
      final doc = parseLyrics('﻿[00:01.00]alpha\n[00:02.00]beta');
      expect(doc.isSynced, isTrue);
      expect(doc.lines.first.startTime, const Duration(seconds: 1));
    });

    test('CRLF files parse the same as LF ones', () {
      expect(
        parseLyrics('[00:01.00]alpha\r\n[00:02.00]beta').lines,
        hasLength(2),
      );
    });
  });

  group('translations', () {
    String bilingual({required bool wordSynced}) {
      final b = StringBuffer();
      for (var i = 0; i < 8; i++) {
        final ts = '[00:${(10 + i).toString().padLeft(2, '0')}.00]';
        b.writeln('${ts}traduzione $i');
        b.writeln(
          wordSynced ? '$ts<00:${10 + i}.00>original $i' : '${ts}original $i',
        );
      }
      return b.toString();
    }

    test('the line carrying word cues is the original', () {
      final doc = parseLyrics(bilingual(wordSynced: true));
      expect(doc.hasTranslations, isTrue);
      expect(doc.lines, hasLength(8));
      expect(doc.lines.first.text, 'original 0');
      expect(doc.lines.first.translation, 'traduzione 0');
      expect(doc.lines.first.hasWordSync, isTrue);
    });

    test(
      'with no cues anywhere, the second line of the pair is the original',
      () {
        final doc = parseLyrics(bilingual(wordSynced: false));
        expect(doc.lines, hasLength(8));
        expect(doc.lines.first.text, 'original 0');
        expect(doc.lines.first.translation, 'traduzione 0');
      },
    );

    test('a handful of colliding timestamps is not a translation', () {
      // Two voices landing on the same beat in an otherwise ordinary file.
      // Folding them would delete one of the two lines outright.
      final b = StringBuffer();
      for (var i = 0; i < 20; i++) {
        b.writeln('[00:${(10 + i).toString().padLeft(2, '0')}.00]line $i');
      }
      b.writeln('[00:15.00]overlapping');
      final doc = parseLyrics(b.toString());
      expect(doc.hasTranslations, isFalse);
      expect(doc.lines, hasLength(21));
    });

    test('a monolingual file reports no translations', () {
      final doc = parseLyrics(
        '[00:01.00]alpha\n[00:02.00]beta\n[00:03.00]gamma',
      );
      expect(doc.hasTranslations, isFalse);
      expect(doc.lines.every((l) => l.translation == null), isTrue);
    });
  });

  group('degenerate input', () {
    test('null and empty give an empty document rather than throwing', () {
      expect(parseLyrics(null).isEmpty, isTrue);
      expect(parseLyrics('').isEmpty, isTrue);
      expect(parseLyrics('   \n\n  ').isEmpty, isTrue);
    });

    test('a timestamp with no text stays as an empty line', () {
      // How a file marks an instrumental gap: without it the previous line
      // would stay lit through the whole break.
      final doc = parseLyrics('[00:01.00]alpha\n[00:02.00]\n[00:03.00]beta');
      expect(doc.lines.map((l) => l.text), ['alpha', '', 'beta']);
    });

    test('non-ASCII survives parsing untouched', () {
      final doc = parseLyrics('[00:01.00]È perché così, ÀÈÉÌÒÙ');
      expect(doc.lines.single.text, 'È perché così, ÀÈÉÌÒÙ');
    });
  });
}
