// The addressable Library and its filters, and the artist page's
// popular tracks: what a link opens, which filter each tab offers
// on which backend, and how a list is ordered on the device.
import 'dart:io';

import 'package:drift/native.dart' as native;
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/local/local_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/navigation/router.dart';
import 'package:flumael/shared/widgets/detail/detail_words.dart';
import 'package:flumael/views/library/library_screen.dart';
import 'package:flumael/views/library/providers/library_filters.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flumael/views/library/utils/library_downloaded_source.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A server library that can do what Plex and Jellyfin do.
class _Remote extends NullMusicService {
  @override
  ServiceCapabilities get capabilities => const ServiceCapabilities();
}

/// A room host's library: no favourites, no downloads.
class _HostLibrary extends NullMusicService {
  @override
  ServiceCapabilities get capabilities => const ServiceCapabilities(
    readOnly: true,
    favourites: false,
    downloads: false,
  );
}

MediaEntity _song(String name, {int? plays, int? year}) => MediaEntity(
  id: name,
  name: name,
  type: MediaItemType.song,
  playCount: plays,
  productionYear: year,
);

void main() {
  group('old Library links', () {
    String? to(String location) => libraryRedirectFor(Uri.parse(location));

    test('a standalone list opens the Library on its tab', () {
      expect(to('/library/albums'), '/library?tab=albums');
      expect(to('/library/songs'), '/library?tab=songs');
      expect(
        to('/library/albums?sort=dateAdded&order=desc'),
        '/library?tab=albums&sort=dateAdded&order=desc',
      );
    });

    test('a favourites page opens its tab with the filter on, the songs their '
        'playlist', () {
      expect(to('/library/favorites'), '/library?tab=albums&filter=favorites');
      expect(
        to('/library/favorites/songs'),
        '/library/playlists/detail/@favourites',
      );
    });

    test('detail pages and the Library itself are left alone', () {
      expect(to('/library/albums/detail/al3'), isNull);
      expect(to('/library'), isNull);
      expect(to('/library?tab=songs'), isNull);
    });

    test('a link survives the round trip', () {
      const link = LibraryLink(
        tab: 'songs',
        sort: 'mostPlayed',
        order: 'desc',
        filter: 'unplayed',
      );
      expect(
        LibraryLink.fromQuery(Uri.parse(link.location).queryParameters),
        link,
      );
    });
  });

  group('filters per tab', () {
    late LocalMusicDatabase db;
    late LocalMusicService local;
    late Directory tmp;

    setUp(() {
      db = LocalMusicDatabase.forTesting(native.NativeDatabase.memory());
      tmp = Directory.systemTemp.createTempSync('flumael_filters_');
      local = LocalMusicService(
        db: db,
        serverId: 'local-test',
        serverName: 'Test',
        rootPath: tmp.path,
        indexingNotifier: LocalIndexingNotifier(),
      );
    });

    tearDown(() async {
      await db.close();
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });

    test(
      'unplayed on every backend (the indexed ones narrow by play count)',
      () {
        final remote = _Remote();
        expect(
          LibrarySortCategory.albums.filtersFor(remote),
          contains(LibraryFilter.unplayed),
        );
        // The Drift services honour `played` for albums and artists
        // (db_music_service_test pins the query).
        expect(
          LibrarySortCategory.albums.filtersFor(local),
          contains(LibraryFilter.unplayed),
        );
        expect(
          LibrarySortCategory.artists.filtersFor(local),
          contains(LibraryFilter.unplayed),
        );
        // The favourite songs are a playlist, and the files of this device are
        // not downloaded.
        expect(LibrarySortCategory.songs.filtersFor(local), [
          LibraryFilter.unplayed,
        ]);
      },
    );

    test('downloads only where there is a download of its own', () {
      final remote = _Remote();
      expect(
        LibrarySortCategory.artists.filtersFor(remote),
        isNot(contains(LibraryFilter.downloaded)),
      );
      expect(LibrarySortCategory.playlists.filtersFor(remote), [
        LibraryFilter.favorites,
      ]);
      expect(LibrarySortCategory.genres.filtersFor(remote), isEmpty);
    });

    test('a library without favourites or downloads offers neither', () {
      // Read off the capabilities, not the service's type.
      final host = _HostLibrary();
      expect(LibrarySortCategory.albums.filtersFor(host), [
        LibraryFilter.unplayed,
      ]);
      expect(LibrarySortCategory.songs.filtersFor(host), [
        LibraryFilter.unplayed,
      ]);
      expect(LibrarySortCategory.playlists.filtersFor(host), isEmpty);
    });
  });

  test('filters toggle and combine; a link sets exactly its own', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final p = libraryFiltersProvider(LibrarySortCategory.artists);
    container.read(p.notifier).toggle(LibraryFilter.favorites);
    container.read(p.notifier).toggle(LibraryFilter.unplayed);
    expect(container.read(p), {
      LibraryFilter.favorites,
      LibraryFilter.unplayed,
    });
    container.read(p.notifier).toggle(LibraryFilter.favorites);
    expect(container.read(p), {LibraryFilter.unplayed});
    // Each tab has its own.
    expect(
      container.read(libraryFiltersProvider(LibrarySortCategory.albums)),
      isEmpty,
    );
    expect(
      filteredCacheKey('songs', {LibraryFilter.unplayed}),
      isNot(filteredCacheKey('songs', const {})),
    );
  });

  group('ordered on the device', () {
    LibrarySortSettings sort(LibrarySortBy by, [bool desc = false]) =>
        LibrarySortSettings(
          sortBy: by,
          sortOrder: desc
              ? LibrarySortOrder.descending
              : LibrarySortOrder.ascending,
          viewMode: LibraryViewMode.list,
        );

    test('by name, year and play count, either way', () {
      final items = [
        _song('b', plays: 3, year: 2001),
        _song('a', plays: 9, year: 1999),
        _song('c', year: 2010),
      ];
      expect(orderLocally(items, sort(LibrarySortBy.name)).map((e) => e.id), [
        'a',
        'b',
        'c',
      ]);
      expect(
        orderLocally(items, sort(LibrarySortBy.year, true)).map((e) => e.id),
        ['c', 'b', 'a'],
      );
      expect(
        orderLocally(
          items,
          sort(LibrarySortBy.mostPlayed, true),
        ).map((e) => e.id),
        ['a', 'b', 'c'],
      );
    });

    test('"date added" keeps the order they were downloaded in', () {
      final items = [_song('z'), _song('a'), _song('m')];
      expect(
        orderLocally(items, sort(LibrarySortBy.dateAdded)).map((e) => e.id),
        ['z', 'a', 'm'],
      );
    });
  });

  test('popular tracks: played ones only, most played first, five', () {
    final tracks = [
      _song('never'),
      _song('once', plays: 1),
      _song('often', plays: 40),
      for (var i = 0; i < 6; i++) _song('mid$i', plays: 10 + i),
    ];
    final popular = popularTracks(tracks);
    expect(popular.first.id, 'often');
    expect(popular, hasLength(5));
    expect(popular.map((e) => e.id), isNot(contains('never')));
    expect(popularTracks([_song('a'), _song('b', plays: 0)]), isEmpty);
  });
}
