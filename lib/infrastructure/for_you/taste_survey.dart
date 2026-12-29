import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/for_you/day_draw.dart';
import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/for_you/taste_questions.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// Reads from a server the little that [TasteQuestions] needs, step by step.
///
/// Each step has its bound, whatever the library's size: [maxOpening] calls
/// for the genres, [maxGenresRead] for the artists and [maxArtistsRead] for
/// the albums. Nothing is asked twice, so each wall can be asked for again at
/// every pick. What fails costs its part of a wall, never the setup.
class TasteSurvey {
  /// Albums drawn to see what the library is made of. Not more: Jellyfin
  /// takes their ids in one address.
  static const int sampleSize = 200;

  /// Not read here: what the tests hold the opening to.
  @visibleForTesting
  static const int maxOpening = 6;
  static const int maxGenresRead = 8;
  static const int maxArtistsRead = 8;
  static const int _albumsPerGenre = 120;
  static const int _concurrency = 4;
  static const Duration _timeout = Duration(seconds: 8);

  /// Artists played or loved on the server that make a taste already known.
  static const int _enoughKnown = 12;

  /// Under this many artists there is nothing to choose between.
  static const int _enoughArtists = 20;

  final MusicService _service;
  final TasteQuestions questions;
  Future<void>? _opening;
  final Map<String, Future<void>> _read = {};
  int _genresRead = 0;
  int _artistsRead = 0;

  /// Calls made, and those that failed.
  int requestCount = 0;
  int failures = 0;

  /// The last of them.
  Object? failure;

  TasteSurvey(this._service, {String serverId = '', int day = 0})
    : questions = TasteQuestions(draw: DayDraw(serverId, day, 'taste'));

  /// Whether the server answered nothing at all.
  bool get failed => requestCount > 0 && failures == requestCount;

  /// The albums met so far, to suggest from without asking again.
  List<MediaEntity> get pool => questions.pool;

  Future<List<GenreChoice>> genres() async {
    await _open();
    return questions.genres();
  }

  /// Whether the server's own plays and favourites say as much as the answers
  /// would.
  Future<bool> get knowsAlready async {
    await _open();
    return questions.knownArtists >= _enoughKnown;
  }

  /// Whether there is anything to choose between: not in a library so small
  /// that all of it is suggested anyway. What the server knows already does not
  /// answer for the listener: it comes first on the walls.
  Future<bool> get worthAsking async {
    await _open();
    return questions.artistCount >= _enoughArtists;
  }

  Future<List<MediaEntity>> artists(
    TasteAnswers answers, {
    Set<String> shown = const {},
    int count = 18,
    MediaEntity? near,
  }) async {
    await _open();
    await _readGenres(answers);
    // One found by its name: its records say what it is like.
    if (near != null && !questions.knows(near.id)) await _readArtists([near]);
    return questions.artists(
      answers,
      shown: shown,
      count: count,
      near: near?.id,
    );
  }

  /// Whoever is called something like [name], for one that is not on the
  /// wall. The one call that is made as often as it is asked for, and the one
  /// that throws: an empty answer would say there is no such artist.
  Future<List<MediaEntity>> artistsNamed(String name) async =>
      (await _service.search(name).timeout(_timeout)).artists;

  Future<List<MediaEntity>> albums(
    TasteAnswers answers, {
    Set<String> shown = const {},
    int count = 18,
  }) async {
    await _open();
    await _readGenres(answers);
    await _readArtists(answers.artists);
    return questions.albums(answers, shown: shown, count: count);
  }

  Future<void> _readArtists(List<MediaEntity> artists) => _pooled([
    for (final artist in artists)
      if (!_read.containsKey('artist:${artist.id}') &&
          _artistsRead < maxArtistsRead &&
          ++_artistsRead > 0)
        () => _once(
          'artist:${artist.id}',
          () => _service.getArtistAlbums(artist.id, limit: 30),
          questions.addAlbums,
        ),
  ]);

  Future<void> _open() => _opening ??= () async {
    await _pooled([
      () => _once(
        'genres',
        () => _service.getGenres(limit: 1000, enrich: false),
        questions.addGenres,
      ),
      () => _once(
        'sample',
        () => _service.getAlbums(limit: sampleSize, sortBy: SortField.random),
        questions.addAlbums,
      ),
      () => _once(
        'played',
        () => _service.getSongs(
          limit: 150,
          sortBy: SortField.playCount,
          descending: true,
        ),
        // Past the played ones the list goes on with whatever comes.
        (tracks) =>
            questions.addTracks(tracks.where((t) => (t.playCount ?? 0) > 0)),
      ),
      if (_service.capabilities.favourites) ...[
        () => _once(
          'loved albums',
          () => _service.getAlbums(limit: 100, isFavorite: true),
          questions.addAlbums,
        ),
        () => _once(
          'loved artists',
          () =>
              _service.getArtists(limit: 100, isFavorite: true, enrich: false),
          questions.addFavouriteArtists,
        ),
      ],
    ]);
    // A share and the folders of a device keep the tags with the tracks.
    if (!questions.hasTags) {
      await _once(
        'tracks',
        () => _service.getSongs(limit: 500, sortBy: SortField.random),
        questions.addTracks,
      );
    }
  }();

  /// The albums of the genres picked, a spelling at a time: the commonest of
  /// each first.
  Future<void> _readGenres(TasteAnswers answers) async {
    final wanted = [
      for (final g in questions.genres())
        if (answers.hasGenre(g.key)) g,
    ];
    final jobs = <Future<void> Function()>[];
    for (var nth = 0; nth < 3; nth++) {
      for (final g in wanted) {
        final id = g.ids.elementAtOrNull(nth);
        if (id == null || _read.containsKey('genre:$id')) continue;
        if (_genresRead >= maxGenresRead) break;
        _genresRead++;
        jobs.add(
          () => _once(
            'genre:$id',
            () => _service.getGenreAlbums(
              id,
              limit: _albumsPerGenre,
              sortBy: SortField.random,
            ),
            (albums) => questions.addAlbums(albums, under: g.name),
          ),
        );
      }
    }
    await _pooled(jobs);
  }

  Future<void> _once(
    String key,
    Future<List<MediaEntity>> Function() fetch,
    void Function(List<MediaEntity>) use,
  ) => _read[key] ??= () async {
    requestCount++;
    try {
      use(await fetch().timeout(_timeout));
    } catch (e, s) {
      // Left while it was asked: no failure, and to be asked again.
      if (RequestScope.current?.isCancelled ?? false) {
        requestCount--;
        _read.remove(key)?.ignore();
        return;
      }
      failures++;
      failure = e;
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'for-you',
        key: 'survey',
        context: 'asking for $key',
      );
    }
  }();

  static Future<void> _pooled(List<Future<void> Function()> jobs) async {
    for (var i = 0; i < jobs.length; i += _concurrency) {
      await Future.wait([for (final j in jobs.skip(i).take(_concurrency)) j()]);
    }
  }
}
