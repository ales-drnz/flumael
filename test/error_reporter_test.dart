// `ErrorReporter` — the app's error floor.
//
// Everything below is about the class NOT being the thing that breaks. It is
// installed as `FlutterError.onError` and `PlatformDispatcher.onError`, so it
// runs on the path where something has already gone wrong; a bug here turns a
// recoverable failure into a crash, or into an unbounded buffer that grows for
// the whole session.
//
// The three claims pinned here are the ones a refactor can silently undo:
//
//   1. `report` records, and the record is bounded at `_maxRecords` (200) with
//      the OLDEST dropped. An off-by-one that keeps the newest 200 by dropping
//      the newest is indistinguishable at any size below the cap.
//   2. The `onReport` hook — the seam for a crash service — is called, and a
//      hook that THROWS is swallowed. Move the `try` and the reporter escalates
//      whatever it was reporting into a crash.
//   3. `ErrorRecord.format()` carries source, message and stack, because that
//      string is the whole payload of a pasted bug report.
//
// `resetForTest()` in both setUp and tearDown: `_records`, `_logFile` and
// `onReport` are static, so a leftover hook from one test fires inside the
// next one. Nulling `_logFile` is also what keeps these tests off the
// filesystem — `_appendToLog` returns immediately when it is null.

import 'dart:io';

import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(ErrorReporter.resetForTest);
  tearDown(ErrorReporter.resetForTest);

  test('an address is recorded without its token or its user', () {
    ErrorReporter.report(
      'HttpException: closed, uri = https://nas.lan:32400/a/b.flac'
      '?download=1&X-Plex-Token=SECRET',
      null,
      context: 'smb://me:SECRET@nas/share/x',
    );
    final said = ErrorReporter.recent.single.message;
    expect(said, isNot(contains('SECRET')));
    expect(said, contains('https://nas.lan:32400/a/b.flac'));
  });

  test('a long text with no address in it takes no time', () {
    final clock = Stopwatch()..start();
    ErrorReporter.redact('x' * 1000000);
    expect(clock.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('the log starts again at its limit, in one session too', () async {
    final dir = await Directory.systemTemp.createTemp('log');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/flumael.log');
    ErrorReporter.logToForTest(file);
    final long = 'x' * 100000;
    for (var i = 0; i < 12; i++) {
      ErrorReporter.report('$i $long', null);
    }
    await ErrorReporter.writtenForTest;
    expect(await file.length(), lessThanOrEqualTo(512 * 1024));
    expect(await file.readAsString(), contains('11 xxx'));
  });

  group('reportOnce', () {
    test('reports the first failure of a kind per session', () {
      for (var i = 0; i < 5; i++) {
        ErrorReporter.reportOnce(
          const FormatException('bad'),
          null,
          source: 'artwork',
          key: 'write',
          context: 'cover $i',
        );
      }
      expect(ErrorReporter.recent, hasLength(1));
      expect(ErrorReporter.recent.single.message, contains('cover 0'));
    });

    test('a new key, source or error type is a new kind', () {
      void once(Object e, String source, String key) =>
          ErrorReporter.reportOnce(e, null, source: source, key: key);
      once(const FormatException('a'), 'artwork', 'write');
      once(const FormatException('a'), 'artwork', 'read');
      once(const FormatException('a'), 'plex', 'write');
      once(StateError('a'), 'artwork', 'write');
      once(const FormatException('b'), 'artwork', 'write');
      expect(ErrorReporter.recent, hasLength(4));
    });

    test('resetForTest forgets the kinds seen', () {
      ErrorReporter.reportOnce('x', null, source: 's', key: 'k');
      ErrorReporter.resetForTest();
      ErrorReporter.reportOnce('x', null, source: 's', key: 'k');
      expect(ErrorReporter.recent, hasLength(1));
    });
  });

  group('report', () {
    test('populates recent with source, message and stack', () {
      final stack = StackTrace.fromString('#0 someFrame (file.dart:1:1)');

      ErrorReporter.report(
        const FormatException('bad tag'),
        stack,
        source: 'download',
      );

      expect(ErrorReporter.recent, hasLength(1));
      final record = ErrorReporter.recent.single;
      expect(record.source, 'download');
      expect(record.message, contains('bad tag'));
      expect(record.stack, contains('someFrame'));
    });

    test('defaults the source to app and tolerates a null stack', () {
      ErrorReporter.report('plain failure', null);

      final record = ErrorReporter.recent.single;
      expect(record.source, 'app');
      expect(record.stack, isNull);
    });

    test('folds context into the message', () {
      ErrorReporter.report(
        'boom',
        null,
        source: 'artwork',
        context: 'fetching cover',
      );

      // The record has no `context` field of its own, so if the composition is
      // dropped the information is gone rather than merely relocated.
      expect(ErrorReporter.recent.single.message, contains('boom'));
      expect(ErrorReporter.recent.single.message, contains('fetching cover'));
    });

    test('recent is unmodifiable', () {
      ErrorReporter.report('one', null);

      expect(
        () => ErrorReporter.recent.add(ErrorReporter.recent.first),
        throwsUnsupportedError,
      );
    });
  });

  group('the 200-entry bound', () {
    test('drops the oldest, keeps the newest, and never exceeds the cap', () {
      // 205 so the overflow is unambiguous: exactly the first five must go.
      for (var i = 0; i < 205; i++) {
        ErrorReporter.report('error-$i', null);
      }

      final recent = ErrorReporter.recent;
      expect(recent, hasLength(200));
      expect(
        recent.first.message,
        contains('error-5'),
        reason:
            'the queue must drop from the FRONT — dropping the newest instead '
            'keeps the length correct while throwing away the failure the '
            'user just hit',
      );
      expect(recent.last.message, contains('error-204'));
    });

    test('exactly at the cap nothing is dropped', () {
      for (var i = 0; i < 200; i++) {
        ErrorReporter.report('error-$i', null);
      }

      expect(ErrorReporter.recent, hasLength(200));
      expect(ErrorReporter.recent.first.message, contains('error-0'));
    });
  });

  group('the onReport hook', () {
    test('fires once per report with the recorded record', () {
      final seen = <ErrorRecord>[];
      ErrorReporter.onReport = seen.add;

      ErrorReporter.report('hooked', null, source: 'test');

      expect(seen, hasLength(1));
      expect(
        identical(seen.single, ErrorReporter.recent.single),
        isTrue,
        reason: 'the hook receives the same record that lands in `recent`',
      );
    });

    test('a hook that throws does not propagate', () {
      ErrorReporter.onReport = (_) => throw StateError('reporting SDK is down');

      // The assertion is the absence of a throw. `report` is called from
      // `FlutterError.onError`, so an escaping exception here is a crash
      // inside the crash handler.
      expect(
        () => ErrorReporter.report('still recorded', null),
        returnsNormally,
      );
      expect(
        ErrorReporter.recent,
        hasLength(1),
        reason:
            'the record is stored BEFORE the hook runs, so a broken hook '
            'cannot cost us the diagnostic',
      );
    });

    test('a throwing hook does not stop the next report', () {
      var calls = 0;
      ErrorReporter.onReport = (_) {
        calls++;
        throw StateError('down');
      };

      ErrorReporter.report('one', null);
      ErrorReporter.report('two', null);

      expect(calls, 2);
      expect(ErrorReporter.recent, hasLength(2));
    });

    test('resetForTest clears the hook', () {
      ErrorReporter.onReport = (_) => throw StateError('should not run');
      ErrorReporter.resetForTest();

      expect(() => ErrorReporter.report('safe', null), returnsNormally);
    });
  });

  group('ErrorRecord.format', () {
    final at = DateTime.utc(2026, 8, 25, 12, 30);

    test('includes the timestamp, source, message and stack', () {
      final record = ErrorRecord(
        at: at,
        source: 'platform',
        message: 'connection reset',
        stack: '#0 readFromHandle (smb.dart:42:7)',
      );

      final out = record.format();
      expect(out, contains('platform'));
      expect(out, contains('connection reset'));
      expect(out, contains('readFromHandle'));
      expect(out, contains(at.toIso8601String()));
      expect(
        out.split('\n'),
        hasLength(2),
        reason: 'head line, then the stack on its own line',
      );
    });

    test('omits the stack line entirely when there is none', () {
      final record = ErrorRecord(at: at, source: 'app', message: 'no stack');

      expect(record.format(), isNot(contains('\n')));
      expect(record.format(), contains('no stack'));
    });

    test('dump joins every record', () {
      ErrorReporter.report('first', null, source: 'a');
      ErrorReporter.report('second', null, source: 'b');

      final dump = ErrorReporter.dump();
      expect(dump, contains('[a] first'));
      expect(dump, contains('[b] second'));
      expect(
        dump.indexOf('first'),
        lessThan(dump.indexOf('second')),
        reason: 'oldest first — the dump reads as a timeline',
      );
    });
  });
}
