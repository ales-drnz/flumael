import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The songs picked in the list on screen, by their place in it.
class TrackSelection {
  final Map<int, MediaEntity> _byIndex;

  /// The last one pressed: Shift picks from here.
  final int? anchor;

  /// Whether they are being dragged.
  final bool dragged;

  const TrackSelection([
    this._byIndex = const {},
    this.anchor,
    this.dragged = false,
  ]);

  bool get isEmpty => _byIndex.isEmpty;
  int get length => _byIndex.length;
  bool has(MediaEntity track) => _byIndex.values.any((t) => _same(t, track));

  /// A playlist may hold a song twice: its entry tells which.
  static bool _same(MediaEntity a, MediaEntity b) =>
      a.id == b.id && a.playlistItemId == b.playlistItemId;

  /// In the list's order.
  List<MediaEntity> get tracks => [
    for (final i in _byIndex.keys.toList()..sort()) _byIndex[i]!,
  ];
}

final trackSelectionProvider =
    NotifierProvider<TrackSelectionController, TrackSelection>(
      TrackSelectionController.new,
    );

class TrackSelectionController extends Notifier<TrackSelection> {
  @override
  TrackSelection build() => const TrackSelection();

  void toggle(MediaEntity track, int index) {
    final had = state.has(track);
    final next = {
      for (final MapEntry(:key, :value) in state._byIndex.entries)
        if (!TrackSelection._same(value, track)) key: value,
      if (!had) index: track,
    };
    state = TrackSelection(next, index);
  }

  /// From the last one pressed to [index]. [list] holds the songs round them
  /// with their places.
  void extend(Iterable<(int, MediaEntity)> list, int index) {
    final from = state.anchor ?? index;
    final (a, b) = from < index ? (from, index) : (index, from);
    state = TrackSelection({
      ...state._byIndex,
      for (final (i, track) in list)
        if (i >= a && i <= b) i: track,
    }, from);
  }

  /// The list is now [list]: what was picked keeps its new place, and what is
  /// no longer there is let go.
  void follow(List<MediaEntity> list) {
    if (!ref.mounted || state.isEmpty) return;
    final anchored = state._byIndex[state.anchor];
    final anchor = anchored == null
        ? -1
        : list.indexWhere((t) => TrackSelection._same(t, anchored));
    state = TrackSelection(
      {
        for (final (i, track) in list.indexed)
          if (state.has(track)) i: track,
      },
      anchor < 0 ? null : anchor,
      state.dragged,
    );
  }

  void drag(bool on) =>
      state = TrackSelection(state._byIndex, state.anchor, on);

  /// Whether there was anything to clear.
  bool clear() {
    if (!ref.mounted || state.isEmpty && !state.dragged) return false;
    state = const TrackSelection();
    return true;
  }
}
