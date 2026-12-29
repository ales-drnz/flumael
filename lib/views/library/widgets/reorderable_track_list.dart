import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/library/leaving_rows.dart';
import 'package:flumael/shared/widgets/library/selectable_track_row.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A playlist's tracks in an order the user can change: drag (a finger holds
/// the row first, so a scroll or a tap still works), Alt+↑/↓ on a focused row, or
/// the screen reader's "Move up/down".
///
/// A move shows at once and is sent to the server by [onMove]; if the
/// server refuses, the order goes back and the error is shown.
class ReorderableTrackList extends StatefulWidget {
  final List<MediaEntity> tracks;

  /// Sends a move: [track] to [newIndex], landing after [after] (null:
  /// the top) — both as listed, so the backend can name their entries.
  final Future<void> Function(
    MediaEntity track,
    int newIndex,
    MediaEntity? after,
  )
  onMove;

  /// After the server accepted a move, with the new order.
  final void Function(List<MediaEntity> order)? onMoved;

  /// The order on screen, as soon as it changes: a move on its way, or one
  /// taken back.
  final void Function(List<MediaEntity> order)? onOrder;

  final void Function(List<MediaEntity> order, int index) onPlay;
  final String playlistId;

  /// After the server took an entry out, as it was listed.
  final void Function(MediaEntity track)? onRemoved;

  /// The entries that just left, which fold away.
  final LeavingRows<MediaEntity> leaving;

  const ReorderableTrackList({
    super.key,
    required this.tracks,
    required this.onMove,
    required this.onPlay,
    required this.playlistId,
    this.onMoved,
    this.onOrder,
    this.onRemoved,
    required this.leaving,
  });

  /// A stable key per entry, never the index: the playlist entry's own id
  /// where the backend has one, else the track id and which occurrence of
  /// it this is (a playlist may hold a track twice).
  static List<ValueKey<String>> keysOf(List<MediaEntity> tracks) {
    final seen = <String, int>{};
    return [
      for (final t in tracks)
        ValueKey(
          t.playlistItemId != null
              ? 'entry:${t.playlistItemId}'
              : '${t.id}#${seen.update(t.id, (n) => n + 1, ifAbsent: () => 0)}',
        ),
    ];
  }

  @override
  State<ReorderableTrackList> createState() => _ReorderableTrackListState();
}

class _ReorderableTrackListState extends State<ReorderableTrackList> {
  /// The order on screen while a move is on its way — a drop lands at
  /// once instead of snapping back until the refetch.
  List<MediaEntity>? _pending;

  /// One node per row, owned here: the reorderable list rebuilds a moved
  /// row as a new element, and only a node it doesn't own keeps the
  /// keyboard focus across Alt+↑/↓.
  final Map<ValueKey<String>, FocusNode> _focus = {};

  List<MediaEntity> get _tracks => _pending ?? widget.tracks;

  @override
  void didUpdateWidget(ReorderableTrackList old) {
    super.didUpdateWidget(old);
    // A fresh list from the server replaces what we were showing.
    if (!identical(old.tracks, widget.tracks)) _pending = null;
  }

  @override
  void dispose() {
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// Nodes of entries that left go after this frame, when their rows no longer
  /// hold them.
  void _dropStaleFocus(Set<ValueKey<String>> shown) {
    final stale = _focus.keys.where((k) => !shown.contains(k)).toList();
    if (stale.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final k in stale) {
        _focus.remove(k)?.dispose();
      }
    });
  }

  Future<void> _move(int from, int to) async {
    final before = _tracks;
    final listed = widget.tracks;
    if (to < 0 || to >= before.length || from == to) return;
    final l10n = AppLocalizations.of(context);
    final moved = [...before];
    final track = moved.removeAt(from);
    moved.insert(to, track);
    setState(() => _pending = moved);
    widget.onOrder?.call(moved);
    try {
      await widget.onMove(track, to, to > 0 ? moved[to - 1] : null);
      widget.onMoved?.call(moved);
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'playlist-reorder');
      if (!mounted) return;
      // Another list since then is the server's.
      if (identical(listed, widget.tracks)) {
        setState(() => _pending = before);
        widget.onOrder?.call(before);
      }
      await ErrorDialog.failure(context, l10n.playlistMoveFailed, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tracks = _tracks;
    final keys = ReorderableTrackList.keysOf(tracks);
    final leaving = widget.leaving;
    final shown = leaving.arrange(context, keys, tracks);
    _dropStaleFocus(keys.toSet());
    final inset = PageInset.of(context);
    return SliverReorderableList(
      itemCount: shown.length,
      // Lifted over the others, a row has a ground of its own.
      proxyDecorator: (child, _, _) => PageInset(
        inset: inset,
        child: FillLevel(surface: FillSurface.sheet, child: child),
      ),
      // `onReorderItem`'s index is already adjusted for the removal: the
      // entry's index once moved, which is what the service takes.
      onReorderItem: (from, to) {
        if (leaving.dropped(from, to) case (final from, final to)) {
          _move(from, to);
        }
      },
      onReorderStart: (_) => leaving.dragStarted(),
      onReorderEnd: (_) => leaving.dragEnded(),
      itemBuilder: (context, at) {
        final place = RowPlace.of(at, shown.length);
        final entry = shown[at];
        if (entry is LeavingItem<MediaEntity>) {
          return leaving.row(
            entry,
            TrackRow(track: entry.item, place: place, onTap: () {}),
          );
        }
        final index = entry as int;
        final track = tracks[index];
        final up = index > 0 ? () => _move(index, index - 1) : null;
        final down = index < tracks.length - 1
            ? () => _move(index, index + 1)
            : null;
        return _DragStart(
          key: keys[index],
          index: at,
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): ?up,
              const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true):
                  ?down,
            },
            child: ControlActions(
              actions: {
                CustomSemanticsAction(label: l10n.queueMoveUp): ?up,
                CustomSemanticsAction(label: l10n.queueMoveDown): ?down,
              },
              child: SelectableTrackRow(
                track: track,
                index: index,
                around: () => tracks.indexed,
                place: place,
                onPlay: () => widget.onPlay(tracks, index),
                moves: true,
                row: ({required chosen, required onSelect, required onTap}) =>
                    TrackRow(
                      track: track,
                      place: place,
                      focusNode: _focus.putIfAbsent(keys[index], FocusNode.new),
                      playlistId: widget.playlistId,
                      onRemovedFromPlaylist: (_) =>
                          widget.onRemoved?.call(track),
                      chosen: chosen,
                      onSelect: onSelect,
                      onTap: onTap,
                    ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Where a row's drag starts: at once with a mouse, after [_hold] with a
/// finger. That is shorter than the long press that opens the row's menu,
/// which is the ⋯'s here.
class _DragStart extends StatelessWidget {
  static const _hold = Duration(milliseconds: 350);

  final int index;
  final Widget child;

  const _DragStart({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (event) {
      final recognizer = event.kind == PointerDeviceKind.mouse
          ? ImmediateMultiDragGestureRecognizer(debugOwner: this)
          : DelayedMultiDragGestureRecognizer(debugOwner: this, delay: _hold);
      SliverReorderableList.of(context).startItemDragReorder(
        index: index,
        event: event,
        recognizer: recognizer
          ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context),
      );
    },
    child: child,
  );
}
