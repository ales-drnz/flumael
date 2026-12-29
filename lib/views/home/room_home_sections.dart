import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/utils/library_lists.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/shared/widgets/library/genre_tiles.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/library/section_frame.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flumael/views/home/home_section_state.dart';
import 'package:flumael/views/home/providers/home_providers.dart';
import 'package:flumael/views/home/providers/home_settings_provider.dart';
import 'package:flumael/views/library/library_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The genres, the ones listened to most first.
class GenresSection extends ConsumerWidget {
  const GenresSection({super.key});

  static const int _most = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(genreListProvider()).value ?? const [];
    // From the local listening log: no request. Until it is read the tiles
    // are still on their way, so they do not change places under the eye.
    final taste = loaded.length > 1 ? ref.watch(tasteProfileProvider) : null;
    final waiting = taste != null && taste.isLoading && !taste.hasValue;
    return SectionFrame(
      title: AppLocalizations.of(context).commonGenres,
      all: const LibraryLink(tab: 'genres').location,
      child: homeSectionLoading(ref, HomeSection.genres) || waiting
          ? const GenreTiles(genres: null)
          : GenreTiles(
              genres: orderGenresByTaste(
                loaded,
                taste?.value,
              ).take(_most).toList(),
            ),
    );
  }
}

/// A list of tracks, numbered: a room host's most played. A tap plays the whole
/// list from there.
class TracksSection extends ConsumerWidget {
  final HomeSection section;
  final String title;
  final List<MediaEntity> tracks;

  const TracksSection({
    super.key,
    required this.section,
    required this.title,
    required this.tracks,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = context.isWide;
    return _RowsSection(
      title: title,
      loading: homeSectionLoading(ref, section),
      most: wide ? 6 : 5,
      count: tracks.length,
      loadingRow: (place) => _LoadingTrack(place: place),
      row: (i, place) => TrackRow(
        key: ValueKey(tracks[i].id),
        track: tracks[i],
        place: place,
        rank: i + 1,
        onTap: () => ref
            .read(playerControllerProvider.notifier)
            .playAlbum(tracks, initialIndex: i),
      ),
    );
  }
}

/// The first [most] of [count] things as rows: in two columns on a wide page.
class _RowsSection extends StatelessWidget {
  final String title;
  final bool loading;
  final int most;
  final int count;
  final Widget Function(RowPlace place) loadingRow;
  final Widget Function(int index, RowPlace place) row;

  const _RowsSection({
    required this.title,
    required this.loading,
    required this.most,
    required this.count,
    required this.loadingRow,
    required this.row,
  });

  @override
  Widget build(BuildContext context) {
    final columns = context.isWide ? 2 : 1;
    final count = loading ? most : math.min(most, this.count);
    // Each column is a list of its own.
    RowPlace placeOf(int i) => RowPlace.of(
      i ~/ columns,
      (count - i % columns + columns - 1) ~/ columns,
    );
    final rows = PageInset(
      inset: 0,
      child: EvenColumns(
        count: columns,
        gap: FlumaelTokens.inlineGap,
        // The rows bring the gap between segments.
        rowGap: 0,
        children: [
          for (var i = 0; i < count; i++)
            loading ? loadingRow(placeOf(i)) : row(i, placeOf(i)),
        ],
      ),
    );
    return SectionFrame(
      title: title,
      child: loading
          ? Semantics(
              label: AppLocalizations.of(context).commonLoading,
              child: ExcludeSemantics(child: rows),
            )
          : rows,
    );
  }
}

/// A [TrackRow] on its way.
class _LoadingTrack extends StatelessWidget {
  final RowPlace place;

  const _LoadingTrack({required this.place});

  @override
  Widget build(BuildContext context) => RowFrame(
    place: place,
    child: Segment(
      place: place,
      child: const Row(
        children: [
          // Where the number goes.
          SizedBox(width: 18 + FlumaelTokens.controlGap),
          Expanded(child: LoadingRows(count: 1)),
        ],
      ),
    ),
  );
}
