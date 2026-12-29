import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/providers/library_cache.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

List<MediaEntity> _list(String id) => [
  MediaEntity(id: id, name: id, type: MediaItemType.song),
];

void main() {
  test('detail-page entries are bounded, most recent kept', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final cache = c.read(libraryScreenCacheProvider);

    cache.set('albums', _list('grid'));
    for (var i = 0; i < 40; i++) {
      cache.set('album_tracks_$i', _list('t$i'));
    }

    final keys = cache.keys;
    final perItem = keys.where((k) => k.startsWith('album_tracks_')).toList();
    // The number of detail pages kept is bounded.
    expect(perItem, hasLength(libraryScreenCachePerItemLimit));
    expect(perItem.last, 'album_tracks_39');
    expect(cache.get('album_tracks_0'), isNull);
    // A list screen's own key is never evicted by detail pages.
    expect(cache.get('albums'), isNotNull);
  });

  test('re-setting an entry makes it recent again', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final cache = c.read(libraryScreenCacheProvider);

    for (var i = 0; i < libraryScreenCachePerItemLimit; i++) {
      cache.set('genre_albums_$i', _list('g$i'));
    }
    cache.set('genre_albums_0', _list('g0'));
    cache.set('genre_albums_new', _list('n'));

    expect(cache.get('genre_albums_0'), isNotNull);
    expect(cache.get('genre_albums_1'), isNull);
  });

  test('an updated track keeps its playlist entry, and invalidate empties', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final cache = c.read(libraryScreenCacheProvider);
    cache.set('playlist_tracks_p', const [
      MediaEntity(
        id: 't1',
        name: 'One',
        type: MediaItemType.song,
        playlistItemId: 'e1',
      ),
    ]);
    // A favourite toggled from anywhere hands in the bare track.
    cache.updateEntity(
      const MediaEntity(
        id: 't1',
        name: 'One',
        type: MediaItemType.song,
        isFavorite: true,
      ),
    );
    final row = cache.get('playlist_tracks_p')!.single;
    expect(row.isFavorite, isTrue);
    expect(row.playlistItemId, 'e1');

    c.invalidate(libraryScreenCacheProvider);
    expect(c.read(libraryScreenCacheProvider).get('playlist_tracks_p'), isNull);
  });
}
