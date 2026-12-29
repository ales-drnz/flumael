import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/keep_alive_for.dart';
import 'package:flumael/shared/providers/live_library_updates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The favourite songs as they were last read. What was changed here since is
/// laid over them by who shows them ([applyFavoriteOverlay]).
final favouriteSongsProvider = FutureProvider.autoDispose<List<MediaEntity>>((
  ref,
) {
  keepAliveFor(ref, const Duration(minutes: 5));
  // One made or taken away on another device.
  ref.listen(libraryLiveChangesProvider, (_, event) {
    if (event != null && event.change.favourites.isNotEmpty) {
      ref.invalidateSelf();
    }
  });
  return readFavouriteSongs(ref.watch(musicServiceProvider));
});

/// The favourite songs to play, download or add somewhere: the last added
/// first, less what was taken away here since they were read.
Future<List<MediaEntity>> favouriteSongsNow(ProviderContainer container) async {
  // Listened to while it is read, or it would be disposed of.
  final reading = container.listen(favouriteSongsProvider.future, (_, _) {});
  try {
    final read = await reading.read();
    final repo = container.read(favoritesRepositoryProvider);
    final ids = {for (final t in read) t.id};
    return latestFavoritesFirst(repo, [
      for (final t in read)
        if (repo.effectiveFavorite(t.id, serverIsFavorite: true)) t,
      for (final t in repo.entities.values)
        if (t.type == MediaItemType.song && !ids.contains(t.id)) t,
    ]);
  } finally {
    reading.close();
  }
}
