import 'dart:async';

import 'package:flumael/infrastructure/domain/library_changes.dart';

/// A library's changes ([LiveLibrary.libraryChanges]) kept connected and
/// batched.
///
/// - **Batched**: the first change opens a [window] (about a second);
///   every change that arrives in it is merged, and one [LibraryChange]
///   goes out when it closes. A scan sends a message per item, and each
///   would otherwise rebuild what shows them.
/// - **Reconnected**: when the source ends or fails, it is opened again
///   after a backoff that doubles from [minBackoff] up to [maxBackoff],
///   and starts over once a connection has stayed up for [stableAfter].
/// - **Caught up**: what changed while it was down nobody will say, so the
///   first word after a drop is that the lists are out of date. Once, and not
///   more often than [catchUpEvery]: a connection something on the way closes
///   every minute must not read the library every minute.
/// - [close] cancels the source (closing the socket), the pending batch
///   and any reconnect.
class LibraryChangeFeed {
  LibraryChangeFeed(
    this._source, {
    this.window = const Duration(seconds: 1),
    this.minBackoff = const Duration(seconds: 1),
    this.maxBackoff = const Duration(minutes: 1),
    this.stableAfter = const Duration(seconds: 30),
    this.catchUpEvery = const Duration(minutes: 5),
    this.onError,
  });

  final Stream<LibraryChange> Function() _source;
  final Duration window;
  final Duration minBackoff;
  final Duration maxBackoff;
  final Duration stableAfter;
  final Duration catchUpEvery;

  /// Hears why a connection ended with an error (it is reconnected all
  /// the same).
  final void Function(Object error, StackTrace stack)? onError;

  final _out = StreamController<LibraryChange>.broadcast();
  StreamSubscription<LibraryChange>? _sub;
  Timer? _batchTimer;
  Timer? _reconnect;
  Timer? _stable;

  /// Runs since the last time the lists were read again for a drop.
  Timer? _caughtUp;

  /// The source dropped, and what was missed is not made up for yet.
  bool _missed = false;
  bool _up = false;
  LibraryChange? _pending;
  int _failures = 0;
  bool _closed = false;

  /// The batched changes.
  Stream<LibraryChange> get changes => _out.stream;

  /// How many times the source has been opened (for tests).
  int connections = 0;

  /// Opens the source. Call once.
  void start() => _connect();

  void _connect() {
    if (_closed) return;
    connections++;
    _stable = Timer(stableAfter, () => _failures = 0);
    _sub = _source().listen(
      _onChange,
      onError: (Object e, StackTrace s) {
        onError?.call(e, s);
        _dropped();
      },
      onDone: _dropped,
      cancelOnError: true,
    );
  }

  /// Opens the source again at once: the server is reached another way.
  void reopen() {
    if (_closed || connections == 0) return;
    _reconnect?.cancel();
    _stable?.cancel();
    unawaited(_sub?.cancel());
    _sub = null;
    _up = false;
    _missed = true;
    _failures = 0;
    _connect();
  }

  void _onChange(LibraryChange change) {
    _up = true;
    _catchUp();
    _take(change);
  }

  void _catchUp() {
    if (!_missed || !_up || _caughtUp != null) return;
    _missed = false;
    _caughtUp = Timer(catchUpEvery, () {
      _caughtUp = null;
      _catchUp();
    });
    _take(const LibraryChange(listsChanged: true));
  }

  void _take(LibraryChange change) {
    if (change.isEmpty) return;
    _pending = _pending?.merge(change) ?? change;
    _batchTimer ??= Timer(window, _flush);
  }

  void _flush() {
    _batchTimer = null;
    final batch = _pending;
    _pending = null;
    if (batch != null && !_closed) _out.add(batch);
  }

  void _dropped() {
    _stable?.cancel();
    _sub = null;
    _up = false;
    if (_closed) return;
    _missed = true;
    final delay = minBackoff * (1 << _failures.clamp(0, 16));
    _failures++;
    _reconnect = Timer(delay > maxBackoff ? maxBackoff : delay, _connect);
  }

  /// Stops: the source is cancelled, the pending batch dropped.
  Future<void> close() async {
    _closed = true;
    _batchTimer?.cancel();
    _reconnect?.cancel();
    _stable?.cancel();
    _caughtUp?.cancel();
    final sub = _sub;
    _sub = null;
    await sub?.cancel();
    await _out.close();
  }
}

/// The changes a server's socket says, after the empty one that says it is
/// open (`LiveLibrary.libraryChanges`): listening opens it with [open],
/// cancelling closes it.
///
/// Not a generator: one that waits for a message hears of the cancelling only
/// with the next, and the socket would stay open until then.
Stream<LibraryChange> openedLibrary<T>(
  Future<Stream<T>> Function() open,
  Iterable<LibraryChange> Function(T message) changesOf,
) {
  final out = StreamController<LibraryChange>();
  StreamSubscription<LibraryChange>? sub;
  var cancelled = false;

  Future<void> listen() async {
    try {
      final socket = await open();
      sub = socket
          .expand(changesOf)
          .listen(
            out.add,
            onError: out.addError,
            onDone: () => unawaited(out.close()),
          );
      // Given up while it opened.
      if (cancelled) return await sub!.cancel();
      out.add(const LibraryChange());
    } catch (e, s) {
      if (cancelled) return;
      out.addError(e, s);
      unawaited(out.close());
    }
  }

  out
    ..onListen = (() => unawaited(listen()))
    ..onCancel = () {
      cancelled = true;
      return sub?.cancel();
    };
  return out.stream;
}
