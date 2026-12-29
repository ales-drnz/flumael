import 'dart:math' as math;

import 'package:flumael/infrastructure/collection/collection_store.dart';
import 'package:flumael/infrastructure/domain/forwarding_music_service.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/composite_tag_codec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/random_seeds.dart';

/// The Library when it shows only what was chosen: its lists come from
/// [CollectionStore], with no request, and all else is the server's.
///
/// One item asked for by id is the server's whole: an album that is not in
/// opens and plays all the same. So are the playlists, the favourites, which
/// the user chose too, and [search], which is the whole catalogue's. Roles
/// (`LiveLibrary`, `IndexedLibrary`) are [whole]'s: ask it, never this.
class CollectionLibrary extends ForwardingMusicService
    implements LetteredLibrary {
  CollectionLibrary(super.whole, this._store);

  final CollectionStore _store;
  final RandomSeeds _seeds = RandomSeeds();

  @override
  late final ServiceCapabilities capabilities = _capabilities(
    whole.capabilities,
  );

  static ServiceCapabilities _capabilities(ServiceCapabilities c) =>
      ServiceCapabilities(
        readOnly: c.readOnly,
        favourites: c.favourites,
        playlistEdit: c.playlistEdit,
        playlistReorder: c.playlistReorder,
        playlistDuplicates: c.playlistDuplicates,
        radio: c.radio,
        serverTranscode: c.serverTranscode,
        preScaledArtwork: c.preScaledArtwork,
        indexed: c.indexed,
        downloads: c.downloads,
        loudnessOnItemOnly: c.loudnessOnItemOnly,
        sorts: {
          ...?c.sorts,
          SortScope.albums: SortField.values.toSet(),
          SortScope.artists: SortField.values.toSet()..remove(SortField.year),
          SortScope.songs: SortField.values.toSet(),
          SortScope.genreAlbums: SortField.values.toSet(),
          SortScope.genreTracks: SortField.values.toSet(),
        },
      );

  Future<List<MediaEntity>> _page(
    MediaItemType kind, {
    required int startIndex,
    required int limit,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    PlayedFilter played = PlayedFilter.any,
    Set<String>? only,
    String of = '',
  }) => _store.page(
    kind,
    startIndex: startIndex,
    limit: limit,
    searchTerm: searchTerm,
    sortBy: sortBy,
    descending: descending,
    plays: played,
    only: only,
    seed: sortBy == SortField.random
        ? _seeds.seedFor('$kind $searchTerm $played $of', startIndex)
        : 0,
  );

  @override
  Future<LibraryCounts> getCounts() => _store.counts();

  @override
  Future<int> getAlbumsCount() async => (await getCounts()).albums;

  @override
  Future<int> getArtistsCount() async => (await getCounts()).artists;

  @override
  Future<int> getSongsCount() async => (await getCounts()).songs;

  @override
  Future<int> getGenresCount() async => (await _genres()).length;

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
      ? whole.getAlbums(
          startIndex: startIndex,
          limit: limit,
          searchTerm: searchTerm,
          sortBy: sortBy,
          descending: descending,
          isFavorite: true,
          played: played,
        )
      : _page(
          MediaItemType.album,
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
      ? whole.getArtists(
          startIndex: startIndex,
          limit: limit,
          searchTerm: searchTerm,
          sortBy: sortBy,
          descending: descending,
          isFavorite: true,
          played: played,
          enrich: enrich,
        )
      : _page(
          MediaItemType.artist,
          startIndex: startIndex,
          limit: limit,
          searchTerm: searchTerm,
          sortBy: sortBy,
          descending: descending,
          played: played,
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
      ? whole.getSongs(
          startIndex: startIndex,
          limit: limit,
          searchTerm: searchTerm,
          sortBy: sortBy,
          descending: descending,
          isFavorite: true,
          played: played,
        )
      : _page(
          MediaItemType.song,
          startIndex: startIndex,
          limit: limit,
          searchTerm: searchTerm,
          sortBy: sortBy,
          descending: descending,
          played: played,
        );

  @override
  Future<List<LetterRun>> songLetters() async =>
      letterRuns([for (final n in await _store.songNames()) (n, 1)]);

  // Genres: the server's, by the names the Library's own music has.

  Future<List<MediaEntity>>? _serverGenres;

  Future<List<MediaEntity>> _allGenres() => _serverGenres ??=
      RequestScope.detached<Future<List<MediaEntity>>>(() async {
        try {
          const page = 500;
          final all = <MediaEntity>[];
          while (true) {
            final some = await whole.getGenres(
              startIndex: all.length,
              limit: page,
              enrich: false,
            );
            all.addAll(some);
            if (some.length < page) return all;
          }
        } catch (_) {
          // Asked again the next time; whoever waits hears of it.
          _serverGenres = null;
          rethrow;
        }
      });

  Future<List<(MediaEntity, Set<String> albums, Set<String> songs)>>
  _genres() async {
    final mine = await _store.genres();
    if (mine.isEmpty) return const [];
    final byName = {for (final e in mine.entries) e.key.toLowerCase(): e.value};
    return [
      for (final g in await _allGenres())
        if (byName[g.name.toLowerCase()] case final of?)
          (g, of.albums, of.songs),
    ];
  }

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) async {
    final term = searchTerm?.toLowerCase() ?? '';
    return [
      for (final (g, albums, _)
          in (await _genres())
              .where((e) => e.$1.name.toLowerCase().contains(term))
              .skip(startIndex)
              .take(limit))
        enrich
            ? g.copyWith(
                childCount: albums.length,
                imageTag: albums.isEmpty
                    ? g.imageTag
                    : CompositeTagCodec.build(
                        g.id,
                        (albums.toList()..sort()).take(4).toList(),
                      ),
              )
            : g,
    ];
  }

  Future<Set<String>?> _ofGenre(String id, {required bool albums}) async {
    for (final (g, a, s) in await _genres()) {
      if (g.id == id) return albums ? a : s;
    }
    return null;
  }

  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async => _page(
    MediaItemType.album,
    startIndex: startIndex,
    limit: limit,
    sortBy: sortBy,
    descending: descending,
    only: await _ofGenre(genreId, albums: true) ?? const {},
    of: genreId,
  );

  @override
  Future<List<MediaEntity>> getGenreTracks(
    String genreId, {
    int startIndex = 0,
    int limit = 100,
    SortField? sortBy,
    bool descending = false,
  }) async => _page(
    MediaItemType.song,
    startIndex: startIndex,
    limit: math.max(0, limit),
    sortBy: sortBy,
    descending: descending,
    only: await _ofGenre(genreId, albums: false) ?? const {},
    of: genreId,
  );

  /// Its own music, whatever else the server would answer with.
  @override
  Future<SearchResults> search(String query) async {
    Future<List<MediaEntity>> of(MediaItemType kind) =>
        _page(kind, startIndex: 0, limit: _searched, searchTerm: query);
    return SearchResults(
      songs: await of(MediaItemType.song),
      albums: await of(MediaItemType.album),
      artists: await of(MediaItemType.artist),
    );
  }

  static const int _searched = 20;
}
