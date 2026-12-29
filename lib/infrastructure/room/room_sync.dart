import 'dart:math' as math;

/// The guest's estimate of the host's clock.
///
/// NTP's idea in miniature: the guest sends its time `c`, the host answers
/// with its own `h`, the answer arrives at `c'`. If the way there and back
/// took as long, the host read `h` at the guest's `(c + c') / 2`. The
/// round trips with the smallest delay are the ones where that assumption
/// can be the least wrong, so only the best few recent samples count.
class RoomClockSync {
  RoomClockSync({this.window = 12});

  /// How many recent samples are kept.
  final int window;

  final List<_Sample> _samples = [];

  /// Host time minus guest time, in milliseconds; null before the first
  /// answer.
  double? get offsetMs {
    if (_samples.isEmpty) return null;
    // The three fastest round trips of the window, averaged.
    final best = [..._samples]..sort((a, b) => a.rtt.compareTo(b.rtt));
    final take = best.take(math.min(3, best.length)).toList();
    return take.map((s) => s.offset).reduce((a, b) => a + b) / take.length;
  }

  /// Records one ping: sent at guest time [sentMs], answered with host
  /// time [hostMs], received at guest time [receivedMs].
  void add({
    required int sentMs,
    required int hostMs,
    required int receivedMs,
  }) {
    final rtt = receivedMs - sentMs;
    if (rtt < 0) return;
    final offset = hostMs - (sentMs + receivedMs) / 2;
    _samples.add(_Sample(rtt, offset));
    if (_samples.length > window) _samples.removeAt(0);
  }

  /// Host time at guest time [guestMs], or null before the first answer.
  int? hostTimeAt(int guestMs) {
    final o = offsetMs;
    return o == null ? null : (guestMs + o).round();
  }
}

class _Sample {
  final int rtt;
  final double offset;
  const _Sample(this.rtt, this.offset);
}

/// Where a player's playhead is, from its position events.
///
/// One event alone is a poor reading: mpv sends `time-pos` at most every
/// 33 ms and it reaches Dart a little late, by a varying amount. Measured
/// on two real players, single readings put the guest ±30 ms from where it
/// was while the sound itself held within a few ms. While playing at a
/// steady rate, every event says the same thing — position minus time
/// times rate is a constant — so the median of that constant over the last
/// second is the playhead with the jitter taken out. A pause, a seek, a
/// rate change or a new track starts it over.
class PlayheadEstimator {
  PlayheadEstimator({this.window = 30});
  final int window;

  final List<double> _offsets = [];
  double _rate = 1;
  bool _playing = false;
  int _pausedAt = 0;

  /// Records the position [posMs] read at [atMs] (any monotonic clock, the
  /// same for every call).
  void add({
    required int posMs,
    required int atMs,
    required double rate,
    required bool playing,
  }) {
    if (!playing) {
      _offsets.clear();
      _playing = false;
      _pausedAt = posMs;
      return;
    }
    if (!_playing || (rate - _rate).abs() > 1e-6) {
      _offsets.clear();
      _rate = rate;
      _playing = true;
    }
    final b = posMs - atMs * rate;
    if (_offsets.isNotEmpty && (b - _median).abs() > 150) _offsets.clear();
    _offsets.add(b);
    if (_offsets.length > window) _offsets.removeAt(0);
  }

  double get _median {
    final s = [..._offsets]..sort();
    return s[s.length ~/ 2];
  }

  /// The playhead at [atMs], or null before the first reading.
  int? positionAt(int atMs) {
    if (!_playing) return _offsets.isEmpty ? _pausedAt : null;
    if (_offsets.isEmpty) return null;
    return (_median + atMs * _rate).round();
  }

  /// How many readings the current estimate rests on.
  int get samples => _offsets.length;

  void reset() {
    _offsets.clear();
    _playing = false;
  }
}

/// What the guest's player should do to be where the host is.
sealed class SyncAction {
  const SyncAction();
}

/// Close enough: play at normal speed.
class SyncHold extends SyncAction {
  const SyncHold();
}

/// A little off: play slightly faster (rate > 1) or slower until it is
/// made up. Inaudible at these rates, unlike a jump.
class SyncNudge extends SyncAction {
  final double rate;
  const SyncNudge(this.rate);
}

/// Too far off to drift back: jump to [positionMs].
class SyncSeek extends SyncAction {
  final int positionMs;
  const SyncSeek(this.positionMs);
}

/// Thresholds of [decideSync], set from measurements of two real players.
///
/// Within 6 ms the guest holds; up to 80 ms it nudges its speed by at most
/// 0.6 %; beyond that it jumps. Pitch correction is off in a room: with it
/// on, the position moves and the sound does not.
class SyncTuning {
  final int toleranceMs;
  final int seekAboveMs;
  final double maxRateDelta;

  /// Over how long a nudge aims to make the difference up.
  final int catchUpMs;

  /// Nudges come in steps of this much speed.
  final double rateStep;

  const SyncTuning({
    this.rateStep = 0.003,
    this.toleranceMs = 6,
    this.seekAboveMs = 80,
    this.maxRateDelta = 0.006,
    this.catchUpMs = 4000,
  });
}

/// Decides how to follow the host, from where the guest is ([actualMs])
/// and where it should be ([expectedMs]), both positions within the same
/// track.
SyncAction decideSync({
  required int expectedMs,
  required int actualMs,
  SyncTuning tuning = const SyncTuning(),
}) {
  final diff = expectedMs - actualMs; // > 0: the guest is behind.
  if (diff.abs() > tuning.seekAboveMs) return SyncSeek(expectedMs);
  if (diff.abs() <= tuning.toleranceMs) return const SyncHold();
  final delta = (diff / tuning.catchUpMs).clamp(
    -tuning.maxRateDelta,
    tuning.maxRateDelta,
  );
  // In steps of [rateStep]: every change of speed restarts the playhead
  // estimate (PlayheadEstimator), and a speed that moved by a hair each
  // tick would keep it from ever settling.
  final steps = (delta / tuning.rateStep).round();
  if (steps == 0) return const SyncHold();
  return SyncNudge(1 + steps * tuning.rateStep);
}

/// One step of turning the guest's playlist into the room's.
sealed class QueueOp {
  const QueueOp();
}

/// Remove the entry at [index].
class QueueRemove extends QueueOp {
  final int index;
  const QueueRemove(this.index);
  @override
  bool operator ==(Object other) =>
      other is QueueRemove && other.index == index;
  @override
  int get hashCode => index.hashCode;
  @override
  String toString() => 'remove($index)';
}

/// Append [keys] at the end, in order.
class QueueAppend extends QueueOp {
  final List<String> keys;
  const QueueAppend(this.keys);
  @override
  bool operator ==(Object other) =>
      other is QueueAppend && _sameList(other.keys, keys);
  @override
  int get hashCode => Object.hashAll(keys);
  @override
  String toString() => 'append($keys)';
}

/// Move the entry at [from] to [to], with mpv's `playlist-move` meaning of
/// [to]: the index *before* the entry is taken out (so moving down by one
/// is `to = from + 2`).
class QueueMove extends QueueOp {
  final int from;
  final int to;
  const QueueMove(this.from, this.to);
  @override
  bool operator ==(Object other) =>
      other is QueueMove && other.from == from && other.to == to;
  @override
  int get hashCode => Object.hash(from, to);
  @override
  String toString() => 'move($from→$to)';
}

/// The edits that turn [current] (the guest's playlist, by entry key) into
/// [target] (the room's) without touching the entry that is playing
/// ([playing], a key in [current]) — removing it would stop the sound.
///
/// Returns null when that is impossible: the playing entry is not in
/// [target] (the host moved on to something else), so the guest has to
/// load the room's queue afresh.
///
/// Removals go from the end so indices still to remove do not shift; the
/// result is checked by `test/room/room_sync_test.dart` by replaying it.
List<QueueOp>? planQueueEdits({
  required List<String> current,
  required List<String> target,
  String? playing,
}) {
  if (playing != null &&
      current.contains(playing) &&
      !target.contains(playing)) {
    return null;
  }
  final ops = <QueueOp>[];
  final work = [...current];
  final targetSet = target.toSet();

  // 1. Drop what the room no longer has (and duplicates beyond the first).
  final seen = <String>{};
  final keep = List<bool>.filled(work.length, false);
  for (var i = 0; i < work.length; i++) {
    keep[i] = targetSet.contains(work[i]) && seen.add(work[i]);
  }
  for (var i = work.length - 1; i >= 0; i--) {
    if (!keep[i]) {
      if (work[i] == playing) return null;
      ops.add(QueueRemove(i));
      work.removeAt(i);
    }
  }

  // 2. Add what the guest does not have yet, at the end.
  final have = work.toSet();
  final missing = [
    for (final k in target)
      if (!have.contains(k)) k,
  ];
  if (missing.isNotEmpty) {
    ops.add(QueueAppend(missing));
    work.addAll(missing);
  }

  // 3. Put everything in the room's order.
  for (var i = 0; i < target.length; i++) {
    if (work[i] == target[i]) continue;
    final from = work.indexOf(target[i], i);
    // from > i: moving up, so mpv's pre-removal target is i itself.
    ops.add(QueueMove(from, i));
    work.insert(i, work.removeAt(from));
  }
  return ops;
}

bool _sameList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
