import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/shared/controllers/paged_data_controller.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/detail/detail_page.dart';
import 'package:flumael/shared/widgets/detail/detail_words.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/shared/widgets/states/sliver_paged.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flumael/views/library/widgets/list_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart'
    as isp;
import 'package:material_ui/material_ui.dart';

/// The most played of a genre's [tracks], by the server's
/// play counts. Nothing at all while none is known to have been played;
/// where the tracks could not be read, that and the way to try again: Play
/// needs them too.
class PopularTracks extends ConsumerWidget {
  final List<MediaEntity>? tracks;
  final QueueSource? from;

  /// The tracks could not be read; [retrying] while they are asked for again.
  final bool failed;
  final bool retrying;
  final VoidCallback? onRetry;

  const PopularTracks({
    super.key,
    required this.tracks,
    required this.from,
    this.failed = false,
    this.retrying = false,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (failed) {
      final l10n = AppLocalizations.of(context);
      return PageSliver(
        child: Row(
          children: [
            Flexible(
              child: Text(
                l10n.detailTracksFailed,
                style: FlumaelTokens.body(
                  color: FlumaelTokens.of(context).inkMuted,
                ),
              ),
            ),
            const SizedBox(width: FlumaelTokens.controlGap),
            FlumaelButton(
              label: l10n.commonTryAgain,
              style: FlumaelButtonStyle.soft,
              size: ControlSize.s,
              loading: retrying,
              onTap: onRetry,
            ),
          ],
        ),
      );
    }
    final popular = popularTracks(tracks ?? const []);
    if (popular.isEmpty) return const SliverToBoxAdapter();
    return SliverMainAxisGroup(
      slivers: [
        DetailSection(
          AppLocalizations.of(context).libraryPopularTracks,
          first: true,
        ),
        SliverRows(
          itemCount: popular.length,
          itemBuilder: (context, i, place) => TrackRow(
            key: ValueKey('popular_${popular[i].id}'),
            track: popular[i],
            place: place,
            number: i + 1,
            onTap: () => ref
                .read(playerControllerProvider.notifier)
                .playAlbum(popular, initialIndex: i, from: from),
          ),
        ),
      ],
    );
  }
}

/// The albums of a genre, in the order chosen beside their
/// title.
class AlbumsPart extends ConsumerWidget {
  final LibrarySortCategory category;
  final PagedDataController<MediaEntity> pager;
  final isp.PagingState<int, MediaEntity> state;

  /// Nothing stands between it and the page's header.
  final bool first;

  /// Reads the page again, its albums with it.
  final VoidCallback onRefresh;

  const AlbumsPart({
    super.key,
    required this.category,
    required this.pager,
    required this.state,
    required this.first,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final grid = ref.watch(
      librarySortControllerProvider(
        category,
      ).select((s) => s.viewMode == LibraryViewMode.grid),
    );
    final albums = state.items;
    return SliverMainAxisGroup(
      slivers: [
        DetailSection(
          l10n.commonAlbums,
          first: first,
          trailing: SortButton(category: category, look: SortButtonLook.glyph),
        ),
        SliverPaged(
          state: state,
          items: albums,
          loading: SliverEntities.loading(grid: grid),
          empty: PageMessage(
            icon: AppIcons.album,
            title: l10n.libraryNoAlbumsFound,
            onAction: onRefresh,
            actionLabel: l10n.refresh,
          ),
          onRetry: onRefresh,
          builder: (context) => SliverEntities(
            items: albums,
            grid: grid,
            sign: (_) => SignShow.quiet,
            onBuilt: (i) => pager.prefetchNear(i, albums.length),
          ),
        ),
      ],
    );
  }
}
