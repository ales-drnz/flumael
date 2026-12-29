import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'home_providers.g.dart';

/// Reads a list of the Library again as what was chosen for it changes: only
/// the lists made of that, since the server's own are the same.
void _followCollection(Ref ref) =>
    ref.listen(collectionRevisionProvider, (_, _) {
      if (ref.read(collectionProvider).on) ref.invalidateSelf();
    });

@riverpod
Future<List<MediaEntity>> recentlyAddedAlbums(Ref ref, {int limit = 20}) async {
  _followCollection(ref);
  final musicService = ref.watch(musicServiceProvider);
  return musicService.getAlbums(
    limit: limit,
    sortBy: SortField.dateAdded,
    descending: true,
  );
}

@riverpod
Future<List<MediaEntity>> genreList(Ref ref, {int limit = 20}) async {
  _followCollection(ref);
  final musicService = ref.watch(musicServiceProvider);
  // Home shows genres as words. The count and composite cover `enrich`
  // would add cost a request per genre on Plex and Jellyfin.
  return musicService.getGenres(limit: limit, enrich: false);
}

@riverpod
Future<List<MediaEntity>> favoriteArtists(Ref ref, {int limit = 20}) async {
  final musicService = ref.watch(musicServiceProvider);
  // The bubble row draws a cover and a name, never an album count: the
  // per-artist count `enrich` adds would be one request per artist on Plex.
  return musicService.getArtists(
    limit: limit,
    sortBy: SortField.name,
    isFavorite: true,
    enrich: false,
  );
}

@riverpod
Future<List<MediaEntity>> favoriteAlbums(Ref ref, {int limit = 8}) async {
  final musicService = ref.watch(musicServiceProvider);
  // Server-side order doesn't matter here: the widget sorts by the
  // client-side favorites repository timestamp before applying the
  // user's manual drag order.
  return musicService.getAlbums(limit: limit, isFavorite: true);
}

/// The most played songs, only those with a play count: a track the server
/// marks played with no count (Jellyfin's "mark played"), or one a listening
/// room's host sent with none, is not "most played", and its row has nothing to
/// show for its rank. The section hides when none is left.
@riverpod
Future<List<MediaEntity>> mostPlayedSongs(Ref ref, {int limit = 20}) async {
  _followCollection(ref);
  final musicService = ref.watch(musicServiceProvider);
  final songs = await musicService.getSongs(
    limit: limit,
    sortBy: SortField.playCount,
    descending: true,
    played: PlayedFilter.played,
  );
  return [
    for (final s in songs)
      if ((s.playCount ?? 0) > 0) s,
  ];
}

/// From all there is, also where the Library is only what was chosen: what was
/// played is the user's whatever they keep in it.
@riverpod
Future<List<MediaEntity>> recentlyPlayedSongs(Ref ref, {int limit = 20}) async {
  final catalogue = ref.watch(catalogueServiceProvider);
  return catalogue.getSongs(
    limit: limit,
    sortBy: SortField.lastPlayed,
    descending: true,
    played: PlayedFilter.played,
  );
}
