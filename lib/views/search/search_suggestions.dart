import 'dart:async';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/shared/providers/suggestions.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/utils/library_lists.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/genre_tiles.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/library/section_frame.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flumael/views/search/arrivals.dart';
import 'package:flumael/views/search/catalogue_providers.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flumael/views/search/recent_found.dart';
import 'package:flumael/views/search/recent_searches.dart';
import 'package:flumael/views/search/suggestion_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The search before a word is typed: a page to look around in. The last
/// searches, the ways in by genre and by artist, and what goes with what one
/// has. What is new on the server is Home's to say, but where the Library has
/// only what was chosen: there Home does not know it.
class SearchSuggestions extends ConsumerWidget {
  const SearchSuggestions({super.key});

  static const double _artist = 104;

  /// The shapes of the artists on their way: more than a window shows.
  static const int _coming = 20;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final recent = ref.watch(recentSearchesProvider);
    final found = ref.watch(recentFoundProvider).value ?? const [];
    final collecting = ref.watch(collectingProvider);
    final arrivals = collecting ? ref.watch(arrivalsProvider) : null;
    final nearby = ref.watch(nearbyProvider).value ?? const <Suggestions>[];
    final genres = ref.watch(catalogueGenresProvider);
    final byTaste = orderGenresByTaste(
      genres.value ?? const <MediaEntity>[],
      (genres.value?.length ?? 0) > 1
          ? ref.watch(tasteProfileProvider).value
          : null,
    );
    final artists = ref.watch(catalogueArtistsProvider);
    final gap = context.isWide
        ? FlumaelTokens.sectionGap
        : FlumaelTokens.sectionGapDense;
    final sections = [
      if (recent.isNotEmpty || found.isNotEmpty)
        _Section(
          l10n.searchRecent,
          action: l10n.commonClear,
          onAction: () {
            ref.read(recentSearchesProvider.notifier).clear();
            if (ref.read(recentFoundStoreProvider) case final store?) {
              unawaited(changeFound(store.clear));
            }
          },
          toEdges: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: FlumaelTokens.itemGap,
            children: [
              if (recent.isNotEmpty) RecentLine(recent),
              if (found.isNotEmpty) _Found(found),
            ],
          ),
        ),
      if (genres.isLoading || byTaste.isNotEmpty)
        _Section(
          l10n.commonGenres,
          child: GenreTiles(genres: genres.isLoading ? null : byTaste),
        ),
      if (artists.isLoading || (artists.value?.isNotEmpty ?? false))
        _Section(
          l10n.commonArtists,
          toEdges: true,
          child: Rail(
            itemCount: artists.value?.length ?? _coming,
            itemExtent: _artist,
            height:
                _artist +
                CoverMetrics.textExtent(
                  MediaQuery.textScalerOf(context),
                  nameOnly: true,
                ),
            itemBuilder: (context, i) => switch (artists.value?[i]) {
              null => const _ArtistShape(),
              final artist => CoverCard(
                key: ValueKey(artist.id),
                entity: artist,
                nameOnly: true,
                sign: SignShow.quiet,
              ),
            },
          ),
        ),
      if (arrivals != null &&
          (arrivals.isLoading || (arrivals.value?.isNotEmpty ?? false)))
        LayoutBuilder(
          builder: (context, c) => _Section(
            AppLocalizations.of(context).collectionArrived,
            toEdges: Arrivals.narrow(c.maxWidth),
            child: Arrivals(albums: arrivals.value),
          ),
        ),
      if (nearby.isNotEmpty)
        LayoutBuilder(
          builder: (context, c) => _Section(
            collecting
                ? AppLocalizations.of(context).collectionNear
                : AppLocalizations.of(context).collectionNearPlayed,
            toEdges: SuggestionCards.inRow(c.maxWidth, nearby.length),
            child: SuggestionCards(nearby),
          ),
        ),
    ];

    return Semantics(
      container: true,
      label: l10n.searchSuggestions,
      explicitChildNodes: true,
      child: PageScroll(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: context.isWide ? 0 : FlumaelTokens.inlineGap,
            ),
          ),
          SliverList.separated(
            itemCount: sections.length,
            separatorBuilder: (_, _) => SizedBox(height: gap),
            itemBuilder: (_, i) => sections[i],
          ),
        ],
      ),
    );
  }
}

/// An artist on the way: the circle and the name.
class _ArtistShape extends StatelessWidget {
  const _ArtistShape();

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: Column(
      children: [
        AspectRatio(aspectRatio: 1, child: LoadingBlock(circle: true)),
        SizedBox(height: FlumaelTokens.controlGap),
        LoadingBlock(width: 64, height: 13),
      ],
    ),
  );
}

class _Section extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;

  /// The content scrolls sideways out to the page's edges.
  final bool toEdges;
  final Widget child;

  const _Section(
    this.title, {
    this.action,
    this.onAction,
    this.toEdges = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (toEdges && action == null) {
      return SectionFrame(title: title, rail: true, child: child);
    }
    final inset = EdgeInsets.symmetric(horizontal: PageInset.of(context));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: inset,
          child: SectionHeader(title, action: action, onAction: onAction),
        ),
        const SizedBox(height: FlumaelTokens.titleGap),
        toEdges ? child : Padding(padding: inset, child: child),
      ],
    );
  }
}

/// What was opened or played from the searches, on one line.
class _Found extends ConsumerWidget {
  final List<MediaEntity> items;

  const _Found(this.items);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    const side = SearchSuggestions._artist;
    return Rail(
      itemCount: items.length,
      itemExtent: side,
      height: side + CoverMetrics.textExtent(MediaQuery.textScalerOf(context)),
      itemBuilder: (context, i) {
        final item = items[i];
        return OwnLibraryScope(
          key: ValueKey(item.id),
          child: CoverCard(
            entity: item,
            note: switch (item.type) {
              MediaItemType.artist => l10n.commonArtist,
              MediaItemType.playlist => l10n.kindPlaylist,
              MediaItemType.song => l10n.kindSong,
              _ => l10n.commonAlbum,
            },
            onTap: item.type == MediaItemType.song
                ? () => ref
                      .read(playerControllerProvider.notifier)
                      .playTrack(item, own: true)
                : null,
            after: (_) => [
              AppMenuItem(
                icon: AppIcons.close,
                label: l10n.searchForgetFound,
                onPressed: () {
                  if (ref.read(recentFoundStoreProvider) case final store?) {
                    unawaited(changeFound(() => store.remove(item.id)));
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The last searches on one line, so that what is under them is in sight. One
/// is forgotten from its menu.
class RecentLine extends ConsumerWidget {
  final List<String> queries;

  const RecentLine(this.queries, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ChipLine(
    children: [
      for (final q in queries)
        AppMenuRegion(
          key: ValueKey('recent_$q'),
          contextMenuBuilder: (context) => [
            AppMenuItem(
              icon: AppIcons.close,
              label: AppLocalizations.of(context).searchRecentRemove(q),
              onPressed: () =>
                  ref.read(recentSearchesProvider.notifier).remove(q),
            ),
          ],
          child: FlumaelButton(
            label: q,
            style: FlumaelButtonStyle.soft,
            size: ControlSize.s,
            onTap: () => ref.read(globalSearchProvider.notifier).setQuery(q),
          ),
        ),
    ],
  );
}
