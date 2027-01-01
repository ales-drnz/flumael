import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The songs picked in the list on screen, by their place in it.
class TrackSelection {
  final Map<int, MediaEntity> _byIndex;

  /// The last one pressed: Shift picks from here.
  final int? anchor;

  /// Whether they are being dragged.
  final bool dragged;

  TrackSelection([this._byIndex = const {}, this.anchor, this.dragged = false]);

  late final Set<(String, String?)> _entries = {
    for (final t in _byIndex.values) _entryOf(t),
  };

  bool get isEmpty => _byIndex.isEmpty;
  int get length => _byIndex.length;
  bool has(MediaEntity track) => _entries.contains(_entryOf(track));

  /// A playlist may hold a song twice: its entry tells which.
  static (String, String?) _entryOf(MediaEntity t) => (t.id, t.playlistItemId);

  /// In the list's order.
  List<MediaEntity> get tracks => [
    for (final i in _byIndex.keys.toList()..sort()) _byIndex[i]!,
  ];
}

/// How a list lets go of the songs picked in it.
typedef PickRemoval = ({
  String label,
  IconData icon,
  void Function(List<MediaEntity> tracks) run,
});

/// A list on screen whose songs can be picked.
abstract interface class PickedList {
  /// Where it is: what the picked songs open, opens from there.
  BuildContext get context;

  /// All of its songs with their places, through its filters and in its
  /// order: also those not read yet.
  Future<Iterable<(int, MediaEntity)>> everySong();

  /// Null where nothing is taken out of it.
  PickRemoval? get removal;

  /// Whether its songs are all on this device already.
  bool get onDevice;
}

final trackSelectionProvider =
    NotifierProvider<TrackSelectionController, TrackSelection>(
      TrackSelectionController.new,
    );

class TrackSelectionController extends Notifier<TrackSelection> {
  /// The lists in sight, the last one over the others.
  final List<PickedList> _lists = [];

  @override
  TrackSelection build() => TrackSelection();

  /// The one whose songs are picked.
  PickedList? onScreen() => _lists.lastOrNull;

  void show(PickedList list) => _lists
    ..remove(list)
    ..add(list);

  void hide(PickedList list) => _lists.remove(list);

  void toggle(MediaEntity track, int index) {
    final had = state.has(track);
    final entry = TrackSelection._entryOf(track);
    final next = {
      for (final MapEntry(:key, :value) in state._byIndex.entries)
        if (TrackSelection._entryOf(value) != entry) key: value,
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

  /// Every song of the [list] on screen. One that is still being read when
  /// something else is picked is left alone.
  Future<void> pickAll() async {
    final list = onScreen();
    if (list == null) return;
    final before = state;
    final all = await list.everySong();
    if (!ref.mounted || !identical(list, onScreen())) return;
    if (!identical(before, state) || all.isEmpty) return;
    state = TrackSelection({
      for (final (i, track) in all) i: track,
    }, before.anchor);
  }

  /// The list is now [list]: what was picked keeps its new place, and what is
  /// no longer there is let go.
  void follow(List<MediaEntity> list) {
    if (!ref.mounted || state.isEmpty) return;
    final anchored = state._byIndex[state.anchor];
    final entry = anchored == null ? null : TrackSelection._entryOf(anchored);
    final anchor = entry == null
        ? -1
        : list.indexWhere((t) => TrackSelection._entryOf(t) == entry);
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
    state = TrackSelection();
    return true;
  }
}
