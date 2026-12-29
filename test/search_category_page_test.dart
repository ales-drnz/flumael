// "See all" under a search is the kind's own list, filtered and paged:
// `search()` answers ten of each and no more.

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/views/search/search_category_page.dart';
import 'package:flutter_test/flutter_test.dart';

class _Lists extends NullMusicService {
  final calls = <String>[];

  List<MediaEntity> _page(String kind, int start, int limit, String? q) {
    calls.add('$kind $start $limit $q');
    return [
      for (var i = start; i < start + limit && i < 120; i++)
        MediaEntity(id: '$kind$i', name: '$q $i', type: MediaItemType.song),
    ];
  }

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async => _page('songs', startIndex, limit, searchTerm);

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async => _page('albums', startIndex, limit, searchTerm);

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
  }) async => _page('artists', startIndex, limit, searchTerm);

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) async => _page('playlists', startIndex, limit, searchTerm);

  @override
  Future<SearchResults> search(String query) async {
    calls.add('search $query');
    return SearchResults.empty;
  }
}

void main() {
  for (final kind in ['songs', 'albums', 'artists', 'playlists']) {
    test('$kind: the list method, with the query, page after page', () async {
      final service = _Lists();
      final first = await searchCategoryPage(service, kind, 'rain', 0);
      final second = await searchCategoryPage(service, kind, 'rain', 50);
      expect(first, hasLength(50));
      expect(second, hasLength(50));
      expect(first.first.id, '${kind}0');
      expect(second.first.id, '${kind}50');
      expect(service.calls, ['$kind 0 50 rain', '$kind 50 50 rain']);
    });
  }

  test('an unknown kind asks nothing', () async {
    final service = _Lists();
    expect(await searchCategoryPage(service, 'genres', 'x', 0), isEmpty);
    expect(service.calls, isEmpty);
  });
}
