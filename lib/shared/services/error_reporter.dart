import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flutter/foundation.dart';

/// A single recorded failure. Kept small and serialisable so it can be shown
/// in-app and pasted into a bug report.
@immutable
class ErrorRecord {
  final DateTime at;

  /// Where it came from — `'flutter'`, `'platform'`, or a caller-supplied tag
  /// such as `'download'`. Used to group reports, not for control flow.
  final String source;
  final String message;
  final String? stack;

  const ErrorRecord({
    required this.at,
    required this.source,
    required this.message,
    this.stack,
  });

  String format() {
    final head = '${at.toIso8601String()} [$source] $message';
    return stack == null ? head : '$head\n$stack';
  }
}

/// The app's error floor: `debugPrint` is silent in release, so a failure that
/// is not reported here leaves nothing behind to diagnose.
///
/// This class is deliberately not a crash-reporting SDK. It is the seam one
/// plugs into: [onReport] is a hook such a service can be attached to without
/// touching any call site.
///
/// Three things it does:
///  - installs the two global handlers, so nothing is silently swallowed;
///  - keeps the last [_maxRecords] failures in memory ([recent]) for an
///    in-app diagnostics view;
///  - appends them to a size-capped log file, because an in-memory buffer is
///    gone by the time the user thinks to report the problem.
///
/// Every path is best-effort: the reporter must never be the thing that
/// crashes the app, so file IO failures are swallowed here on purpose.
abstract final class ErrorReporter {
  ErrorReporter._();

  static const _maxRecords = 200;
  static const _maxLogBytes = 512 * 1024;
  static const _logFileName = 'flumael.log';

  static final Queue<ErrorRecord> _records = Queue<ErrorRecord>();

  /// Attach a crash-reporting SDK here. Called for every recorded error.
  /// Must not throw.
  static void Function(ErrorRecord record)? onReport;

  /// Most recent failures, newest last. Bounded at [_maxRecords].
  static List<ErrorRecord> get recent => List.unmodifiable(_records);

  static File? _logFile;

  /// How long [_logFile] is, so that a long session cannot grow it either.
  static int _logBytes = 0;
  static Future<void> _writeChain = Future<void>.value();

  /// Installs the global handlers. Call once, early in `main()`, before
  /// `runApp`.
  static Future<void> install() async {
    final previousFlutterHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      // Keep the default behaviour (red box / console dump in debug) and add
      // recording on top, rather than replacing it.
      previousFlutterHandler?.call(details);
      report(
        details.exception,
        details.stack,
        source: 'flutter',
        context: details.context?.toString(),
      );
    };

    // Async errors the framework never sees. Returning true marks them
    // handled, which is what keeps a background failure from tearing down the
    // isolate.
    PlatformDispatcher.instance.onError = (error, stack) {
      report(error, stack, source: 'platform');
      return true;
    };

    await _initLogFile();
  }

  /// The name before `://` is bounded: without it, a long text with no address
  /// in it is read again from each of its letters, and the app stands still.
  static final RegExp _address = RegExp(
    r"""([a-zA-Z][a-zA-Z0-9+.\-]{0,20}://)(?:[^\s/@'"]*@)?([^\s?#'"]*)(?:\?[^\s'"]*)?""",
  );

  /// [text] without what an address in it may carry: who signs in, and the
  /// query, where Plex and Jellyfin put the token. An `HttpException` prints
  /// the whole address, and people paste the log into a public issue.
  static String redact(String text) =>
      text.replaceAllMapped(_address, (m) => '${m[1]}${m[2]}');

  /// Records a non-fatal failure. Use this instead of a bare
  /// `catch (e) { debugPrint(...) }` anywhere the user could be left
  /// wondering why nothing happened.
  static void report(
    Object error,
    StackTrace? stack, {
    String source = 'app',
    String? context,
  }) {
    final message = redact(
      context == null ? '$error' : '$error (during $context)',
    );
    final record = ErrorRecord(
      at: DateTime.now(),
      source: source,
      message: message,
      stack: stack?.toString(),
    );

    _records.addLast(record);
    while (_records.length > _maxRecords) {
      _records.removeFirst();
    }

    if (kDebugMode) debugPrint('[$source] $message');

    try {
      onReport?.call(record);
    } catch (_) {
      // A broken reporting hook must not escalate into a crash.
    }

    _appendToLog(record);
  }

  static const _maxOnceKeys = 512;
  static final LinkedHashSet<String> _onceKeys = LinkedHashSet<String>();

  /// [report] for a hot or repetitive path — per cover, per file, per
  /// progress tick, per retry: only the first failure of a kind reaches the
  /// log in a session. A kind is [source] + [key] + the error's runtime
  /// type, so a different failure on the same path is still heard of.
  /// Bounded at [_maxOnceKeys] kinds (oldest forgotten first).
  ///
  /// [key] names the operation (`'write'`, `'timeline-progress'`), never
  /// the item: a key per cover would report every cover again.
  static void reportOnce(
    Object error,
    StackTrace? stack, {
    required String source,
    required String key,
    String? context,
  }) {
    final kind = '$source\u0000$key\u0000${error.runtimeType}';
    if (!_onceKeys.add(kind)) return;
    while (_onceKeys.length > _maxOnceKeys) {
      _onceKeys.remove(_onceKeys.first);
    }
    report(error, stack, source: source, context: context ?? key);
  }

  static Future<void> _initLogFile() async {
    try {
      final root = await ServerStoragePaths.persistentRoot();
      final file = File('${root.path}/$_logFileName');
      _logBytes = await file.exists() ? await file.length() : 0;
      _logFile = file;
    } catch (_) {
      // No log file is survivable; [recent] still works.
    }
  }

  /// Serialised through [_writeChain] so concurrent reports can't interleave
  /// partial lines in the file.
  static void _appendToLog(ErrorRecord record) {
    final file = _logFile;
    if (file == null) return;
    _writeChain = _writeChain.then((_) async {
      try {
        final bytes = utf8.encode('${record.format()}\n\n');
        // Past the limit it starts again: the newest failures are the ones
        // looked for.
        final full = _logBytes + bytes.length > _maxLogBytes;
        await file.writeAsBytes(
          bytes,
          mode: full ? FileMode.write : FileMode.append,
        );
        _logBytes = full ? bytes.length : _logBytes + bytes.length;
      } catch (_) {
        // Best effort.
      }
    });
  }

  /// The whole in-memory buffer.
  @visibleForTesting
  static String dump() => _records.map((r) => r.format()).join('\n\n');

  /// Forgets every failure so far, and waits for the log's last line.
  static Future<void> clear() async {
    _records.clear();
    _onceKeys.clear();
    await _writeChain;
  }

  @visibleForTesting
  static void logToForTest(File file) {
    _logFile = file;
    _logBytes = 0;
  }

  @visibleForTesting
  static Future<void> get writtenForTest => _writeChain;

  @visibleForTesting
  static void resetForTest() {
    _records.clear();
    _onceKeys.clear();
    _logFile = null;
    _logBytes = 0;
    onReport = null;
    _writeChain = Future<void>.value();
  }
}
