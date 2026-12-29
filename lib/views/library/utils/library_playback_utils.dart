import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/live_library_updates.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/views/library/providers/library_filters.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Why a list is read again: its order, another library, or this one's
/// contents on the server.
enum ListChange { order, library, contents }

/// Calls [onRefresh] when what a list shows changes; [catalogue]: the list is
/// of the server's music, not of the Library's. Call from inside [build].
void listenLibraryRefresh(
  WidgetRef ref,
  LibrarySortCategory category,
  void Function(ListChange change) onRefresh, {
  bool catalogue = false,
}) {
  ref.listen(librarySortControllerProvider(category), (prev, next) {
    if (prev?.sortBy != next.sortBy || prev?.sortOrder != next.sortOrder) {
      onRefresh(ListChange.order);
    }
  });
  ref.listen(catalogue ? catalogueServiceProvider : musicServiceProvider, (
    prev,
    next,
  ) {
    if (prev != next) onRefresh(ListChange.library);
  });
  // Items added or removed on the server, heard live.
  ref.listen(
    libraryLiveRevisionProvider,
    (_, _) => onRefresh(ListChange.contents),
  );
}

/// How many songs a library Play / Shuffle queues: enough to play for a
/// day, bounded so the queue build stays one request.
const int kLibraryPlayLimit = 500;

/// How many albums / artists a Play walks for their tracks, four at a time.
/// The tab shows many more; past this the queue would be longer than anyone
/// plays and the wait before the first note longer than anyone waits.
const int kLibraryPlayCollections = 25;

/// The songs that Play, or Shuffle, on a section of the Library is about:
/// what is listed there through [filters] and in [sort]'s order, not only the
/// [items] scrolled in so far.
///
/// With the [whole] list in hand they are taken from it. Otherwise the server
/// is asked with the same filters, and at random for a [shuffle]: the first
/// ones of the list would always be the same.
///
/// [downloads] answers for a list of what is on the device, which needs no
/// server. Fails only when nothing at all could be read.
Future<List<MediaEntity>> libraryTracksToPlay({
  required MusicService service,
  required DownloadService downloads,
  required LibrarySortCategory category,
  required LibrarySortSettings sort,
  required Set<LibraryFilter> filters,
  required List<MediaEntity> items,
  required bool whole,
  required bool shuffle,
}) async {
  final sortBy = shuffle
      ? SortField.random
      : sort.fieldFor(category, service.capabilities);
  final descending = !shuffle && sort.sortOrder.value;
  final isFavorite = filters.contains(LibraryFilter.favorites);
  final played = filters.contains(LibraryFilter.unplayed)
      ? PlayedFilter.unplayed
      : PlayedFilter.any;
  if (category == LibrarySortCategory.songs) {
    if (whole) return items;
    return service.getSongs(
      limit: kLibraryPlayLimit,
      sortBy: sortBy,
      descending: descending,
      isFavorite: isFavorite,
      played: played,
    );
  }

  const limit = kLibraryPlayCollections;
  final List<MediaEntity> scope;
  if (!shuffle) {
    scope = items.take(limit).toList();
  } else if (whole) {
    scope = ([...items]..shuffle()).take(limit).toList();
  } else if (category == LibrarySortCategory.artists) {
    scope = await service.getArtists(
      limit: limit,
      sortBy: sortBy,
      isFavorite: isFavorite,
      played: played,
      enrich: false,
    );
  } else {
    scope = await service.getAlbums(
      limit: limit,
      sortBy: sortBy,
      isFavorite: isFavorite,
      played: played,
    );
  }

  final onDevice = filters.contains(LibraryFilter.downloaded);
  (Object, StackTrace)? failure;
  Future<List<MediaEntity>> tracksOf(MediaEntity e) async {
    try {
      if (onDevice) {
        final snapshot = await downloads.getAlbumSnapshot(e.id);
        return [
          for (final t in snapshot?.tracks ?? const <MediaEntity>[])
            if (downloads.isTrackDownloadedSync(t.id)) t,
        ];
      }
      return e.type == MediaItemType.artist
          ? await service.getArtistTracks(e.id)
          : await service.getAlbumTracks(e.id);
    } catch (err, st) {
      // One album that fails to answer does not cancel the others.
      failure ??= (err, st);
      if (!isRequestCancelled(err)) {
        ErrorReporter.reportOnce(
          err,
          st,
          source: 'library-play',
          key: 'tracks',
          context: 'tracks of ${e.type.name} ${e.id}',
        );
      }
      return const [];
    }
  }

  final tracks = <MediaEntity>[];
  for (var i = 0; i < scope.length; i += 4) {
    final some = await Future.wait(scope.skip(i).take(4).map(tracksOf));
    some.forEach(tracks.addAll);
  }
  if (failure case (final error, final stack)? when tracks.isEmpty) {
    Error.throwWithStackTrace(error, stack);
  }
  return tracks;
}
