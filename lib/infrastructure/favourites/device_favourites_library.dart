import 'dart:math';

import 'package:flumael/infrastructure/domain/forwarding_music_service.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/favourites/favourites_store.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/random_seeds.dart';

/// The user's server with the favourites of this device in the place of its
/// own: a list of favourites is read here, and the server is asked for
/// everything else. It never hears of them.
class DeviceFavouritesLibrary extends ForwardingMusicService {
  DeviceFavouritesLibrary(super.whole, this._store);

  final FavouritesStore _store;
  final RandomSeeds _seeds = RandomSeeds();

  Future<List<MediaEntity>> _page(
    MediaItemType kind, {
    required int startIndex,
    required int limit,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    PlayedFilter played = PlayedFilter.any,
  }) async {
    final wanted = nameKey(searchTerm ?? '');
    final kept = [
      for (final f in await _store.all())
        if (f.item.type == kind &&
            nameKey(f.item.name).contains(wanted) &&
            switch (played) {
              PlayedFilter.any => true,
              PlayedFilter.played => (f.item.playCount ?? 0) > 0,
              PlayedFilter.unplayed => (f.item.playCount ?? 0) == 0,
            })
          f,
    ];
    if (sortBy == SortField.random) {
      kept.shuffle(
        Random(_seeds.seedFor('$kind $searchTerm $played', startIndex)),
      );
    } else {
      int by(KeptFavourite a, KeptFavourite b) => switch (sortBy) {
        SortField.year => (a.item.productionYear ?? 0).compareTo(
          b.item.productionYear ?? 0,
        ),
        // Since when it is a favourite: what is known here.
        SortField.dateAdded => a.since.compareTo(b.since),
        SortField.playCount => (a.item.playCount ?? 0).compareTo(
          b.item.playCount ?? 0,
        ),
        SortField.lastPlayed => (a.item.lastPlayedAt ?? _never).compareTo(
          b.item.lastPlayedAt ?? _never,
        ),
        _ => nameKey(a.item.name).compareTo(nameKey(b.item.name)),
      };
      kept.sort((a, b) {
        final way = descending ? by(b, a) : by(a, b);
        if (way != 0) return way;
        final name = nameKey(a.item.name).compareTo(nameKey(b.item.name));
        return name != 0 ? name : a.item.id.compareTo(b.item.id);
      });
    }
    return [for (final f in kept.skip(startIndex).take(limit)) f.item];
  }

  static final DateTime _never = DateTime(0);

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) => isFavorite
      ? _page(
          MediaItemType.album,
          startIndex: startIndex,
          limit: limit,
          searchTerm: searchTerm,
          sortBy: sortBy,
          descending: descending,
          played: played,
        )
      : super.getAlbums(
          startIndex: startIndex,
          limit: limit,
          searchTerm: searchTerm,
          sortBy: sortBy,
          descending: descending,
          played: played,
        );

  @override
  Future<List<MediaEntity>> getArtists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
    bool enrich = true,
  }) => isFavorite
      ? _page(
          MediaItemType.artist,
          startIndex: startIndex,
          limit: limit,
          searchTerm: searchTerm,
          sortBy: sortBy,
          descending: descending,
          played: played,
        )
      : super.getArtists(
          startIndex: startIndex,
          limit: limit,
          searchTerm: searchTerm,
          sortBy: sortBy,
          descending: descending,
          played: played,
          enrich: enrich,
        );

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) => isFavorite
      ? _page(
          MediaItemType.song,
          startIndex: startIndex,
          limit: limit,
          searchTerm: searchTerm,
          sortBy: sortBy,
          descending: descending,
          played: played,
        )
      : super.getSongs(
          startIndex: startIndex,
          limit: limit,
          searchTerm: searchTerm,
          sortBy: sortBy,
          descending: descending,
          played: played,
        );

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) => favoritesOnly
      ? _page(
          MediaItemType.playlist,
          startIndex: startIndex,
          limit: limit,
          searchTerm: searchTerm,
          sortBy: sortBy,
          descending: descending,
        )
      : super.getPlaylists(
          startIndex: startIndex,
          limit: limit,
          searchTerm: searchTerm,
          sortBy: sortBy,
          descending: descending,
        );

  /// Kept by the favourites' repository, which has the item and not its id
  /// alone.
  @override
  Future<void> toggleFavorite(String itemId, bool isFavorite) =>
      throw UnsupportedError('This device keeps its own favourites');
}
