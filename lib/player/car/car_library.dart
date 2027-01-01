import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/favourites/favourites_place.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/mix_art.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/outside_player.dart';
import 'package:flumael/player/audio/services/system_words.dart';
import 'package:flumael/player/car/car_covers.dart';
import 'package:flumael/player/car/car_id.dart';
import 'package:flumael/player/car/car_search.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/providers/play_event_providers.dart';
import 'package:flumael/shared/providers/entity_optimistic_state.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/favourite_songs_provider.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How a car draws an item.
enum CarStyle {
  row,

  /// A large cover beside others. CarPlay cannot open one, so it has a row.
  cover,

  /// A large cover that plays in CarPlay, and opens in Android Auto.
  grid,
}

/// A row, or a cover, in a list of the car.
@immutable
class CarItem {
  const CarItem({
    required this.id,
    required this.title,
    this.subtitle,
    this.art,
    this.icon,
    this.section,
    this.style = CarStyle.row,
  });

  final CarId id;
  final String title;
  final String? subtitle;
  final ArtworkRef? art;

  /// What stands where there is no cover (`contract.md` has the names).
  final String? icon;
  final String? section;
  final CarStyle style;
}

/// What a list answers: its [items], or in their place why there are none.
/// [error] is for what went wrong, [empty] for a list with nothing in it.
@immutable
class CarAnswer {
  const CarAnswer(this.items, {this.error, this.empty});

  final List<CarItem> items;
  final String? error;
  final String? empty;
}

/// Songs in their order, and what the player says they came from.
typedef _Songs = ({List<MediaEntity> tracks, QueueSource? from});

/// What to play, from [at] on; `list` is the car's own list it is, if any.
typedef _Pick = ({
  List<MediaEntity> tracks,
  int at,
  QueueSource? from,
  CarId? list,
});

/// Something with a name; `list` where its kind does not say which it opens.
typedef _Found = ({MediaEntity entity, CarId? list});

/// What can be chosen in the car, and what a choice starts: the user's own
/// library, never a room host's.
///
/// It says nothing of its own accord and draws nothing: `CarChannel` speaks
/// with the platforms, which have no list of their own.
class CarLibrary {
  CarLibrary(this._ref, this._controller, {required this.onProblem});

  /// The most rows in a list, whatever is asked for.
  static const most = 100;

  static const _recent = 20;

  /// How long a server is waited for. With what is read of this device after
  /// it, a list answers in about eight seconds.
  @visibleForTesting
  static Duration patience = const Duration(seconds: 6);

  /// The mixes are here already: what was played last does not hold them back.
  @visibleForTesting
  static Duration shortPatience = const Duration(seconds: 3);

  final Ref _ref;
  final PlayerController _controller;

  /// Told why something did not play.
  final void Function(String text) onProblem;

  late final _container = _ref.container;
  late final outside = OutsidePlayer(_ref);
  late final _covers = CarCovers(_container);

  /// Until another server is in use: one removed may be added again.
  final _removed = <String>{};

  /// The lists being read, each with what gives it up.
  final _reading = <(CarId, int), (Future<CarAnswer>, RequestScope)>{};

  /// The songs of the lists opened last, so that Play asks for nothing again.
  final _opened = <CarId, _Songs>{};
  static const _openedMost = 6;
  static const _openedSongs = 5000;

  /// The names of what was listed, for the player to say where a queue is from.
  final _listed = <CarId, MediaEntity>{};
  static const _listedMost = 500;

  /// The lists asked for lately, which may still be shown.
  final _shown = <CarId>{};
  static const _shownMost = 30;
  Set<CarId> get shown => {..._shown};

  /// The tabs as they were last answered.
  List<CarId> _tabs = const [];

  /// Whether the tabs are others than the car was told.
  Future<bool> tabsMoved() async {
    if (!_shown.contains(CarId.root)) return false;
    final before = _tabs;
    await children('${CarId.root}');
    return !listEquals(before, _tabs);
  }

  bool isFavourites(CarId id) => id.of == favouriteSongsId;

  /// The list last started here, and what the player was told of it.
  (CarId, QueueSource?)? _started;

  AppLocalizations get _words => systemWords(_ref);

  DownloadService get _downloads =>
      _container.read(downloadServiceProvider.notifier);

  /// Null without a server, or while it is being removed.
  String? get _server {
    final own = _container.read(ownServerIdProvider);
    return _removed.contains(own) ? null : own;
  }

  /// What the Library shows, as the app does: of the user's own server also
  /// where a room host's is browsed.
  MusicService get _library =>
      _container.read(collectionLibraryProvider) ??
      _container.read(favouritingServiceProvider);

  void dispose() {
    for (final (_, scope) in _reading.values) {
      scope.cancel();
    }
  }

  /// Lets go of what is of the server [id], which is being removed. Without
  /// one, of all: another server came into use.
  void forget([String? id]) {
    if (id == null) {
      _removed.clear();
    } else {
      _removed.add(id);
      _covers.forget(id);
    }
    bool of(CarId list) => id == null || list.server == id;
    _giveUp(of);
    _shown.removeWhere((list) => list != CarId.root && of(list));
    _opened.removeWhere((list, _) => of(list));
    _listed.removeWhere((list, _) => of(list));
    if (_started case (final list, _) when of(list)) _started = null;
  }

  /// Stops the lists being read that [which] picks: asked for again, they are
  /// read anew.
  void _giveUp(bool Function(CarId list) which) =>
      _reading.removeWhere((key, reading) {
        if (!which(key.$1)) return false;
        reading.$2.cancel();
        return true;
      });

  Future<Uint8List?> cover(Object? key, Object? size) =>
      _covers.read(key, size);

  /// The key [item]'s cover is asked for with.
  String? artKeyOf(CarItem item) => _covers.keyOf(item.art);

  // ── Lists ─────────────────────────────────────────────────────────────

  /// The list [raw], [limit] rows of it at most. Never throws, and never takes
  /// much longer than [patience].
  Future<CarAnswer> children(Object? raw, {int limit = most}) async {
    final id = CarId.parse(raw);
    if (id == null || id.song != null) return const CarAnswer([]);
    _shown
      ..remove(id)
      ..add(id);
    if (_shown.length > _shownMost) _shown.remove(_shown.first);
    if (outside.inRoom) return CarAnswer(const [], error: _words.carInRoom);
    final server = _server;
    if (server == null) {
      return CarAnswer(const [], error: _words.carNoServer);
    }
    // Of a server that was in use before.
    if (id != CarId.root && id.server != server) return const CarAnswer([]);

    final key = (id, limit.clamp(1, most));
    if (_reading[key] case (final answer, _)?) return answer;
    // The tabs are read together. Of what is opened from them, only the last
    // is waited for.
    if (id != CarId.root && !id.list.tab) {
      _giveUp((list) => list != CarId.root && !list.list.tab);
    }
    final scope = RequestScope();
    final answer = _answer(id, server, key.$2, scope);
    _reading[key] = (answer, scope);
    return answer.whenComplete(() {
      if (identical(_reading[key]?.$2, scope)) _reading.remove(key);
    });
  }

  Future<CarAnswer> _answer(
    CarId id,
    String server,
    int limit,
    RequestScope scope,
  ) async {
    try {
      final answer = await scope
          .run(() => _read(id, server, limit))
          .timeout(patience + shortPatience);
      if (!_ref.mounted) return const CarAnswer([]);
      if (id == CarId.root) _tabs = [for (final tab in answer.items) tab.id];
      // Another server came into use, or a room was entered, meanwhile.
      if (outside.inRoom) return CarAnswer(const [], error: _words.carInRoom);
      return _server == server ? answer : const CarAnswer([]);
    } catch (e, s) {
      scope.cancel();
      if (!_ref.mounted) return const CarAnswer([]);
      return CarAnswer(const [], error: _why(e, s, 'reading a list'));
    }
  }

  Future<CarAnswer> _read(CarId id, String server, int limit) async {
    final away = await _away();
    CarId list(CarList list, [String of = '']) =>
        CarId(list, server: server, of: of);
    return switch (id.list) {
      CarList.root => _root(list, away: away),
      CarList.forYou => _forYou(list, limit, away: away),
      CarList.playlists => _playlists(limit, server, away: away),
      CarList.library => CarAnswer([
        CarItem(
          id: list(CarList.albums),
          title: _words.commonAlbums,
          icon: 'albums',
        ),
        if (!away)
          CarItem(
            id: list(CarList.artists),
            title: _words.commonArtists,
            icon: 'artists',
          ),
      ]),
      CarList.albums => _albums(limit, server, away: away),
      CarList.artists =>
        away
            ? CarAnswer(const [], error: _words.carOffline)
            : CarAnswer(
                await _collection(limit, server, SortScope.artists),
                empty: _words.libraryNoArtistsFound,
              ),
      CarList.artist => _artist(id, limit, away: away),
      CarList.downloads => _downloaded(list, limit),
      CarList.recent ||
      CarList.savedSongs ||
      CarList.mix ||
      CarList.playlist ||
      CarList.album ||
      CarList.saved => _songList(id, limit, away: away),
    };
  }

  /// Only what there is something in, and quickly: no server is asked.
  Future<CarAnswer> _root(
    CarId Function(CarList list) of, {
    required bool away,
  }) async {
    final words = _words;
    final saved = await _savedLists();
    final songs = _downloads.downloadedTracksSync().isNotEmpty;
    CarItem tab(CarList list, String title) =>
        CarItem(id: of(list), title: title, icon: list.name);
    final items = [
      if (await _hasForYou(away: away)) tab(CarList.forYou, words.commonForYou),
      if (!away || saved.any(_isPlaylist))
        tab(CarList.playlists, words.commonPlaylists),
      if (!away || saved.any(_isAlbum)) tab(CarList.library, words.navLibrary),
      if (songs) tab(CarList.downloads, words.navDownloads),
    ];
    return CarAnswer(items, error: items.isEmpty ? words.carOffline : null);
  }

  Future<bool> _hasForYou({required bool away}) async {
    final mixes = await _mixes(away: away);
    if (mixes.isNotEmpty) return true;
    return away
        ? (await _recentHere()).isNotEmpty
        : await _container.read(playEventStoreProvider).countEvents() > 0;
  }

  Future<List<ForYouMixResult>> _mixes({required bool away}) async {
    final mixes = (await outside.feed())?.mixes ?? const [];
    if (!away) return mixes;
    await _downloadsRead();
    return [
      for (final mix in mixes)
        if (_here(mix.tracks).isNotEmpty) mix,
    ];
  }

  Future<CarAnswer> _forYou(
    CarId Function(CarList list, [String of]) of,
    int limit, {
    required bool away,
  }) async {
    final server = of(CarList.mix, '-').server;
    final (all, recent) = await (
      _mixes(away: away),
      _songs(of(CarList.recent), away: away),
    ).wait;
    _keep(of(CarList.recent), recent);
    final mixes = all.take(limit).toList();
    final covers = stageCoverIds(mixes);
    return CarAnswer([
      for (final (i, mix) in mixes.indexed)
        CarItem(
          id: of(CarList.mix, mix.id),
          title: mix.title,
          subtitle: mix.artists.take(3).join(', '),
          art: switch (covers[i]) {
            final id? => ArtworkRef(serverId: server, itemId: id),
            null => null,
          },
          style: CarStyle.grid,
        ),
      for (final (place, song)
          in recent.tracks.take(limit - mixes.length).indexed)
        _song(
          of(CarList.recent),
          song,
          place,
          section: _words.menuSortRecentlyPlayed,
        ),
    ], empty: _words.profileEmptyTitle);
  }

  Future<CarAnswer> _playlists(
    int limit,
    String server, {
    required bool away,
  }) async {
    final library = _library;
    return _orSaved(
      away: away,
      () async {
        final all = await _ask(() => library.getPlaylists(limit: limit));
        return CarAnswer(
          _items([
            if (library.capabilities.favourites)
              favouriteSongsPlaylist(_words.favouriteSongs),
            ..._pins(MediaItemType.playlist),
            ..._asHere(all),
          ], server).take(limit).toList(),
          empty: _words.commonNoPlaylistsFound,
        );
      },
      () async => _items([
        for (final s in await _savedLists())
          if (_isPlaylist(s))
            s.album.isFavouriteSongs
                ? favouriteSongsPlaylist(_words.favouriteSongs)
                : s.album,
      ], server).take(limit).toList(),
    );
  }

  Future<CarAnswer> _albums(int limit, String server, {required bool away}) =>
      _orSaved(
        away: away,
        () async => CarAnswer(
          await _collection(
            limit,
            server,
            SortScope.albums,
            pinned: _pins(MediaItemType.album),
          ),
          empty: _words.libraryNoAlbumsFound,
        ),
        () async => _items([
          for (final s in await _savedLists())
            if (_isAlbum(s)) s.album,
        ], server).take(limit).toList(),
      );

  /// Albums or artists. A library that fits is shown whole, by letter. One that
  /// does not is never read whole: a car has no keyboard and shows a few rows
  /// at a time, the letters would be one page more than a car allows under an
  /// artist's album, and a server's search finds a letter anywhere in a name.
  /// There it shows what is likely to be wanted: what is pinned, the
  /// favourites, what was played and what was added last. The rest is in the
  /// app.
  Future<List<CarItem>> _collection(
    int limit,
    String server,
    SortScope scope, {
    List<MediaEntity> pinned = const [],
  }) async {
    final can = _library.capabilities;
    final page = scope == SortScope.artists ? _artistsPage : _library.getAlbums;
    final since = Stopwatch()..start();
    final first = _asHere(
      await _ask(() => page(limit: limit + 1, sortBy: SortField.name)),
    );
    if (first.length <= limit) {
      // In the order of the letters shown: a server may leave out "The".
      final named = [for (final e in first) (letterOf(e.name), e)]
        ..sort((a, b) {
          if ((a.$1 == '#') != (b.$1 == '#')) return a.$1 == '#' ? -1 : 1;
          return nameKey(a.$2.name).compareTo(nameKey(b.$2.name));
        });
      return [
        for (final (letter, e) in named) ..._items([e], server, letter),
      ];
    }
    final words = _words;
    final hearts = _container.read(favoritesRepositoryProvider);
    final shelves = await _ask(
      within: patience - since.elapsed,
      () => Future.wait([
        Future.value((words.pinned, pinned)),
        if (can.favourites)
          page(limit: limit, isFavorite: true).then(
            (all) => (
              words.commonFavorites,
              [
                for (final e in all)
                  if (hearts.effectiveFavorite(e.id, serverIsFavorite: true)) e,
              ],
            ),
          ),
        if (can.sortsBy(scope, SortField.lastPlayed))
          page(
            limit: limit,
            sortBy: SortField.lastPlayed,
            descending: true,
            played: PlayedFilter.played,
          ).then((all) => (words.menuSortRecentlyPlayed, all)),
        if (can.sortsBy(scope, SortField.dateAdded))
          page(
            limit: limit,
            sortBy: SortField.dateAdded,
            descending: true,
          ).then((all) => (words.homeRecentlyAdded, all)),
      ]),
    );
    final items = _shared([
      for (final (title, all) in shelves) _items(_asHere(all), server, title),
    ], limit);
    return items.isNotEmpty
        ? items
        : _items(first, server).take(limit).toList();
  }

  /// Without the count of their albums, a request for each on Plex.
  Future<List<MediaEntity>> _artistsPage({
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) => _library.getArtists(
    limit: limit,
    sortBy: sortBy,
    descending: descending,
    isFavorite: isFavorite,
    played: played,
    enrich: false,
  );

  /// Something of each of [shelves], [limit] in all, and nothing twice.
  static List<CarItem> _shared(List<List<CarItem>> shelves, int limit) {
    final taken = <CarId>{};
    final all = <CarItem>[];
    for (final (i, shelf) in shelves.indexed) {
      final share = ((limit - all.length) / (shelves.length - i)).ceil();
      all.addAll(shelf.where((item) => taken.add(item.id)).take(share));
    }
    return all;
  }

  Future<CarAnswer> _artist(CarId id, int limit, {required bool away}) {
    final name = _listed[id]?.name;
    bool theirs(MediaEntity album) =>
        album.artistId == id.of ||
        (name != null &&
            (album.artistNames.contains(name) ||
                album.artistId == null && album.artist == name));
    return _orSaved(
      away: away,
      () async {
        final albums = await _ask(
          () => _library.getArtistAlbums(id.of, limit: limit),
        );
        // One who is only on other people's albums has songs alone.
        if (albums.isEmpty) return _songList(id, limit, away: away);
        return CarAnswer(
          _items(_asHere(albums), id.server).take(limit).toList(),
        );
      },
      () async => _items([
        for (final s in await _savedLists())
          if (_isAlbum(s) && theirs(s.album)) s.album,
      ], id.server).take(limit).toList(),
    );
  }

  Future<CarAnswer> _downloaded(
    CarId Function(CarList list, [String of]) of,
    int limit,
  ) async {
    final words = _words;
    final saved = await _savedLists();
    final songs = _downloads.downloadedTracksSync().length;
    if (songs == 0) return CarAnswer(const [], empty: words.downloadsNoSongs);
    List<CarItem> section(String title, bool Function(MediaEntity) which) => [
      for (final s in saved)
        if (which(s.album))
          CarItem(
            id: of(CarList.saved, s.album.id),
            title: s.album.isFavouriteSongs
                ? words.favouriteSongs
                : s.album.name,
            subtitle: s.album.type == MediaItemType.album
                ? s.album.artist
                : words.songCount(_here(s.tracks).length),
            art: s.album.toArtworkRef(of(CarList.downloads).server),
            icon: s.album.isFavouriteSongs ? 'favourites' : null,
            section: title,
            style: s.album.type == MediaItemType.album
                ? CarStyle.cover
                : CarStyle.row,
          ),
    ];
    return CarAnswer([
      CarItem(
        id: of(CarList.savedSongs),
        title: words.settingsStorageOfflineSongsTitle,
        subtitle: words.songCount(songs),
        icon: 'songs',
      ),
      ..._shared([
        section(words.commonPlaylists, (e) => e.type == MediaItemType.playlist),
        section(words.commonAlbums, (e) => e.type == MediaItemType.album),
      ], limit - 1),
    ]);
  }

  Future<CarAnswer> _songList(CarId id, int limit, {required bool away}) async {
    final songs = await _songs(id, away: away);
    _keep(id, songs);
    return CarAnswer(
      [
        for (final (place, song) in songs.tracks.take(limit).indexed)
          _song(id, song, place),
      ],
      empty: id.of == favouriteSongsId
          ? _words.favouriteSongsEmpty
          : _words.libraryNoSongsFound,
    );
  }

  // ── Songs ─────────────────────────────────────────────────────────────

  /// The songs of [id], from the server or, with it out of reach, the copy on
  /// this device. Throws what a server throws.
  Future<_Songs> _songs(CarId id, {required bool away}) async {
    final library = _library;
    switch (id.list) {
      case CarList.recent:
        return (tracks: await _recentSongs(away: away), from: null);
      case CarList.mix:
        final mix = (await outside.feed())?.mixById(id.of);
        if (mix == null) return (tracks: const <MediaEntity>[], from: null);
        if (away) await _downloadsRead();
        return (
          tracks: away ? _here(mix.tracks) : mix.tracks,
          from: QueueSource.mix(id: mix.id, name: mix.title),
        );
      case CarList.savedSongs:
        await _downloadsRead();
        return (tracks: _downloads.downloadedTracksSync(), from: null);
      case CarList.saved:
        return await _copy(id.of) ??
            (tracks: const <MediaEntity>[], from: null);
      case CarList.playlist || CarList.album || CarList.artist:
        Future<_Songs?> here() =>
            id.list == CarList.artist ? _copyOfArtist(id) : _copy(id.of);
        if (away) return await here() ?? (throw const _Offline());
        try {
          final tracks = await switch (id.list) {
            _ when id.of == favouriteSongsId => _ask(
              // The app shares what is read: it is not this list's to give up.
              () => RequestScope.detached(() => favouriteSongsNow(_container)),
            ),
            CarList.playlist => _ask(() => library.getPlaylistTracks(id.of)),
            CarList.album => _ask(() => library.getAlbumTracks(id.of)),
            _ => _ask(() => library.getArtistTracks(id.of)),
          };
          return (tracks: tracks, from: _sourceOf(id, tracks));
        } catch (e) {
          if (!isNetworkFailure(e)) rethrow;
          return await here() ?? (throw e);
        }
      case CarList.root ||
          CarList.forYou ||
          CarList.playlists ||
          CarList.library ||
          CarList.downloads ||
          CarList.albums ||
          CarList.artists:
        return (tracks: const <MediaEntity>[], from: null);
    }
  }

  /// What was downloaded of the album or playlist [id]; null when nothing was.
  Future<_Songs?> _copy(String id) async {
    await _downloadsRead();
    final snapshot = await _downloads.getAlbumSnapshot(id);
    final tracks = _here(snapshot?.tracks ?? const []);
    if (snapshot == null || tracks.isEmpty) return null;
    final album = snapshot.album;
    return (
      tracks: tracks,
      // A mix saved here has no page to go back to.
      from: album.id.startsWith(DownloadService.mixSnapshotPrefix)
          ? null
          : QueueSource.of(
              album.isFavouriteSongs
                  ? favouriteSongsPlaylist(_words.favouriteSongs)
                  : album,
            ),
    );
  }

  /// The downloaded songs of an artist, album by album.
  Future<_Songs?> _copyOfArtist(CarId id) async {
    await _downloadsRead();
    final tracks = [
      for (final t in _downloads.downloadedTracksSync())
        if (t.artistId == id.of) t,
    ];
    if (tracks.isEmpty) return null;
    int order(MediaEntity a, MediaEntity b) => [
      nameKey(a.album ?? '').compareTo(nameKey(b.album ?? '')),
      (a.parentIndexNumber ?? 0).compareTo(b.parentIndexNumber ?? 0),
      (a.indexNumber ?? 0).compareTo(b.indexNumber ?? 0),
    ].firstWhere((c) => c != 0, orElse: () => 0);
    return (tracks: tracks..sort(order), from: QueueSource.of(_listed[id]));
  }

  /// What was played last, as the server knows it, and otherwise what this
  /// device remembers and has.
  Future<List<MediaEntity>> _recentSongs({required bool away}) async {
    final own = _container.read(ownMusicServiceProvider);
    if (!away &&
        own.capabilities.sortsBy(SortScope.songs, SortField.lastPlayed)) {
      try {
        return await _ask(
          () => own.getSongs(
            limit: _recent,
            sortBy: SortField.lastPlayed,
            descending: true,
            played: PlayedFilter.played,
          ),
          within: shortPatience,
        );
      } catch (e, s) {
        _report(e, s, 'reading what was played last');
      }
    }
    return _recentHere();
  }

  Future<List<MediaEntity>> _recentHere() async {
    await _downloadsRead();
    final events = await _container
        .read(playEventStoreProvider)
        .recentEvents(limit: _recent * 10);
    final ids = {for (final e in events) e.trackId};
    return [
      for (final id in ids)
        if (_downloads.isTrackDownloadedSync(id))
          ?await _downloads.savedTrack(id),
    ].take(_recent).toList();
  }

  /// What is downloaded is known at once only after it was read: asking for any
  /// song reads it.
  Future<void> _downloadsRead() => _downloads.savedTrack('');

  List<MediaEntity> _here(List<MediaEntity> tracks) => [
    for (final t in tracks)
      if (_downloads.isTrackDownloadedSync(t.id)) t,
  ];

  QueueSource? _sourceOf(CarId id, List<MediaEntity> tracks) {
    if (id.of == favouriteSongsId) {
      return QueueSource.of(favouriteSongsPlaylist(_words.favouriteSongs));
    }
    final listed = _listed[id];
    if (listed != null || id.list != CarList.album) {
      return QueueSource.of(listed);
    }
    return QueueSource.of(
      MediaEntity(
        id: id.of,
        name: tracks.firstOrNull?.album ?? '',
        type: MediaItemType.album,
      ),
    );
  }

  void _keep(CarId id, _Songs songs) {
    _opened
      ..remove(id)
      ..[id] = songs;
    int held() => _opened.values.fold(0, (n, s) => n + s.tracks.length);
    while (_opened.length > 1 &&
        (_opened.length > _openedMost || held() > _openedSongs)) {
      _opened.remove(_opened.keys.first);
    }
  }

  // ── Play ──────────────────────────────────────────────────────────────

  /// Plays [raw]: a list from its start, or from one of its songs. False when
  /// it could not, after saying why.
  Future<bool> play(Object? raw) async {
    final id = CarId.parse(raw);
    if (id == null) return false;
    final server = _serverToPlay(id);
    if (server == null) return false;
    return _start(server, (away) => _fromList(id, away: away));
  }

  /// Plays what a voice asked for. Without a name it goes on with the queue
  /// left, or starts the first mix. False as for [play].
  Future<bool> search(CarSearch wanted) async {
    final server = _serverToPlay();
    if (server == null) return false;
    if (wanted.isEmpty) {
      final ask = _controller.askToPlay();
      final queue = await outside.hasQueue();
      if (!_ref.mounted) return false;
      if (!_controller.isLastAsk(ask)) return true;
      if (_server != server || _refused) return false;
      if (queue) {
        final playing = _container.read(playbackServiceProvider).snapshot;
        if (playing.value.playing) return true;
        final begun = await outside.starts(() async {
          _controller.play();
          return true;
        });
        if (!_ref.mounted) return false;
        if (!begun && _controller.isLastAsk(ask)) {
          onProblem(_words.carNotPlayed);
          return false;
        }
        return true;
      }
      return _start(server, (away) async {
        final mix = (await _mixes(away: away)).firstOrNull;
        if (mix == null) throw _Unplayed(_words.carNotPlayed);
        return _fromList(
          CarId(CarList.mix, server: server, of: mix.id),
          away: away,
        );
      });
    }
    return _start(
      server,
      (away) => _find(wanted, server, away: away),
      // Looked for, and then its songs read.
      within: patience * 2 + shortPatience,
    );
  }

  /// The server in use, that [id] is of. Null when nothing can be played,
  /// after saying why.
  String? _serverToPlay([CarId? id]) {
    if (_refused) return null;
    final server = _server;
    if (server != null && (id == null || id.server == server)) return server;
    onProblem(server == null ? _words.carNoServer : _words.carNotPlayed);
    return null;
  }

  /// Plays what [pick] chooses, unless something else is asked for meanwhile.
  Future<bool> _start(
    String server,
    Future<_Pick> Function(bool away) pick, {
    Duration? within,
  }) async {
    final ask = _controller.askToPlay();
    // The press may have started the app: the queue left would come over it.
    await outside.hasQueue();
    if (!_ref.mounted) return false;
    final scope = RequestScope();
    try {
      final away = await _away();
      final picked = await scope
          .run(() => pick(away))
          .timeout(within ?? patience + shortPatience);
      if (!_ref.mounted) return false;
      if (!_controller.isLastAsk(ask)) return true;
      if (_server != server || _refused) return false;
      final list = picked.list;
      _started = list == null ? null : (list, picked.from);
      final begun = await outside.starts(() async {
        await _controller.playAlbum(
          picked.tracks,
          initialIndex: picked.at,
          own: true,
          from: picked.from,
          ask: ask,
        );
        return _ref.mounted &&
            _container.read(playbackServiceProvider).current.value != null;
      });
      if (!_ref.mounted) return false;
      // Something else was asked for meanwhile, and it is what plays.
      if (begun || !_controller.isLastAsk(ask)) return true;
      onProblem(_words.carNotPlayed);
      return false;
    } catch (e, s) {
      scope.cancel();
      if (!_ref.mounted) return false;
      // Nobody waits for it any more.
      if (!_controller.isLastAsk(ask)) return true;
      onProblem(_why(e, s, 'playing'));
      return false;
    }
  }

  /// The list [id], from its start or from its song.
  Future<_Pick> _fromList(CarId id, {required bool away}) async {
    final list = id.asList;
    final songs = _opened[list] ?? await _songs(list, away: away);
    // Opened with a network that has gone since, or taken off the device.
    final onlyHere =
        away || list.list == CarList.saved || list.list == CarList.savedSongs;
    if (onlyHere) await _downloadsRead();
    final tracks = onlyHere ? _here(songs.tracks) : songs.tracks;
    // Its place is the one in the whole list, as it was shown.
    final shownAt = id.song == null ? 0 : _nearest(songs.tracks, id);
    if (tracks.isEmpty ||
        shownAt < 0 ||
        (id.song != null && !tracks.any((t) => t.id == id.song))) {
      throw _Unplayed(away ? _words.carOffline : _words.carNotPlayed);
    }
    return (
      tracks: tracks,
      at: id.song == null || !onlyHere
          ? shownAt
          : _here(songs.tracks.sublist(0, shownAt)).length,
      from: songs.from,
      list: list,
    );
  }

  // ── Search ────────────────────────────────────────────────────────────

  /// What [wanted] names best, ready to play.
  Future<_Pick> _find(
    CarSearch wanted,
    String server, {
    required bool away,
  }) async {
    final since = Stopwatch()..start();
    final near = await _near(server, away: away);
    Object? failed;
    StackTrace? where;

    /// The best of what is at hand and of what the server finds for [term].
    Future<_Found?> look(String term, int Function(MediaEntity) fit) async {
      var found = const <MediaEntity>[];
      final left = patience - since.elapsed;
      if (!away && failed == null && left > Duration.zero) {
        try {
          found = await _apart(() => _searched(term), within: left);
        } catch (e, s) {
          (failed, where) = (e, s);
        }
      }
      return CarSearch.best([
        ...near,
        for (final e in _asHere(found)) (entity: e, list: null),
      ], (one) => fit(one.entity));
    }

    _Found? best;
    if (wanted.named case (_, final name)?) {
      best = await look(name, wanted.fits);
    } else if (wanted.genre != null) {
      if (await _genre(wanted, away: away) case final pick?) return pick;
    }
    if (wanted.query case final query? when best == null) {
      best = await look(query, wanted.fitsQuery);
      if (wanted.queryName case final name? when best == null) {
        best = await look(name, wanted.fitsQuery);
      }
    }
    if (best == null) {
      if (failed case final e?) Error.throwWithStackTrace(e, where!);
      throw _Unplayed(_words.carNotFound);
    }
    if (failed case final e?) _report(e, where!, 'searching');
    final entity = best.entity;
    if (entity.type == MediaItemType.song) {
      return _withMore(entity, server, away: away);
    }
    final list = best.list ?? _items([entity], server).single.id;
    return _fromList(list, away: away);
  }

  /// What can be found by name without asking anyone: the user's own first.
  Future<List<_Found>> _near(String server, {required bool away}) async {
    final saved = await _savedLists();
    final songs = _downloads.downloadedTracksSync();
    final artists = <String, String>{
      for (final s in songs)
        if ((s.artistId, s.artist) case (final id?, final name?)) id: name,
    };
    MediaEntity named(MediaItemType type, String id, String name) =>
        MediaEntity(id: id, name: name, type: type);
    return [
      for (final mix in await _mixes(away: away))
        (
          entity: named(MediaItemType.playlist, mix.id, mix.title),
          list: CarId(CarList.mix, server: server, of: mix.id),
        ),
      if (away
          ? saved.any((s) => s.album.isFavouriteSongs)
          : _library.capabilities.favourites)
        (entity: favouriteSongsPlaylist(_words.favouriteSongs), list: null),
      if (!away)
        for (final type in [MediaItemType.playlist, MediaItemType.album])
          for (final pin in _pins(type)) (entity: pin, list: null),
      for (final s in saved)
        if (!s.album.isFavouriteSongs)
          (
            entity: s.album,
            list: _isAlbum(s) || _isPlaylist(s)
                ? null
                : CarId(CarList.saved, server: server, of: s.album.id),
          ),
      for (final MapEntry(key: id, value: name) in artists.entries)
        (entity: named(MediaItemType.artist, id, name), list: null),
      for (final s in songs) (entity: s, list: null),
    ];
  }

  /// As the app's search: what is in the Library first, then all the server
  /// has.
  Future<List<MediaEntity>> _searched(String term) async {
    final whole = _container.read(favouritingServiceProvider);
    final chosen = _container.read(collectionLibraryProvider);
    final all = await Future.wait([?chosen?.search(term), whole.search(term)]);
    return [
      for (final r in all) ...[
        ...r.artists,
        ...r.playlists,
        ...r.songs,
        ...r.albums,
      ],
    ];
  }

  /// Songs of the genre asked for, in any order; null when there is none.
  Future<_Pick?> _genre(CarSearch wanted, {required bool away}) async {
    (Object, StackTrace)? failed;
    if (!away) {
      final library = _library;
      try {
        final pick = await _apart(() async {
          final genres = await library.getGenres(
            searchTerm: wanted.genre,
            limit: 20,
            enrich: false,
          );
          final genre = CarSearch.best(genres, (g) => wanted.fitsGenre(g.name));
          if (genre == null) return null;
          final tracks = await library.getGenreTracks(
            genre.id,
            sortBy: SortField.random,
          );
          return tracks.isEmpty
              ? null
              : (
                  tracks: tracks,
                  at: 0,
                  from: QueueSource.of(genre),
                  list: null,
                );
        });
        if (pick != null) return pick;
      } catch (e, s) {
        failed = (e, s);
      }
    }
    await _downloadsRead();
    final tracks = [
      for (final s in _downloads.downloadedTracksSync())
        if (s.genres.any((g) => wanted.fitsGenre(g) > 0)) s,
    ];
    if (tracks.isEmpty) {
      if (failed case (final e, final s)) Error.throwWithStackTrace(e, s);
      return null;
    }
    return (tracks: tracks..shuffle(), at: 0, from: null, list: null);
  }

  /// [song] and something after it, or it would end in silence: its radio, as
  /// the app starts one, else its album from there, else the downloads.
  Future<_Pick> _withMore(
    MediaEntity song,
    String server, {
    required bool away,
  }) async {
    final library = _library;
    if (!away && library.capabilities.radio) {
      try {
        final mix = await _apart(
          () => library.getRadio(song),
          within: shortPatience,
        );
        if (mix.any((t) => t.id != song.id)) {
          return (
            tracks: [
              song,
              for (final t in mix)
                if (t.id != song.id) t,
            ],
            at: 0,
            from: null,
            list: null,
          );
        }
      } catch (e, s) {
        _report(e, s, 'reading a radio');
      }
    }
    if (song.albumId case final album?) {
      try {
        return await _apart(
          () => _fromList(
            CarId(CarList.album, server: server, of: album).songOf(song.id, 0),
            away: away,
          ),
          within: shortPatience,
        );
      } catch (e, s) {
        // Not whole here, or not in time: the song itself is still there.
        if (e is! _Unplayed && e is! _Offline) {
          _report(e, s, 'reading an album');
        }
      }
    }
    await _downloadsRead();
    if (_downloads.isTrackDownloadedSync(song.id)) {
      return _fromList(
        CarId(CarList.savedSongs, server: server).songOf(song.id, 0),
        away: away,
      );
    }
    return (tracks: [song], at: 0, from: null, list: null);
  }

  /// [_ask] in a scope of its own: given up, what comes after it is still read.
  Future<T> _apart<T>(Future<T> Function() read, {Duration? within}) {
    final scope = RequestScope();
    RequestScope.current?.onCancel(scope.cancel);
    return scope.run(() => _ask(read, within: within));
  }

  /// Where the song [id] is in [tracks], or -1. The list may be another than
  /// the one shown: of the entries with that song, the nearest to its place.
  static int _nearest(List<MediaEntity> tracks, CarId id) {
    var best = -1;
    for (final (i, t) in tracks.indexed) {
      if (t.id != id.song) continue;
      if (best < 0 || (i - id.place).abs() < (best - id.place).abs()) best = i;
    }
    return best;
  }

  /// As a room's guest nothing is played over it: leaving is asked in the app.
  bool get _refused {
    if (!outside.inRoom) return false;
    onProblem(_words.carInRoom);
    return true;
  }

  /// The id that [track] has in the list it was started from, in [from]'s
  /// words where that was not here.
  String? playingId(PlayableTrack? track, QueueSource? from) {
    final server = _server;
    if (track == null ||
        server == null ||
        track.room != null ||
        !track.isFromOwnServer(server)) {
      return null;
    }
    final list = switch (_started) {
      (final list, final source)
          when list.server == server && source?.on(server) == from =>
        list,
      _ => _listOf(from, server),
    };
    return list?.songOf(track.itemId, _placeIn(list, track.itemId)).toString();
  }

  /// Where in [list] the [song] that plays is. Of one that is there twice, the
  /// entry that the queue is at, counted in the order from before a shuffle.
  int _placeIn(CarId list, String song) {
    final service = _container.read(playbackServiceProvider);
    final queue = service.queue.value;
    final ranks = service.startRanks;
    int rank(int i) => ranks == null ? i : ranks[i];
    final at = service.currentIndex;
    final places = [
      for (final (i, t) in (_opened[list]?.tracks ?? const []).indexed)
        if (t.id == song) i,
    ];
    // Not opened here: the queue is what is known of it.
    if (places.isEmpty) return at < 0 ? 0 : rank(at);
    if (places.length == 1 || at < 0) return places.first;
    var before = 0;
    for (final (i, t) in queue.indexed) {
      if (t.itemId == song && rank(i) < rank(at)) before++;
    }
    return places[math.min(before, places.length - 1)];
  }

  static CarId? _listOf(QueueSource? from, String server) {
    if (from == null) return null;
    final list = switch (from.type) {
      null => CarList.mix,
      MediaItemType.playlist => CarList.playlist,
      MediaItemType.album => CarList.album,
      MediaItemType.artist => CarList.artist,
      _ => null,
    };
    return list == null ? null : CarId(list, server: server, of: from.id);
  }

  // ── What is here, and what is away ────────────────────────────────────

  /// Whether only the downloads can play: there is no network, and the library
  /// is not of files on this device.
  Future<bool> _away() async {
    final can = _container.read(ownMusicServiceProvider).capabilities;
    if (can.indexed && !can.downloads) return false;
    final sub = _container.listen(deviceOfflineProvider.future, (_, _) {});
    try {
      return await sub.read().timeout(
        const Duration(seconds: 1),
        onTimeout: () => false,
      );
    } catch (_) {
      return false; // It cannot be told: the server says.
    } finally {
      sub.close();
    }
  }

  /// [read] in the scope of the list, for as long as a server is waited for.
  Future<T> _ask<T>(Future<T> Function() read, {Duration? within}) {
    final scope = RequestScope.current;
    return read().timeout(
      within ?? patience,
      onTimeout: () {
        scope?.cancel();
        throw TimeoutException('The server did not answer the car');
      },
    );
  }

  /// [read], or what is on this device of it when the server is out of reach.
  Future<CarAnswer> _orSaved(
    Future<CarAnswer> Function() read,
    Future<List<CarItem>> Function() saved, {
    required bool away,
  }) async {
    try {
      if (away) throw const _Offline();
      return await read();
    } catch (e) {
      if (e is! _Offline && !isNetworkFailure(e)) rethrow;
      final here = await saved();
      if (here.isEmpty) rethrow;
      return CarAnswer(here);
    }
  }

  /// What was downloaded whole or in part, by name, the favourite songs first.
  Future<List<AlbumSnapshot>> _savedLists() async {
    await _downloadsRead();
    final all = await _downloads.getAllAlbumSnapshots();
    return [
      for (final s in all)
        if (s.tracks.any((t) => _downloads.isTrackDownloadedSync(t.id))) s,
    ]..sort((a, b) {
      final first = a.album.isFavouriteSongs;
      if (first != b.album.isFavouriteSongs) return first ? -1 : 1;
      return nameKey(a.album.name).compareTo(nameKey(b.album.name));
    });
  }

  static bool _isAlbum(AlbumSnapshot s) => s.album.type == MediaItemType.album;

  /// Not a mix, which is no playlist of the server.
  static bool _isPlaylist(AlbumSnapshot s) =>
      s.album.type == MediaItemType.playlist &&
      !s.album.id.startsWith(DownloadService.mixSnapshotPrefix);

  // ── Rows ──────────────────────────────────────────────────────────────

  List<MediaEntity> _pins(MediaItemType type) => _asHere([
    for (final p in _container.read(pinsProvider) ?? const <MediaEntity>[])
      if (p.type == type && !p.isFavouriteSongs) p,
  ]);

  /// [all] with what this app changed of them: a new name, one deleted.
  List<MediaEntity> _asHere(List<MediaEntity> all) {
    final names = _container.read(nameOverridesProvider);
    final gone = _container.read(deletedEntityIdsProvider);
    return [
      for (final e in all)
        if (!gone.contains(e.id))
          names.containsKey(e.id) ? e.copyWith(name: names[e.id]!) : e,
    ];
  }

  /// Rows that open, none twice.
  List<CarItem> _items(
    List<MediaEntity> all,
    String server, [
    String? section,
  ]) {
    final items = <CarId, CarItem>{};
    for (final e in all) {
      final list = switch (e.type) {
        MediaItemType.playlist => CarList.playlist,
        MediaItemType.artist => CarList.artist,
        _ => CarList.album,
      };
      final id = CarId(list, server: server, of: e.id);
      if (items.containsKey(id)) continue;
      _listed
        ..remove(id)
        ..[id] = e;
      items[id] = CarItem(
        id: id,
        title: e.name,
        subtitle: switch (e.type) {
          MediaItemType.playlist when (e.childCount ?? 0) > 0 =>
            _words.songCount(e.childCount!),
          MediaItemType.playlist || MediaItemType.artist => null,
          _ => e.artist,
        },
        art: e.toArtworkRef(server),
        icon: e.isFavouriteSongs ? 'favourites' : null,
        section: section,
        style: list == CarList.album ? CarStyle.cover : CarStyle.row,
      );
    }
    while (_listed.length > _listedMost) {
      _listed.remove(_listed.keys.first);
    }
    return [...items.values];
  }

  CarItem _song(CarId list, MediaEntity song, int place, {String? section}) =>
      CarItem(
        id: list.songOf(song.id, place),
        title: song.name,
        subtitle: song.artist,
        art: song.toArtworkRef(list.server),
        section: section,
      );

  // ── Words ─────────────────────────────────────────────────────────────

  /// Why [e], in a sentence.
  String _why(Object e, StackTrace s, String what) {
    if (e is _Unplayed) return e.why;
    if (e is _Offline) return _words.carOffline;
    if (isNetworkFailure(e) || isRequestCancelled(e)) {
      return _words.carServerAway;
    }
    if (isSignInRefused(e)) return _words.carSignIn;
    _report(e, s, what);
    return _words.libraryLoadFailedMessage;
  }

  void _report(Object e, StackTrace s, String what) {
    if (isNetworkFailure(e) || isRequestCancelled(e)) return;
    ErrorReporter.reportOnce(
      e,
      s,
      source: 'player',
      key: 'car, $what',
      context: '$what in the car',
    );
  }
}

/// Nothing to play, and [why] in a sentence.
class _Unplayed implements Exception {
  const _Unplayed(this.why);
  final String why;
}

/// Without a network, and with nothing of it on this device.
class _Offline implements Exception {
  const _Offline();
}
