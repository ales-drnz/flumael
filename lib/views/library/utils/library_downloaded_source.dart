import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/views/library/providers/library_filters.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The "Downloaded" filter's list: read from the device, not the server,
/// in one piece (it is already all in memory), then narrowed and ordered
/// here with the tab's other filters and its order.
///
/// Ordered on the device, so only the orders it has data for: name, year
/// (albums) and play count / last played where the snapshot carries them;
/// "date added" keeps the order they were downloaded in. Favourites are
/// narrowed by the list's favourite overlay, as for every list.
Future<List<MediaEntity>> downloadedLibraryItems(
  WidgetRef ref,
  LibrarySortCategory category,
  Set<LibraryFilter> filters,
  LibrarySortSettings sort,
) async {
  final downloads = ref.read(downloadServiceProvider.notifier);
  final List<MediaEntity> items;
  if (category == LibrarySortCategory.songs) {
    final serverId = ref.read(ownServerIdProvider);
    if (serverId == null) return const [];
    final tracks = await downloads.getAllOfflineTracksForServer(serverId);
    items = [for (final t in tracks) t.metadata];
  } else {
    final snaps = await downloads.getAllAlbumSnapshots();
    // A playlist or a mix is saved whole too, and is no album.
    items = [
      for (final s in snaps)
        if (s.album.type == MediaItemType.album &&
            !s.album.id.startsWith(DownloadService.mixSnapshotPrefix))
          s.album,
    ];
  }
  return orderLocally(
    filters.contains(LibraryFilter.unplayed)
        ? items.where((e) => (e.playCount ?? 0) == 0).toList()
        : items,
    sort,
  );
}

/// [items] in [sort]'s order, as far as the entities can tell.
List<MediaEntity> orderLocally(
  List<MediaEntity> items,
  LibrarySortSettings sort,
) {
  final list = [...items];
  if (sort.sortBy == LibrarySortBy.random) return list..shuffle();
  int cmp(MediaEntity a, MediaEntity b) => switch (sort.sortBy) {
    LibrarySortBy.year => (a.productionYear ?? 0).compareTo(
      b.productionYear ?? 0,
    ),
    LibrarySortBy.mostPlayed => (a.playCount ?? 0).compareTo(b.playCount ?? 0),
    LibrarySortBy.recentlyPlayed =>
      (a.lastPlayedAt?.millisecondsSinceEpoch ?? 0).compareTo(
        b.lastPlayedAt?.millisecondsSinceEpoch ?? 0,
      ),
    LibrarySortBy.dateAdded => 0,
    _ => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
  };
  // A stable sort: "date added" (0 everywhere) keeps the download order.
  final indexed = list.asMap().entries.toList()
    ..sort((x, y) {
      final c = cmp(x.value, y.value);
      return c != 0 ? c : x.key.compareTo(y.key);
    });
  final ordered = [for (final e in indexed) e.value];
  return sort.sortOrder == LibrarySortOrder.descending
      ? ordered.reversed.toList()
      : ordered;
}
