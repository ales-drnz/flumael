/// One command that brings the player's playlist nearer to the queue.
sealed class PlaylistChange {
  const PlaylistChange();
}

class RemoveEntry extends PlaylistChange {
  const RemoveEntry(this.at);
  final int at;
}

/// The entry [key] enters at [at], before the one there.
class InsertEntry extends PlaylistChange {
  const InsertEntry(this.key, this.at);
  final int key;
  final int at;
}

/// The entry at [from] goes before the one at [to], both counted with it still
/// in its place, as mpv does.
class MoveEntry extends PlaylistChange {
  const MoveEntry(this.from, this.to);
  final int from;
  final int to;
}

/// The commands that make [held] into [wanted], to be carried out in this
/// order. Both are lists of entry keys, each there once: the same track queued
/// twice has two. As many entries as can stay where they are do.
List<PlaylistChange> playlistChanges(List<int> held, List<int> wanted) {
  final out = <PlaylistChange>[];
  final list = [...held];
  final keep = wanted.toSet();
  // From the end, so that the places still to come do not shift.
  for (var i = list.length - 1; i >= 0; i--) {
    if (keep.contains(list[i])) continue;
    list.removeAt(i);
    out.add(RemoveEntry(i));
  }
  final still = _inOrder(list, wanted);
  final known = list.toSet();
  var last = -1;
  for (final key in wanted) {
    if (still.contains(key)) {
      last = list.indexOf(key, last + 1);
    } else if (!known.contains(key)) {
      last++;
      list.insert(last, key);
      out.add(InsertEntry(key, last));
    } else {
      final from = list.indexOf(key);
      final to = last + 1;
      if (from != to) {
        out.add(MoveEntry(from, to));
        list.removeAt(from);
        list.insert(from < to ? to - 1 : to, key);
      }
      last = from < to ? to - 1 : to;
    }
  }
  return out;
}

/// The most entries of [held] that stand in the order of [wanted] already: its
/// longest increasing run of places.
Set<int> _inOrder(List<int> held, List<int> wanted) {
  final place = {for (final (i, key) in wanted.indexed) key: i};
  final places = [for (final key in held) place[key]!];
  // For each length, where the run that ends lowest ends.
  final ends = <int>[];
  final before = List.filled(places.length, -1);
  for (final (i, p) in places.indexed) {
    var low = 0;
    var high = ends.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      places[ends[mid]] < p ? low = mid + 1 : high = mid;
    }
    if (low > 0) before[i] = ends[low - 1];
    low == ends.length ? ends.add(i) : ends[low] = i;
  }
  final out = <int>{};
  for (var i = ends.isEmpty ? -1 : ends.last; i >= 0; i = before[i]) {
    out.add(held[i]);
  }
  return out;
}
