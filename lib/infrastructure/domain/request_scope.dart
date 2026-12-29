import 'dart:async';

/// The server requests one piece of UI is waiting for — a page of a list,
/// a search, a detail page — cancelled together when it no longer wants
/// them.
///
/// The scope travels through a [Zone], not through the [MusicService]
/// signatures: whatever runs inside [run] — the call, its enrichment
/// requests, the requests of an album walk it falls back to — sees it as
/// [current]. A backend that can cancel (Plex, Jellyfin) binds a cancel
/// token of its own to the scope the first time it is asked inside it
/// ([onCancel]) and sends every request of that zone through it; the
/// indexed backends (Drift, SMB, local) ignore it, and a call made outside
/// any scope (playback, the queue build, the artwork pipeline) is never
/// cancelled.
///
/// A cancelled request fails with the backend's own cancellation error
/// (`PlexException.isCancelled`, `JellyfinException.isCancelled`), which
/// is not a failure: `isRequestCancelled` (`retry_policy.dart`) recognises
/// it, and nothing reports it, shows it or retries it.
///
/// One scope is cancelled once; make a new one for the next page, query
/// or provider build.
final class RequestScope {
  RequestScope();

  static final Object _zoneKey = Object();

  /// The scope the calling code runs in, or null outside any.
  static RequestScope? get current {
    final scope = Zone.current[_zoneKey];
    return scope is RequestScope ? scope : null;
  }

  /// Runs [body] outside any scope: for work shared by several callers (a
  /// single-flight, a cache filled once), which one caller leaving must not
  /// cancel for the others.
  static T detached<T>(T Function() body) =>
      runZoned(body, zoneValues: {_zoneKey: null});

  bool _cancelled = false;
  final List<void Function()> _onCancel = [];

  /// Whether [cancel] has been called.
  bool get isCancelled => _cancelled;

  /// Runs [body] with this scope as [current].
  Future<T> run<T>(Future<T> Function() body) =>
      runZoned(body, zoneValues: {_zoneKey: this});

  /// Cancels every request made in this scope, in flight or to come.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    final callbacks = List.of(_onCancel);
    _onCancel.clear();
    for (final callback in callbacks) {
      callback();
    }
  }

  /// Calls [callback] when the scope is cancelled — at once when it
  /// already is.
  void onCancel(void Function() callback) {
    if (_cancelled) {
      callback();
      return;
    }
    _onCancel.add(callback);
  }
}
