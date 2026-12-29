import 'dart:async';
import 'dart:collection';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/services/error_reporter.dart';

/// Runs the [CandidateSource]s the catalogue describes: with the feed store,
/// the only part of For You that does I/O.
///
/// - Few requests at a time: a home server is a small one.
/// - Each has a time limit, so one that hangs does not hold the feed.
/// - One that fails costs a mix those tracks, not the mix. [failures] says
///   how many did, so that a poor feed is not kept for the day.
class CandidateHarvester {
  /// Requests in flight at once, whoever asked for them.
  static const int concurrency = 4;

  /// The most one request may take.
  static const Duration requestTimeout = Duration(seconds: 8);

  final MusicService _service;

  /// What this feed has asked already: several mixes want the same artists.
  final Map<String, Future<List<MediaEntity>>> _inflight = {};

  int _running = 0;
  final Queue<Completer<void>> _waiting = Queue();

  CandidateHarvester(this._service);

  /// Requests made, and those of them that failed.
  int requestCount = 0;
  int failures = 0;

  /// The library's genres, id and name alone. All of them: the servers list
  /// them by name, and a limit would cut off "Rock".
  Future<List<MediaEntity>> genres() =>
      _memo('genres', () => _service.getGenres(limit: 1000, enrich: false));

  Future<List<MediaEntity>> harvest(CandidateSource source) async {
    return switch (source) {
      ArtistTracksSource(:final artistIds) => _each(
        artistIds,
        (id) => _memo('artist:$id', () => _service.getArtistTracks(id)),
      ),
      GenreTracksSource(:final genreId, :final limit) => _memo(
        'genre:$genreId',
        () => _service.getGenreTracks(
          genreId,
          limit: limit,
          sortBy: SortField.random,
        ),
      ),
      RecentlyAddedSource(:final limit) => _memo(
        'recent:$limit',
        () => _service.getSongs(
          limit: limit,
          sortBy: SortField.dateAdded,
          descending: true,
        ),
      ),
      TopPlayedSource(:final limit) => _memo(
        'top:$limit',
        () => _service.getSongs(
          limit: limit,
          sortBy: SortField.playCount,
          descending: true,
        ),
      ),
      LibrarySampleSource(:final limit) => _memo(
        'sample:$limit',
        () => _service.getSongs(limit: limit, sortBy: SortField.random),
      ),
    };
  }

  Future<List<MediaEntity>> _memo(
    String key,
    Future<List<MediaEntity>> Function() fetch,
  ) {
    final existing = _inflight[key];
    if (existing != null) return existing;
    final future = _guarded(key, fetch);
    _inflight[key] = future;
    return future;
  }

  Future<List<MediaEntity>> _guarded(
    String key,
    Future<List<MediaEntity>> Function() fetch,
  ) async {
    requestCount++;
    if (_running == concurrency) {
      // Whoever ends hands its place on: the count stays as it is.
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    } else {
      _running++;
    }
    try {
      // Its time starts with it, not while it waits its turn.
      return await fetch().timeout(requestTimeout);
    } catch (e, s) {
      failures++;
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'for-you',
        key: 'harvest',
        context: 'harvesting $key',
      );
      return const [];
    } finally {
      if (_waiting.isEmpty) {
        _running--;
      } else {
        _waiting.removeFirst().complete();
      }
    }
  }

  /// [fetch] for each of [ids], in their order.
  Future<List<MediaEntity>> _each(
    List<String> ids,
    Future<List<MediaEntity>> Function(String id) fetch,
  ) async => [
    for (final tracks in await Future.wait(ids.map(fetch))) ...tracks,
  ];
}
