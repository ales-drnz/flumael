import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/library/selectable_track_row.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A song among [songs], the ones a search found: it says whether it is in the
/// Library, and can be picked, but for a room host's.
class FoundSong extends ConsumerWidget {
  final List<MediaEntity> songs;
  final int index;
  final RowPlace place;
  final VoidCallback onPlay;

  const FoundSong({
    super.key,
    required this.songs,
    required this.index,
    required this.place,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = songs[index];
    TrackRow row({
      required VoidCallback onTap,
      bool chosen = false,
      VoidCallback? onSelect,
    }) => TrackRow(
      track: track,
      sign: SignShow.adding,
      place: place,
      chosen: chosen,
      onSelect: onSelect,
      onTap: onTap,
    );
    if (watchHostLibrary(context, ref) != null) {
      return HostTrackDrag(
        track: track,
        child: row(onTap: onPlay),
      );
    }
    return SelectableTrackRow(
      track: track,
      index: index,
      around: () => songs.indexed,
      place: place,
      onPlay: onPlay,
      row: ({required chosen, required onSelect, required onTap}) =>
          row(onTap: onTap, chosen: chosen, onSelect: onSelect),
    );
  }
}
