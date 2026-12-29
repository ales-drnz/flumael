import 'dart:async';
import 'dart:convert';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/wire_values.dart';

/// Whether [id] may be an item's, coming from a guest. It ends up in the path
/// of a request the host makes with its own token, where a `../` would ask
/// for something else.
bool isPlainItemId(String id) =>
    id.length <= 256 &&
    !id.contains('..') &&
    !id.contains(RegExp(r'[/\\?#%\s]'));

/// The host's side of room mode: answers a guest's library requests
/// ([RoomLibraryOps]) from the host's own `MusicService`.
///
/// Pure Dart — no Riverpod, no sockets — so the rules are testable: every
/// request is checked against what the host shares ([share], read on each
/// call, so a setting changed mid-room applies at once), answers are cached
/// for [cacheTtl] (single-flight: three guests opening Home at once cost
/// the host's Plex one request, not three), and each guest has a token
/// bucket ([burst] requests, refilled at [refillPerSecond]) so a guest —
/// buggy or hostile — cannot turn the host's server into its own.
class RoomLibraryHost {
  RoomLibraryHost({
    required MusicService Function() service,
    required RoomLibraryShare Function() share,
    void Function(Iterable<MediaEntity> entities)? remember,
    void Function(Iterable<MediaEntity> entities)? expose,
    String Function()? libraryName,
    this.cacheTtl = const Duration(seconds: 60),
    this.maxCacheEntries = 256,
    this.burst = 60,
    this.refillPerSecond = 15,
    int Function()? nowMs,
  }) : _service = service,
       _share = share,
       _remember = remember,
       _expose = expose,
       _libraryName = libraryName,
       _nowMs = nowMs ?? _stopwatchMs;

  final MusicService Function() _service;
  final RoomLibraryShare Function() _share;
  final void Function(Iterable<MediaEntity> entities)? _remember;

  /// Every entity a guest is shown, whatever its kind: the host lets
  /// guests fetch only the covers of what they were shown.
  final void Function(Iterable<MediaEntity> entities)? _expose;
  final String Function()? _libraryName;
  final int Function() _nowMs;

  final Duration cacheTtl;
  final int maxCacheEntries;
  final int burst;
  final double refillPerSecond;

  static final Stopwatch _clock = Stopwatch()..start();
  static int _stopwatchMs() => _clock.elapsedMilliseconds;

  final Map<String, ({int at, Future<Object?> value})> _cache = {};
  final Map<String, ({double tokens, int at})> _buckets = {};

  /// How many answers came from the cache (for tests and the curious).
  int cacheHits = 0;

  /// Whether [op] is one of the requests this answers.
  static bool handles(String op) => RoomLibraryOps.all.contains(op);

  /// Drops every cached answer (the host's library or settings changed).
  void clear() => _cache.clear();

  /// Forgets [memberId]'s bucket (it left).
  void forget(String memberId) => _buckets.remove(memberId);

  /// Answers [op] for [memberId]. Throws [RoomRequestRefused] when the
  /// host does not share it or the guest asks too fast.
  Future<Object?> handle(
    String memberId,
    String op,
    Map<String, dynamic> args,
  ) async {
    if (!handles(op)) throw ArgumentError('unknown request $op');
    if (!take(memberId)) {
      throw const RoomRequestRefused(RoomRequestError.busy);
    }
    final share = _share();
    if (op == RoomLibraryOps.caps) {
      return RoomLibraryCaps(
        version: roomLibraryVersion,
        share: share,
        libraryName: _libraryName?.call() ?? '',
        sorts: _service().capabilities.sorts,
      ).toJson();
    }
    final id = args['id'];
    if (id is String && !isPlainItemId(id)) throw ArgumentError('bad id');
    if (!share.browse) throw const RoomRequestRefused(RoomRequestError.denied);
    if (op == RoomLibraryOps.playlistTracks && !share.playlists) {
      throw const RoomRequestRefused(RoomRequestError.denied);
    }
    args = _known(args);
    final key = '$op|${share.playlists}|${jsonEncode(args)}';
    final now = _nowMs();
    final hit = _cache[key];
    if (hit != null && now - hit.at < cacheTtl.inMilliseconds) {
      cacheHits++;
      return hit.value;
    }
    final value = _answer(op, args, share);
    _cache.remove(key);
    _cache[key] = (at: now, value: value);
    while (_cache.length > maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    // A failure is not an answer: the next asker tries again.
    value.ignore();
    unawaited(
      value.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_cache[key]?.value, value)) _cache.remove(key);
        },
      ),
    );
    return value;
  }

  /// Counts a request of [memberId] against its bucket. False: too many.
  bool take(String memberId) {
    final now = _nowMs();
    final b = _buckets[memberId] ?? (tokens: burst.toDouble(), at: now);
    final tokens = (b.tokens + (now - b.at) / 1000 * refillPerSecond).clamp(
      0.0,
      burst.toDouble(),
    );
    if (tokens < 1) {
      _buckets[memberId] = (tokens: tokens, at: now);
      return false;
    }
    _buckets[memberId] = (tokens: tokens - 1, at: now);
    return true;
  }

  /// What [_answer] reads of a guest's [args], and no more: they are the key
  /// of an answer that is kept.
  static Map<String, dynamic> _known(Map<String, dynamic> args) => {
    'id': ?wireText(args['id']),
    'start': ?wireInt(args['start']),
    'limit': ?wireInt(args['limit']),
    if (wireText(args['q']) case final q?) 'q': clipText(q, 200),
    if (wireText(args['sort']) case final sort?) 'sort': clipText(sort, 40),
    if (args['desc'] == true) 'desc': true,
    if (wireText(args['played']) case final p?) 'played': clipText(p, 40),
    if (args['enrich'] == false) 'enrich': false,
  };

  Future<Object?> _answer(
    String op,
    Map<String, dynamic> a,
    RoomLibraryShare share,
  ) async {
    final s = _service();
    final start = wireInt(a['start']) ?? 0;
    final limit = (wireInt(a['limit']) ?? 50).clamp(1, roomLibraryMaxLimit);
    final q = wireText(a['q']);
    final sort = SortField.fromWire(wireText(a['sort']));
    final desc = a['desc'] == true;
    final played = switch (a['played']) {
      'played' => PlayedFilter.played,
      'unplayed' => PlayedFilter.unplayed,
      _ => PlayedFilter.any,
    };
    final enrich = a['enrich'] != false;
    final id = wireText(a['id']);

    List<Map<String, dynamic>> out(List<MediaEntity> list) {
      _remember?.call(list.where((e) => e.type == MediaItemType.song));
      _expose?.call(list);
      return [for (final e in list) e.toJson()];
    }

    Never needsId() => throw ArgumentError('$op needs an id');

    switch (op) {
      case RoomLibraryOps.counts:
        final (albums, artists, songs, genres) = await (
          s.getAlbumsCount(),
          s.getArtistsCount(),
          s.getSongsCount(),
          s.getGenresCount(),
        ).wait;
        return {
          'albums': albums,
          'artists': artists,
          'songs': songs,
          'genres': genres,
          'playlists': share.playlists ? await s.getPlaylistsCount() : 0,
        };
      case RoomLibraryOps.albums:
        return out(
          await s.getAlbums(
            startIndex: start,
            limit: limit,
            searchTerm: q,
            sortBy: sort,
            descending: desc,
            played: played,
          ),
        );
      case RoomLibraryOps.artists:
        return out(
          await s.getArtists(
            startIndex: start,
            limit: limit,
            searchTerm: q,
            sortBy: sort,
            descending: desc,
            played: played,
            enrich: enrich,
          ),
        );
      case RoomLibraryOps.songs:
        return out(
          await s.getSongs(
            startIndex: start,
            limit: limit,
            searchTerm: q,
            sortBy: sort,
            descending: desc,
            played: played,
          ),
        );
      case RoomLibraryOps.genres:
        return out(
          await s.getGenres(
            startIndex: start,
            limit: limit,
            searchTerm: q,
            enrich: enrich,
          ),
        );
      case RoomLibraryOps.playlists:
        if (!share.playlists) return const <Object>[];
        return out(
          await s.getPlaylists(
            startIndex: start,
            limit: limit,
            searchTerm: q,
            sortBy: sort,
            descending: desc,
          ),
        );
      case RoomLibraryOps.item:
        final item = await s.getItem(id ?? needsId());
        if (item == null) return null;
        if (item.type == MediaItemType.playlist && !share.playlists) {
          return null;
        }
        return out([item]).first;
      case RoomLibraryOps.albumTracks:
        return out(await s.getAlbumTracks(id ?? needsId()));
      case RoomLibraryOps.artistAlbums:
        return out(
          await s.getArtistAlbums(
            id ?? needsId(),
            startIndex: start,
            limit: limit,
            sortBy: sort,
            descending: desc,
          ),
        );
      case RoomLibraryOps.artistTracks:
        return out(await s.getArtistTracks(id ?? needsId()));
      case RoomLibraryOps.genreAlbums:
        return out(
          await s.getGenreAlbums(
            id ?? needsId(),
            startIndex: start,
            limit: limit,
            sortBy: sort,
            descending: desc,
          ),
        );
      case RoomLibraryOps.genreTracks:
        return out(
          await s.getGenreTracks(
            id ?? needsId(),
            startIndex: start,
            limit: (wireInt(a['limit']) ?? 100).clamp(1, roomLibraryMaxLimit),
            sortBy: sort,
            descending: desc,
          ),
        );
      case RoomLibraryOps.playlistTracks:
        return out(await s.getPlaylistTracks(id ?? needsId()));
      case RoomLibraryOps.searchAll:
        if (q == null || q.trim().isEmpty) return const <String, Object>{};
        final results = await s.search(q.trim());
        return {
          for (final e in results.toMap().entries)
            if (e.key != SearchResults.playlistsKey || share.playlists)
              e.key: out(e.value.take(100).toList()),
        };
    }
    throw ArgumentError('unknown request $op');
  }
}
