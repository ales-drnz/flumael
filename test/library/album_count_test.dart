import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/widgets/detail/detail_words.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart'
    as isp;

// An artist's or genre's header counts all its albums, not the pages loaded so
// far: not "50 albums" for an artist with 120, nor "0 albums" while the first
// page is on its way.
void main() {
  const artist = MediaEntity(
    id: 'a',
    name: 'Artist',
    type: MediaItemType.artist,
  );
  List<MediaEntity> albums(int n) => [
    for (var i = 0; i < n; i++)
      MediaEntity(id: '$i', name: 'Album $i', type: MediaItemType.album),
  ];
  isp.PagingState<int, MediaEntity> loaded(int n) =>
      isp.PagingState(keys: const [0], pages: [albums(n)]);

  test('blank while the first page loads, never "0 albums"', () {
    expect(albumCountFor(artist, isp.PagingState(), lastPage: false), isNull);
  });

  test("the server's total wins over the pages loaded", () {
    final c = albumCountFor(
      artist.copyWith(childCount: 120),
      loaded(50),
      lastPage: false,
    );
    expect(c, 120);
    // Before the first page, too.
    expect(
      albumCountFor(
        artist.copyWith(childCount: 120),
        isp.PagingState(),
        lastPage: false,
      ),
      120,
    );
  });

  test('without a total, blank until the last page is in', () {
    expect(albumCountFor(artist, loaded(50), lastPage: false), isNull);
    expect(albumCountFor(artist, loaded(73), lastPage: true), 73);
  });

  test('a failure with nothing loaded leaves the line blank', () {
    final c = albumCountFor(
      artist,
      isp.PagingState(error: Exception('x')),
      lastPage: false,
    );
    expect(c, isNull);
  });
}
