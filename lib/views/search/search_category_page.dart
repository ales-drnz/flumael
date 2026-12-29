import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/shared/controllers/paged_data_controller.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/shared/widgets/states/sliver_paged.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/views/library/utils/picks_tracks.dart';
import 'package:flumael/views/library/widgets/list_controls.dart';
import 'package:flumael/views/library/widgets/selection_actions.dart';
import 'package:flumael/views/search/found_song.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart'
    as isp;
import 'package:material_ui/material_ui.dart';

/// One page of everything of [type] ('songs', 'albums', 'artists',
/// 'playlists') matching [query]: the list method with `searchTerm:`, paged,
/// as `search()` answers only a handful per kind.
Future<List<MediaEntity>> searchCategoryPage(
  MusicService service,
  String type,
  String query,
  int startIndex,
) => switch (type) {
  'songs' => service.getSongs(startIndex: startIndex, searchTerm: query),
  'albums' => service.getAlbums(startIndex: startIndex, searchTerm: query),
  'artists' => service.getArtists(startIndex: startIndex, searchTerm: query),
  'playlists' => service.getPlaylists(
    startIndex: startIndex,
    searchTerm: query,
  ),
  _ => Future.value(const <MediaEntity>[]),
};

/// Everything of one kind that matches a search.
class SearchCategoryPage extends ConsumerStatefulWidget {
  final String query;
  final String type; // 'artists', 'albums', 'playlists', 'songs'

  const SearchCategoryPage({
    super.key,
    required this.query,
    required this.type,
  });

  @override
  ConsumerState<SearchCategoryPage> createState() => _SearchCategoryPageState();
}

class _SearchCategoryPageState extends ConsumerState<SearchCategoryPage>
    with PicksTracks {
  late final PagedDataController<MediaEntity> _pager = PagedDataController(
    fetchPage: (startIndex) => searchCategoryPage(
      ref.read(catalogueServiceProvider),
      widget.type,
      widget.query,
      startIndex,
    ),
  );

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _play({required bool shuffle}) {
    final items = _pager.raw.value.items;
    if (items.isEmpty) return;
    final player = ref.read(playerControllerProvider.notifier);
    unawaited(shuffle ? player.shufflePlay(items) : player.playAlbum(items));
  }

  Widget _songs(List<MediaEntity> items) => SliverList.builder(
    itemCount: items.length,
    itemBuilder: (context, i) {
      _pager.prefetchNear(i, items.length);
      return FoundSong(
        songs: items,
        index: i,
        place: RowPlace.of(i, items.length),
        onPlay: () => ref
            .read(playerControllerProvider.notifier)
            .playAlbum(items, initialIndex: i),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final songs = widget.type == 'songs';
    final title = switch (widget.type) {
      'songs' => l10n.commonSongs,
      'albums' => l10n.commonAlbums,
      'artists' => l10n.commonArtists,
      _ => l10n.commonPlaylists,
    };
    return Scaffold(
      body: ValueListenableBuilder<isp.PagingState<int, MediaEntity>>(
        valueListenable: _pager.raw,
        builder: (context, state, _) => PageScroll(
          onRefresh: _pager.refreshAndWait,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            PageSliver(
              child: PageTitle(l10n.searchResultsForQuery(title, widget.query)),
            ),
            if (songs)
              ListControls(
                onPlay: () => _play(shuffle: false),
                onShuffle: () => _play(shuffle: true),
                enabled: state.items.isNotEmpty,
                selection: watchPicking() ? const SelectionActions() : null,
              ),
            SliverPaged(
              state: state,
              items: state.items,
              loading: SliverEntities.loading(
                grid: !songs,
                circle: widget.type == 'artists',
              ),
              empty: PageMessage(
                icon: AppIcons.search_off,
                title: l10n.searchNoResultsMessage(widget.query),
              ),
              onRetry: _pager.refreshAndWait,
              builder: (context) => songs
                  ? _songs(state.items)
                  : SliverEntities(
                      items: state.items,
                      grid: true,
                      sign: (_) => SignShow.adding,
                      onBuilt: (i) =>
                          _pager.prefetchNear(i, state.items.length),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
