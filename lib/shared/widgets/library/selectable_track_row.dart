import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/track_selection.dart';
import 'package:flumael/shared/widgets/library/pin_drag.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Songs on their way to a playlist of the sidebar.
class DraggedTracks {
  final List<MediaEntity> tracks;
  const DraggedTracks(this.tracks);
}

/// A [TrackRow] of a list whose songs can be picked: Ctrl (⌘) picks one,
/// Shift up to one, the menu begins a choice where there are no keys. Beside
/// the sidebar what is picked is dragged onto one of its playlists; a row that
/// is not picked is dragged alone. Not where a drag [moves] the row in its own
/// list.
class SelectableTrackRow extends ConsumerWidget {
  final MediaEntity track;

  /// Its place in the whole list.
  final int index;

  /// The songs round it that are read, with their places in the list.
  final Iterable<(int, MediaEntity)> Function() around;
  final RowPlace place;

  /// A plain press, with nothing picked.
  final VoidCallback onPlay;
  final bool moves;

  /// The row itself, for a list that has more to say of a song.
  final TrackRow Function({
    required bool chosen,
    required VoidCallback onSelect,
    required VoidCallback onTap,
  })?
  row;

  const SelectableTrackRow({
    super.key,
    required this.track,
    required this.index,
    required this.around,
    required this.place,
    required this.onPlay,
    this.moves = false,
    this.row,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (chosen, dragged) = ref.watch(
      trackSelectionProvider.select((s) {
        final has = s.has(track);
        return (has, has && s.dragged);
      }),
    );
    final selection = ref.read(trackSelectionProvider.notifier);

    void press() {
      final keys = HardwareKeyboard.instance;
      if (keys.isShiftPressed) {
        selection.extend(around(), index);
      } else if (keys.isControlPressed ||
          keys.isMetaPressed ||
          !ref.read(trackSelectionProvider).isEmpty) {
        selection.toggle(track, index);
      } else {
        onPlay();
      }
    }

    void select() => selection.toggle(track, index);
    final row =
        this.row?.call(chosen: chosen, onSelect: select, onTap: press) ??
        TrackRow(
          track: track,
          place: place,
          chosen: chosen,
          onSelect: select,
          onTap: press,
        );
    // The pointer's: under a finger the row swipes ([RowSwipe]).
    if (moves || !PageOpener.hasSidebar(context)) return row;
    final tokens = FlumaelTokens.of(context);
    return Draggable<DraggedTracks>(
      // Sideways, towards the sidebar: up and down is the list's.
      affinity: Axis.horizontal,
      data: DraggedTracks(
        chosen ? ref.read(trackSelectionProvider).tracks : [track],
      ),
      dragAnchorStrategy: pointerDragAnchorStrategy,
      // Over the sidebar too.
      rootOverlay: true,
      feedback: TokenScope(
        tokens: tokens,
        child: DragPile(
          items: chosen ? ref.read(trackSelectionProvider).tracks : [track],
        ),
      ),
      onDragStarted: () => selection.drag(true),
      onDragEnd: (_) => selection.drag(false),
      child: AnimatedOpacity(
        opacity: dragged ? 0.55 : 1,
        duration: FlumaelMotion.micro,
        child: row,
      ),
    );
  }
}
