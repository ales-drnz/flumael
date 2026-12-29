/// How long each of many keys has to wait before the next try: [first] after
/// one failure, twice as long after each one more, never over [longest].
class GrowingWait {
  GrowingWait({
    required this.first,
    required this.longest,
    this.max = 256,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final Duration first;
  final Duration longest;

  /// The most keys remembered, the oldest out first: they come from others.
  final int max;
  final DateTime Function() _now;
  final Map<String, ({int times, DateTime until})> _waits = {};

  /// Whether [key] is still to wait.
  bool holds(String key) {
    final wait = _waits[key];
    return wait != null && _now().isBefore(wait.until);
  }

  /// Once more in vain.
  void grow(String key) {
    final times = (_waits.remove(key)?.times ?? 0) + 1;
    var wait = first;
    for (var i = 1; i < times && wait < longest; i++) {
      wait *= 2;
    }
    if (wait > longest) wait = longest;
    _waits[key] = (times: times, until: _now().add(wait));
    if (_waits.length > max) _waits.remove(_waits.keys.first);
  }

  void forget(String key) => _waits.remove(key);

  void clear() => _waits.clear();
}

/// At most [most] of something from each key in a [window] of time.
class RateLimit {
  RateLimit({
    required this.most,
    required this.window,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final int most;
  final Duration window;
  final DateTime Function() _now;
  final Map<String, ({int count, DateTime until})> _seen = {};

  /// The most keys remembered, the oldest out first: they come from others.
  static const int _maxKeys = 256;

  /// One more from [key]. False: too many.
  bool take(String key) {
    var seen = _seen.remove(key);
    if (seen == null || !_now().isBefore(seen.until)) {
      seen = (count: 0, until: _now().add(window));
    }
    final allowed = seen.count < most;
    _seen[key] = (
      count: allowed ? seen.count + 1 : seen.count,
      until: seen.until,
    );
    if (_seen.length > _maxKeys) _seen.remove(_seen.keys.first);
    return allowed;
  }
}
