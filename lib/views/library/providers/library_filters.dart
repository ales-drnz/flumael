import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The narrowings a Library tab can put on its list, as chips under the
/// toolbar. A favourite album is an album, so its filter belongs in the Albums
/// tab; the favourite songs are a playlist (`FavouriteSongsPage`).
enum LibraryFilter {
  /// The service's own favourite filter (Plex a rating, Jellyfin
  /// `isFavorite`, the local table for SMB / Local).
  favorites,

  /// What is on this device, read from the downloads — never from the
  /// server, so it works offline. Albums come from the album snapshots,
  /// songs from the download index.
  downloaded,

  /// Never played, through [PlayedFilter.unplayed].
  unplayed;

  /// The filter's id in a Library link (`/library?filter=favorites`).
  String get id => name;

  static LibraryFilter? fromId(String? id) =>
      values.where((f) => f.name == id).firstOrNull;
}

extension LibraryFilterOptions on LibrarySortCategory {
  /// The filters this tab can honour with [service].
  ///
  /// Every backend narrows albums, artists and songs by play state (the
  /// indexed ones through their tracks' play counts). Only albums and songs
  /// know what is downloaded (artists and playlists have no download of
  /// their own).
  ///
  /// A library without favourites ([ServiceCapabilities.favourites]) or
  /// downloads ([ServiceCapabilities.downloads]) — a room host's, in room
  /// mode: its favourites are the host's and the user's own files are not
  /// its — offers neither filter.
  List<LibraryFilter> filtersFor(MusicService service) {
    final caps = service.capabilities;
    final all = switch (this) {
      LibrarySortCategory.albums => const [
        LibraryFilter.favorites,
        LibraryFilter.downloaded,
        LibraryFilter.unplayed,
      ],
      LibrarySortCategory.artists => const [
        LibraryFilter.favorites,
        LibraryFilter.unplayed,
      ],
      LibrarySortCategory.songs => const [
        LibraryFilter.downloaded,
        LibraryFilter.unplayed,
      ],
      LibrarySortCategory.playlists => const [LibraryFilter.favorites],
      _ => const <LibraryFilter>[],
    };
    return [
      for (final f in all)
        if (switch (f) {
          LibraryFilter.favorites => caps.favourites,
          LibraryFilter.downloaded => caps.downloads,
          LibraryFilter.unplayed => true,
        })
          f,
    ];
  }
}

/// The filters on for a tab. Not persisted: a filter left on across
/// launches makes a library look emptied. A Library link sets them.
final libraryFiltersProvider =
    NotifierProvider.family<
      LibraryFilters,
      Set<LibraryFilter>,
      LibrarySortCategory
    >(LibraryFilters.new);

class LibraryFilters extends Notifier<Set<LibraryFilter>> {
  LibraryFilters(LibrarySortCategory _);

  @override
  Set<LibraryFilter> build() => const {};

  void toggle(LibraryFilter filter) => state = state.contains(filter)
      ? ({...state}..remove(filter))
      : {...state, filter};

  void set(Set<LibraryFilter> filters) => state = Set.unmodifiable(filters);
}

/// A cache key that keeps each combination of filters apart: the list
/// with Favourites on is not the list with it off.
String filteredCacheKey(String base, Set<LibraryFilter> filters) {
  if (filters.isEmpty) return base;
  final ids = filters.map((f) => f.id).toList()..sort();
  return '${base}_${ids.join('_')}';
}
