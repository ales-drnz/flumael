import 'dart:math' as math;

import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flutter/foundation.dart';

/// A group of artists the user tends to listen to together: what a "Daily
/// Mix" is built from. It comes from the sessions first and from the tags
/// second: tags describe the music, sessions describe the listener.
@immutable
class ArtistCluster {
  /// Member artist ids, strongest first.
  final List<String> artistIds;

  /// Display names of the three strongest members.
  final List<String> topArtistNames;

  /// The genre ([genreKey]) that most of its listening carries, or
  /// null where the log has no genres.
  final String? genre;

  const ArtistCluster({
    required this.artistIds,
    required this.topArtistNames,
    this.genre,
  });
}

/// What the log says about one thing, a track or an artist.
class Listening {
  /// How much of it was heard, each listen halving with its age: over
  /// [TasteProfile.nowHalfLife] and over [TasteProfile.everHalfLife].
  double now = 0;
  double ever = 0;

  /// How many times it was started, faded as [ever]. With it, [ever] is the
  /// share heard through: a skip counts here and adds nothing there.
  double tries = 0;

  /// Listens that were not skips, and those of the last
  /// [TasteProfile.rotationWindow].
  int listens = 0;
  int lately = 0;

  DateTime last;
  String? artistId;

  Listening(this.last);
}

/// What the app knows about the user's taste, from the local listening log.
///
/// Pure Dart: a function of a list of [PlayEvent]s and a clock.
///
/// Two questions are kept apart, because one number cannot answer both:
///
/// - **how much** was it heard ([Listening.now], [Listening.ever]): the sum
///   of the heard part of each listen, halved with age. Two half-lives: what
///   the user is into, and what they have loved.
/// - **how well** did it go ([quality]): the share heard through against
///   the skips. With few listens it leans on what is known more broadly: a
///   track on its artist, an artist on the listener's own average. So one
///   skip says little, five say a lot.
@immutable
class TasteProfile {
  /// "Into it now": three weeks, about how long a record stays on repeat.
  static const Duration nowHalfLife = Duration(days: 21);

  /// "Loved over time": a year, so last winter still counts.
  static const Duration everHalfLife = Duration(days: 365);

  /// What "lately" means for a rotation.
  static const Duration rotationWindow = Duration(days: 30);

  /// Under an album's worth of listens there is no taste to speak of.
  static const int coldStartThreshold = 12;

  /// Under this many the log is young, and the server's history helps it.
  static const int youngLog = 200;

  /// This much silence ends a session.
  static const Duration sessionGap = Duration(minutes: 30);

  /// The share of new music for a listener not known yet, and how many
  /// listens it takes for their own habit to weigh as much as it.
  static const double _usualNewShare = 0.25;
  static const double _newSharePrior = 40;

  /// How many listens the broader average is worth in [quality].
  static const double _qualityPrior = 3;

  /// What a pick is worth, in listens heard through, and how many listens
  /// halve it: with twice as many, what comes back first is what was heard.
  static const double _genrePick = 3;
  static const double _artistPick = 4;
  static const double _albumPick = 3;
  static const double _answered = 30;

  final Map<String, Listening> tracks;
  final Map<String, Listening> artists;

  /// What [artists] are called, by id, where it is known.
  final Map<String, String> artistNames;

  /// By [genreKey]: the log stores names, ids belong to a backend.
  final Map<String, Listening> genres;

  /// The groups of artists played together, strongest first, three at most.
  final List<ArtistCluster> clusters;

  /// How much of a mix should be music never heard, from 0.1 to 0.6: the
  /// share of new tracks in what this listener lately heard through. A new
  /// track that is skipped argues against, as it should.
  final double newShare;

  /// The listener's own share heard through, over everything.
  final double _averageQuality;

  final double _topArtistNow;
  final double _topArtistEver;
  final double _topGenreEver;

  final int eventCount;

  /// What the listener said they like, and the genres among it.
  final TasteAnswers answers;

  /// The artists of [answers], while there are [fewListens]: afterwards what
  /// was heard is what is familiar.
  final Set<String> _pickedArtists;

  const TasteProfile._({
    required this.tracks,
    required this.artists,
    required this.artistNames,
    required this.genres,
    required this.clusters,
    required this.newShare,
    required double averageQuality,
    required double topArtistNow,
    required double topArtistEver,
    required double topGenreEver,
    required this.eventCount,
    this.answers = TasteAnswers.none,
    Set<String> pickedArtists = const {},
  }) : _pickedArtists = pickedArtists,
       _averageQuality = averageQuality,
       _topArtistNow = topArtistNow,
       _topArtistEver = topArtistEver,
       _topGenreEver = topGenreEver;

  /// The profile of someone who has never played anything.
  static const TasteProfile empty = TasteProfile._(
    tracks: {},
    artists: {},
    artistNames: {},
    genres: {},
    clusters: [],
    newShare: _usualNewShare,
    averageQuality: 1,
    topArtistNow: 0,
    topArtistEver: 0,
    topGenreEver: 0,
    eventCount: 0,
  );

  /// Too little history to say anything about taste. Callers branch on it: a
  /// mix built from noise and called personal is worse than no mix.
  bool get isColdStart => fewListens && answers.isEmpty;

  /// Too few listens to go by, whatever was answered.
  bool get fewListens => eventCount < coldStartThreshold;

  /// Whether [track] was ever heard, here or anywhere the server counts.
  /// A track that was only skipped is not new either.
  bool isHeard(MediaEntity track) =>
      tracks.containsKey(track.id) || (track.playCount ?? 0) > 0;

  /// Whether [track] is what the listener is at home with: heard or, before
  /// there are listens, by an artist they picked. What a mix weighs new music
  /// against: on the first day nothing was heard and all of it would be new.
  bool isFamiliar(MediaEntity track) =>
      isHeard(track) || _pickedArtists.contains(track.artistId);

  /// How well listens to [track] go, 0 to 1. See the class.
  double quality(MediaEntity track) {
    final artist = artists[track.artistId];
    final own = tracks[track.id];
    final byArtist = _shrunk(artist, _averageQuality);
    return _shrunk(own, byArtist);
  }

  static double _shrunk(Listening? l, double prior) => l == null
      ? prior
      : (l.ever + _qualityPrior * prior) / (l.tries + _qualityPrior);

  /// How much [track] should appeal, 0 to 1: half its artist, the rest its
  /// genre, itself and the heart, all of it by how well listens to it go.
  ///
  /// [now] asks what the user is into, otherwise what they have loved.
  double appeal(MediaEntity track, {bool now = true}) {
    final artist = artists[track.artistId];
    final own = tracks[track.id];
    final top = now ? _topArtistNow : _topArtistEver;
    final heard = now ? artist?.now : artist?.ever;
    // The root: listening is so uneven that, without it, everyone but the
    // first artist would score nothing.
    final byArtist = top <= 0 ? 0.0 : math.sqrt((heard ?? 0) / top);
    // Saturates: from one listen to three says more than from 30 to 90. The
    // server's count stands in for the years before this log.
    final plays = now
        ? own?.now ?? 0
        : math.max(own?.ever ?? 0, (track.playCount ?? 0).toDouble());
    final sum =
        0.5 * byArtist +
        0.2 * _genreShare(track.genres) +
        0.2 * plays / (plays + 2) +
        0.1 * (track.isFavorite == true ? 1 : 0);
    return sum * quality(track);
  }

  /// The best of [names], not their mean: a precise tag is no fault.
  double _genreShare(Iterable<String> names) {
    if (_topGenreEver <= 0) return 0;
    var best = 0.0;
    for (final name in names) {
      best = math.max(best, genres[genreKey(name)]?.ever ?? 0);
    }
    return math.sqrt(best / _topGenreEver);
  }

  /// Artists by how much they are heard and how well it goes.
  List<String> topArtists({bool now = true, int limit = 20}) => _ranked(
    artists,
    (l) => _liked(l, now ? l.now : l.ever),
  ).take(limit).toList();

  double _liked(Listening l, double heard) =>
      heard * _shrunk(l, _averageQuality);

  /// Genres ([genreKey]), the ones into now first.
  List<String> topGenres({int limit = 5}) =>
      _ranked(genres, (l) => _liked(l, l.now)).take(limit).toList();

  static List<String> _ranked(
    Map<String, Listening> of,
    double Function(Listening) score,
  ) {
    final scored = [
      for (final e in of.entries)
        if (score(e.value) case final s when s > 0) (e.key, s),
    ]..sort((a, b) => _byScore(a.$2, b.$2, a.$1, b.$1));
    return [for (final (id, _) in scored) id];
  }

  /// [items], genres named by [nameOf], with the ones the user listens to
  /// first (what they are into, then what they have loved), then the rest in
  /// their own order. Home and the search use it.
  List<T> rankByGenre<T>(List<T> items, String Function(T) nameOf) {
    Listening? of(T item) => genres[genreKey(nameOf(item))];
    final heard = [
      for (final (i, item) in items.indexed)
        if (of(item) case final l? when l.now > 0) (i, item, l),
    ];
    if (heard.isEmpty) return items;
    heard.sort((a, b) {
      final now = _liked(b.$3, b.$3.now).compareTo(_liked(a.$3, a.$3.now));
      if (now != 0) return now;
      final ever = _liked(b.$3, b.$3.ever).compareTo(_liked(a.$3, a.$3.ever));
      return ever != 0 ? ever : a.$1.compareTo(b.$1);
    });
    final first = {for (final (i, _, _) in heard) i};
    return [
      for (final (_, item, _) in heard) item,
      for (final (i, item) in items.indexed)
        if (!first.contains(i)) item,
    ];
  }

  // ───────────────────────────────────────────────────────────────────────
  // Construction
  // ───────────────────────────────────────────────────────────────────────

  /// Builds a profile from a listening log, in any order. [now] is the clock,
  /// for tests.
  ///
  /// [serverHistory] is for a log still young ([youngLog]): the tracks the
  /// server counted as most played, each worth one listen when it was last
  /// played. Who has used the server for years is not new to it.
  ///
  /// [answers] add to the artists and the genres they name, and never to a
  /// track: nothing was heard. They give way as the log grows ([_answered]),
  /// from the day they were given again if they were.
  factory TasteProfile.fromEvents(
    List<PlayEvent> events, {
    List<MediaEntity> serverHistory = const [],
    TasteAnswers answers = TasteAnswers.none,
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    final logged = {for (final e in events) e.trackId};
    final ordered = [
      ...events,
      for (final t in serverHistory)
        if ((t.playCount ?? 0) > 0 && !logged.contains(t.id))
          PlayEvent(
            trackId: t.id,
            albumId: t.albumId,
            artistId: t.artistId,
            artistName: t.artist,
            genres: t.genres,
            // No date: neither fresh nor forgotten.
            startedAt: t.lastPlayedAt ?? clock.subtract(nowHalfLife),
            completed: true,
          ),
    ]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    if (ordered.isEmpty && answers.isEmpty) return TasteProfile.empty;

    final tracks = <String, Listening>{};
    final artists = <String, Listening>{};
    final genres = <String, Listening>{};
    final artistNames = <String, String>{};
    var heardThrough = 0.0;

    for (final event in ordered) {
      final age = _ageOf(event, clock);
      final heard = event.heard;
      final now = _fade(age, nowHalfLife);
      final ever = _fade(age, everHalfLife);
      final lately = age <= rotationWindow.inDays;

      void add(Map<String, Listening> to, String key) {
        final l = to[key] ??= Listening(event.startedAt);
        l
          ..now += heard * now
          ..ever += heard * ever
          ..tries += ever
          ..last = event.startedAt;
        if (!event.skipped) {
          l.listens++;
          if (lately) l.lately++;
        }
      }

      heardThrough += heard;

      add(tracks, event.trackId);
      final artistId = event.artistId;
      if (artistId != null && artistId.isNotEmpty) {
        add(artists, artistId);
        tracks[event.trackId]!.artistId = artistId;
        final name = event.artistName;
        if (name != null && name.isNotEmpty) artistNames[artistId] = name;
      }
      for (final genre in {for (final g in event.genres) genreKey(g)}) {
        if (genre.isNotEmpty) add(genres, genre);
      }
    }

    final since = answers.since;
    final heardSince = since == null
        ? ordered.length
        : ordered.where((e) => e.startedAt.isAfter(since)).length;
    final said = _answered / (_answered + heardSince);
    void say(Map<String, Listening> to, String key, double listens) {
      if (key.isEmpty) return;
      final l = to[key] ??= Listening(clock);
      l
        ..now += listens * said
        ..ever += listens * said
        ..tries += listens * said;
    }

    // Split among its genres, or a record with five would teach five times.
    void sayGenres(MediaEntity item, double listens) {
      final keys = {for (final g in item.genres) genreKey(g)};
      for (final key in keys) {
        say(genres, key, listens / keys.length);
      }
    }

    for (final key in answers.genres.keys) {
      say(genres, key, _genrePick);
    }
    for (final artist in answers.artists) {
      say(artists, artist.id, _artistPick);
      artistNames[artist.id] ??= artist.name;
      sayGenres(artist, _artistPick);
    }
    for (final album in answers.albums) {
      if (album.artistId case final id?) {
        say(artists, id, _albumPick);
        if (album.artist case final name?) artistNames[id] ??= name;
      }
      sayGenres(album, _albumPick);
    }

    final average =
        (heardThrough + _qualityPrior) / (ordered.length + _qualityPrior);
    double top(Map<String, Listening> of, double Function(Listening) value) =>
        of.values.fold(0, (m, l) => math.max(m, value(l)));

    return TasteProfile._(
      tracks: tracks,
      artists: artists,
      artistNames: artistNames,
      genres: genres,
      clusters: _clusters(ordered, artists, artistNames, answers),
      newShare: _newShareOf(events, clock),
      averageQuality: average,
      topArtistNow: top(artists, (l) => l.now),
      topArtistEver: top(artists, (l) => l.ever),
      topGenreEver: top(genres, (l) => l.ever),
      eventCount: ordered.length,
      answers: answers,
      pickedArtists: {
        if (ordered.length < coldStartThreshold) ...[
          for (final a in answers.artists) a.id,
          for (final a in answers.albums) ?a.artistId,
        ],
      },
    );
  }

  /// See [newShare]. The first half of the log only says what was known
  /// already: at its start everything looks new.
  static double _newShareOf(List<PlayEvent> events, DateTime clock) {
    final ordered = [...events]
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final known = <String>{};
    var heard = _newSharePrior;
    var heardNew = _newSharePrior * _usualNewShare;
    for (final (i, event) in ordered.indexed) {
      final isNew = known.add(event.trackId);
      if (i < ordered.length ~/ 2) continue;
      final weight = event.heard * _fade(_ageOf(event, clock), nowHalfLife);
      heard += weight;
      if (isNew) heardNew += weight;
    }
    return (heardNew / heard).clamp(0.1, 0.6);
  }

  /// In days. A date in the future (a clock put back) counts as now.
  static double _ageOf(PlayEvent event, DateTime clock) => math.max(
    0,
    clock.difference(event.startedAt).inMinutes / Duration.minutesPerDay,
  );

  static double _fade(double ageDays, Duration halfLife) =>
      math.pow(0.5, ageDays / halfLife.inDays).toDouble();

  // ───────────────────────────────────────────────────────────────────────
  // Groups of artists
  // ───────────────────────────────────────────────────────────────────────

  /// The groups look at the artists into now only: past these the listening
  /// is too thin to say who goes with whom, and pairs grow with the square.
  static const int _groupedArtists = 80;

  /// How many sessions the tags are worth when saying two artists go
  /// together: they speak while the log is young, then the sessions do.
  static const double _genrePrior = 3;

  /// Two artists closer than this are the same group, so the second starts
  /// none of its own.
  static const double _sameGroup = 0.25;

  /// Up to three groups. The first starts from the favourite artist, each
  /// other from the strongest artist far from those already chosen, and
  /// everybody joins the group they are closest to.
  static List<ArtistCluster> _clusters(
    List<PlayEvent> ordered,
    Map<String, Listening> artists,
    Map<String, String> names,
    TasteAnswers answers,
  ) {
    final ranked = _ranked(
      artists,
      (l) => l.now,
    ).take(_groupedArtists).toList();
    if (ranked.length < 3) return const [];
    final close = _Closeness(ordered, ranked.toSet(), answers);

    final groups = <List<String>>[];
    for (final artist in ranked) {
      if (groups.length == 3) break;
      if (groups.every((g) => close(g.first, artist) < _sameGroup)) {
        groups.add([artist]);
      }
    }
    final seeds = {for (final g in groups) g.first};
    for (final artist in ranked) {
      if (seeds.contains(artist)) continue;
      List<String>? best;
      var bestCloseness = 0.0;
      for (final group in groups) {
        // The mean over the group, strongest members included one by one as
        // they join, so a group does not drift after one chance session.
        final mean =
            group.fold<double>(0, (s, a) => s + close(a, artist)) /
            group.length;
        if (mean > bestCloseness) (best, bestCloseness) = (group, mean);
      }
      // Close to nobody: left out, rather than padding a group.
      best?.add(artist);
    }

    return [
      for (final group in groups)
        if (group.length >= 3)
          ArtistCluster(
            artistIds: group,
            topArtistNames: [for (final id in group.take(3)) ?names[id]],
            genre: close.genreOf(group, artists),
          ),
    ];
  }

  static int _byScore(double a, double b, String idA, String idB) {
    final c = b.compareTo(a);
    // An id decides a tie, so that the same log gives the same mixes.
    return c != 0 ? c : idA.compareTo(idB);
  }
}

/// How close two artists are, 0 to 1: the sessions they share over the
/// sessions they have (their cosine), with the tags they share as its prior.
class _Closeness {
  final Map<String, int> _sessions = {};
  final Map<(String, String), int> _together = {};
  final Map<String, Map<String, int>> _genres = {};

  _Closeness(
    List<PlayEvent> ordered,
    Set<String> artists,
    TasteAnswers answers,
  ) {
    var session = <String>{};
    void close() {
      final members = session.toList()..sort();
      for (final (i, a) in members.indexed) {
        _sessions[a] = (_sessions[a] ?? 0) + 1;
        for (final b in members.skip(i + 1)) {
          _together[(a, b)] = (_together[(a, b)] ?? 0) + 1;
        }
      }
      session = {};
    }

    DateTime? previous;
    for (final event in ordered) {
      if (previous != null &&
          event.startedAt.difference(previous) > TasteProfile.sessionGap) {
        close();
      }
      previous = event.startedAt;
      final id = event.artistId;
      // What was skipped was not chosen to go with the rest.
      if (id == null || event.skipped || !artists.contains(id)) continue;
      session.add(id);
      final tags = _genres[id] ??= {};
      for (final g in event.genres) {
        final key = genreKey(g);
        if (key.isEmpty) continue;
        tags[key] = (tags[key] ?? 0) + 1;
      }
    }
    close();
    // Picked together says nothing of going together: their tags alone do.
    for (final (id, item) in [
      for (final a in answers.artists) (a.id, a),
      for (final a in answers.albums) (a.artistId, a),
    ]) {
      if (id == null || !artists.contains(id)) continue;
      final tags = _genres[id] ??= {};
      for (final g in item.genres) {
        if (genreKey(g) case final key when key.isNotEmpty) tags[key] ??= 1;
      }
    }
  }

  double call(String a, String b) {
    final pair = a.compareTo(b) < 0 ? (a, b) : (b, a);
    final own = math.sqrt((_sessions[a] ?? 0) * (_sessions[b] ?? 0));
    const prior = TasteProfile._genrePrior;
    return ((_together[pair] ?? 0) + prior * _sharedTags(a, b)) / (own + prior);
  }

  double _sharedTags(String a, String b) {
    final tagsA = _genres[a]?.keys.toSet() ?? const <String>{};
    final tagsB = _genres[b]?.keys.toSet() ?? const <String>{};
    final all = tagsA.union(tagsB).length;
    return all == 0 ? 0 : tagsA.intersection(tagsB).length / all;
  }

  String? genreOf(List<String> group, Map<String, Listening> artists) {
    final weight = <String, double>{};
    for (final id in group) {
      final tags = _genres[id] ?? const <String, int>{};
      for (final tag in tags.keys) {
        weight[tag] = (weight[tag] ?? 0) + (artists[id]?.now ?? 0);
      }
    }
    String? best;
    for (final e in weight.entries) {
      if (best == null ||
          TasteProfile._byScore(e.value, weight[best]!, e.key, best) < 0) {
        best = e.key;
      }
    }
    return best;
  }
}
