import 'dart:async';

import 'package:flumael/shared/services/error_reporter.dart';

/// A connection opened when it is first needed, shared by everyone who needs
/// it at once, and closed when nobody has for [idleFor].
///
/// The time is what ends it, not a server switch: the queue, a download or a
/// listening room may still read from the library that was left, and a use in
/// progress keeps the connection open however long it takes. The next use
/// after a close opens a new one.
class OnDemandConnection<T extends Object> {
  OnDemandConnection({
    required Future<T> Function() connect,
    required Future<void> Function(T connection) close,
    this.idleFor = const Duration(minutes: 10),
  }) : _connect = connect,
       _close = close;

  final Future<T> Function() _connect;
  final Future<void> Function(T connection) _close;

  /// How long the connection stays open with no use of it. Longer than most
  /// tracks, so reading the lyrics of each one finds it open.
  final Duration idleFor;

  Future<T>? _opening;
  Timer? _idle;
  int _uses = 0;

  /// Runs [body] with the connection, opening it first when there is none.
  Future<R> use<R>(Future<R> Function(T connection) body) async {
    _uses++;
    _idle?.cancel();
    try {
      return await body(await _open());
    } finally {
      _uses--;
      if (_uses == 0 && _opening != null) {
        _idle = Timer(idleFor, () => unawaited(closeIfUnused()));
      }
    }
  }

  Future<T> _open() async {
    final opening = _opening ??= _connect();
    try {
      return await opening;
    } catch (_) {
      // Not kept: the next use tries again.
      if (identical(_opening, opening)) _opening = null;
      rethrow;
    }
  }

  /// Closes the connection now, unless something is using it.
  Future<void> closeIfUnused() async {
    final opening = _opening;
    if (_uses > 0 || opening == null) return;
    _idle?.cancel();
    _opening = null;
    try {
      await _close(await opening);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'server',
        key: 'connection-close',
        context: 'closing an idle connection',
      );
    }
  }
}
