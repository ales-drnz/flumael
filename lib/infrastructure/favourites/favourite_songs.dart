import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';

/// The favourite songs as a playlist: it stands first among the others, and no
/// server knows its id.
const String favouriteSongsId = '@favourites';

MediaEntity favouriteSongsPlaylist(String name) =>
    MediaEntity(id: favouriteSongsId, name: name, type: MediaItemType.playlist);

extension FavouriteSongs on MediaEntity {
  bool get isFavouriteSongs => id == favouriteSongsId;
}

/// All that [page] answers, some at a time. A server that repeats a page
/// ends it.
Future<List<MediaEntity>> readWhole(
  Future<List<MediaEntity>> Function(int start, int limit) page,
) async {
  const limit = 200;
  final all = <String, MediaEntity>{};
  for (var start = 0; ; start += limit) {
    final before = all.length;
    final some = await page(start, limit);
    for (final e in some) {
      all.putIfAbsent(e.id, () => e);
    }
    if (some.length < limit || all.length == before) {
      return [...all.values];
    }
  }
}

/// The favourite songs of [service], what came last into it first.
Future<List<MediaEntity>> readFavouriteSongs(MusicService service) => readWhole(
  (start, limit) => service.getSongs(
    startIndex: start,
    limit: limit,
    sortBy: SortField.dateAdded,
    descending: true,
    isFavorite: true,
  ),
);
