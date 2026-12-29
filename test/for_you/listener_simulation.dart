// Made-up listeners over a made-up library, to measure For You against what
// they go on to play. Everything is drawn from seeds: the same numbers on
// every run and machine.
//
// A listener here does not know the engine's model: they like artists by a
// hidden table, have moods, fall back on what they know or try something new,
// play records through, skip what they do not like and, some of them, change
// taste. It stays an invention, good to compare two engines and to catch one
// that breaks, not to say how a real person would rate a mix.

import 'dart:math';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/play_event.dart';

import '../helpers/fake_music_service.dart';

final simulationEnd = DateTime(2026, 8, 24, 4);

const _genreNames = [
  'Ambient', 'Blues', 'Classical', 'Electronic', 'Folk', 'Hip Hop', //
  'Jazz', 'Metal', 'Pop', 'Punk', 'Rock', 'Soul',
];

class SimTrack {
  final MediaEntity entity;
  final int artist;
  final int genre;

  /// How good it is, whoever listens: 0.4 to 1.
  final double worth;

  /// Its place in the order the library was filled.
  final int added;

  /// Its place in [SimLibrary.tracks], where a record is in one piece.
  final int place;

  SimTrack(
    this.entity,
    this.artist,
    this.genre,
    this.worth,
    this.added,
    this.place,
  );
}

class SimLibrary {
  final List<SimTrack> tracks = [];
  final Map<String, SimTrack> byId = {};
  final int artists;

  /// The kinds of music a listener's moods are made of.
  final List<String> genreNames;

  /// Of each artist, where the library was made to say so: how well known
  /// they are, 0 to 1, and the scene they belong to.
  final List<double> fame = [];
  final List<int> scene = [];

  /// How much of liking an artist is liking their scene.
  final double sceneWeight;

  /// A larger and untidier library, to ask questions of: genres of very
  /// different sizes, each with four scenes that only some records name,
  /// spellings of the same word, catch-alls, records with no genre, and
  /// artists with from one album to a dozen.
  ///
  /// [famousHaveMore] is how much the number of an artist's albums owes to
  /// their fame, the rest being chance: nobody knows it of a real library.
  SimLibrary.untidy({
    this.artists = 900,
    int seed = 1,
    this.sceneWeight = 0.6,
    double famousHaveMore = 0.6,
    bool tagged = true,
  }) : genreNames = _broad {
    final random = Random(seed);
    // The second genre half as large as the first, and so on more gently.
    final sizes = [for (var i = 0; i < _broad.length; i++) 1 / (i + 2)];
    final whole = sizes.reduce((a, b) => a + b);
    for (var a = 0; a < artists; a++) {
      var at = random.nextDouble() * whole;
      var genre = 0;
      while (genre < sizes.length - 1 && (at -= sizes[genre]) > 0) {
        genre++;
      }
      final own = random.nextInt(4);
      final fame0 = pow(random.nextDouble(), 2).toDouble();
      fame.add(fame0);
      scene.add(genre * 4 + own);
      final much =
          famousHaveMore * fame0 +
          (1 - famousHaveMore) * pow(random.nextDouble(), 2);
      final spelling = _spellings[genre];
      final broad = spelling[random.nextInt(spelling.length)];
      final year = 1965 + random.nextInt(50);
      for (var al = 0; al < 1 + (much * 11).round(); al++) {
        final added = random.nextInt(1 << 20);
        final kind = random.nextDouble();
        final genres = [
          if (tagged && kind < 0.82) broad,
          if (tagged && kind > 0.92) 'Other',
          if (tagged && kind < 0.82 && random.nextDouble() < 0.45)
            '${_sceneWords[own]} ${_broad[genre]}',
        ];
        for (var t = 0; t < 8 + random.nextInt(5); t++) {
          final id = 'a$a-$al-$t';
          final track = SimTrack(
            MediaEntity(
              id: id,
              name: '${random.nextInt(1 << 20)} $id',
              type: MediaItemType.song,
              artist: 'Artist $a',
              artistId: 'a$a',
              album: 'Album $a-$al',
              albumId: 'a$a-$al',
              genres: genres,
              productionYear: year + al * 2,
            ),
            a,
            genre,
            0.4 + 0.6 * random.nextDouble(),
            added,
            tracks.length,
          );
          tracks.add(track);
          byId[id] = track;
        }
      }
    }
  }

  static const _broad = [
    'Rock', 'Pop', 'Electronic', 'Jazz', 'Hip Hop', 'Metal', 'Classical', //
    'Folk', 'R&B', 'Punk', 'Ambient', 'Blues', 'Reggae', 'Country',
  ];
  static const _spellings = [
    ['Rock'], ['Pop'], ['Electronic', 'Electronica'], ['Jazz'], //
    ['Hip Hop', 'Hip-Hop', 'hiphop'], ['Metal'], ['Classical'], ['Folk'], //
    ['R&B', 'RnB'], ['Punk'], ['Ambient'], ['Blues'], ['Reggae'], ['Country'],
  ];
  static const _sceneWords = ['Classic', 'Indie', 'Modern', 'Experimental'];

  /// Every album once, as a server lists it.
  late final Map<String, List<SimTrack>> albums = () {
    final out = <String, List<SimTrack>>{};
    for (final t in tracks) {
      (out[t.entity.albumId!] ??= []).add(t);
    }
    return out;
  }();

  SimLibrary({this.artists = 150, int seed = 1, int maxAlbums = 4})
    : genreNames = _genreNames,
      sceneWeight = 0 {
    final random = Random(seed);
    for (var a = 0; a < artists; a++) {
      final genre = random.nextInt(_genreNames.length);
      final second = random.nextInt(_genreNames.length);
      final year = 1965 + random.nextInt(55);
      for (var al = 0; al < 1 + random.nextInt(maxAlbums); al++) {
        final added = random.nextInt(1 << 20);
        for (var t = 0; t < 8 + random.nextInt(5); t++) {
          final id = 'a$a-$al-$t';
          final track = SimTrack(
            MediaEntity(
              id: id,
              name: '${random.nextInt(1 << 20)} $id',
              type: MediaItemType.song,
              artist: 'Artist $a',
              artistId: 'a$a',
              albumId: 'a$a-$al',
              genres: [
                _genreNames[genre],
                if (random.nextInt(4) == 0) _genreNames[second],
              ],
              productionYear: year + al * 3,
            ),
            a,
            genre,
            0.4 + 0.6 * random.nextDouble(),
            added,
            tracks.length,
          );
          tracks.add(track);
          byId[id] = track;
        }
      }
    }
  }
}

/// How somebody listens.
class Habit {
  /// Genres they care for, by mood: a session has one mood.
  final int moods;
  final int genresPerMood;

  /// How often they go for something they never heard.
  final double tries;

  /// How often a record is played on once started.
  final double playsOn;

  /// Plays from the whole library at random, and skips.
  final bool shuffles;

  /// Changes genres halfway.
  final bool drifts;

  const Habit({
    this.moods = 2,
    this.genresPerMood = 2,
    this.tries = 0.2,
    this.playsOn = 0.4,
    this.shuffles = false,
    this.drifts = false,
  });

  static const all = [
    // Faithful.
    Habit(moods: 1, tries: 0.04),
    // An explorer.
    Habit(moods: 3, genresPerMood: 3, tries: 0.55),
    // One of many moods.
    Habit(moods: 3, genresPerMood: 1),
    // A drifter.
    Habit(drifts: true),
    // A shuffler.
    Habit(tries: 0.3, playsOn: 0, shuffles: true),
  ];
}

class SimListener {
  final SimLibrary library;
  final Habit habit;
  final Random _random;
  late final List<double> _artistLike;
  late List<Set<int>> _moods;
  late final List<Set<int>> _laterMoods;

  final List<PlayEvent> events = [];
  final Map<String, int> serverPlays = {};
  final Map<String, DateTime> serverLast = {};

  /// How much they feel like hearing again each track they know.
  final Map<SimTrack, double> _known = {};

  SimListener(this.library, this.habit, {int seed = 7})
    : _random = Random(seed) {
    // Uneven, as it is: a few loved, most so-so.
    _artistLike = [
      for (var i = 0; i < library.artists; i++)
        pow(_random.nextDouble(), 2).toDouble(),
    ];
    if (library.sceneWeight > 0) {
      final scenes = [
        for (var i = 0; i < library.genreNames.length * 4; i++)
          pow(_random.nextDouble(), 2).toDouble(),
      ];
      final share = library.sceneWeight;
      for (var i = 0; i < library.artists; i++) {
        _artistLike[i] =
            share * scenes[library.scene[i]] + (1 - share) * _artistLike[i];
      }
    }
    final genres = [for (var i = 0; i < library.genreNames.length; i++) i]
      ..shuffle(_random);
    Set<int> mood(int i) => {
      for (var j = 0; j < habit.genresPerMood; j++)
        genres[(i * habit.genresPerMood + j) % genres.length],
    };
    _moods = [for (var i = 0; i < habit.moods; i++) mood(i)];
    _laterMoods = [for (var i = 0; i < habit.moods; i++) mood(i + habit.moods)];
  }

  /// The truth the engine never sees: how likely this listener is to hear
  /// [id] through, in the mood for it.
  double liking(String id) {
    final t = library.byId[id]!;
    final fits = _moods.any((m) => m.contains(t.genre));
    final like = _artistLike[t.artist] * t.worth;
    return fits ? 0.3 + 0.7 * like : 0.3 * like;
  }

  /// Whether they care for a kind of music at all.
  bool caresFor(int genre) => _moods.any((m) => m.contains(genre));

  /// How they feel about an artist, their songs aside.
  double likingOfArtist(int artist, int genre) => caresFor(genre)
      ? 0.3 + 0.7 * _artistLike[artist]
      : 0.3 * _artistLike[artist];

  /// How likely they are to hear through a song of [albumId].
  double likingOfAlbum(String albumId) {
    final of = library.albums[albumId]!;
    return of.fold(0.0, (s, t) => s + liking(t.entity.id)) / of.length;
  }

  /// Listens for [days] days up to [until], [perDay] plays a day.
  void listen({
    required DateTime until,
    required int days,
    required double perDay,
  }) {
    final start = until.subtract(Duration(days: days));
    var owed = 0.0;
    for (var d = 0; d < days; d++) {
      if (habit.drifts && d == days ~/ 2 && days > 30) _moods = _laterMoods;
      owed += perDay;
      final sessions = owed > 12 ? 2 : 1;
      final plays = owed.floor();
      owed -= plays;
      for (var s = 0; s < sessions; s++) {
        _session(
          start.add(Duration(days: d, hours: 5 + s * 10)),
          plays ~/ sessions,
        );
      }
    }
  }

  void _session(DateTime at, int plays) {
    final mood = _moods[_random.nextInt(_moods.length)];
    // A small library may have nothing for a mood: then anything goes.
    final any =
        habit.shuffles || library.tracks.every((t) => !mood.contains(t.genre));
    bool fits(SimTrack t) => any || mood.contains(t.genre);
    final inMood = library.tracks.where(fits).toList();
    final known = _known.keys.where(fits).toList();
    var clock = at;
    SimTrack? previous;
    for (var i = 0; i < plays; i++) {
      SimTrack? next;
      if (previous != null && _random.nextDouble() < habit.playsOn) {
        // The next track of the same record.
        final after = library.tracks.elementAtOrNull(previous.place + 1);
        if (after?.entity.albumId == previous.entity.albumId) next = after;
      }
      if (next == null) {
        final tries = known.length < 8 || _random.nextDouble() < habit.tries;
        next = tries
            // A sleeve tells something of an artist, not of a track.
            ? _draw(inMood, (t) => 0.1 + _artistLike[t.artist])
            : _draw(known, (t) => _known[t]!);
      }
      final id = next.entity.id;
      final like = liking(id);
      final through = _random.nextDouble() < 0.25 + 0.75 * like;
      final skipped = !through && _random.nextDouble() < 0.7;
      const length = 220000;
      final playedMs = through
          ? length
          : skipped
          ? 15000
          : 40000 + _random.nextInt(100000);
      // What they come back to: what they liked, fading as they tire of it.
      if (!_known.containsKey(next)) known.add(next);
      _known[next] = through ? (_known[next] ?? 0) * 0.9 + like * like : 0.01;
      events.add(
        PlayEvent(
          trackId: id,
          albumId: next.entity.albumId,
          artistId: next.entity.artistId,
          artistName: next.entity.artist,
          genres: next.entity.genres,
          productionYear: next.entity.productionYear,
          startedAt: clock,
          playedMs: playedMs,
          durationMs: length,
          completed: through,
          skipped: skipped,
        ),
      );
      if (through) {
        serverPlays[id] = (serverPlays[id] ?? 0) + 1;
        serverLast[id] = clock;
      }
      clock = clock.add(Duration(milliseconds: playedMs));
      previous = skipped ? null : next;
    }
  }

  SimTrack _draw(List<SimTrack> from, double Function(SimTrack) weight) {
    var left = _random.nextDouble() * from.fold(0.0, (s, t) => s + weight(t));
    for (final t in from) {
      left -= weight(t);
      if (left <= 0) return t;
    }
    return from.last;
  }

  /// The server as it stands now, with its play counts.
  SimServer server({bool counts = true, bool bareAlbums = false}) => SimServer(
    library,
    counts ? {...serverPlays} : const {},
    counts ? {...serverLast} : const {},
    bareAlbums: bareAlbums,
  );
}

/// A library that answers what For You asks, and counts the requests.
class SimServer extends FakeMusicService {
  final SimLibrary library;
  final Map<String, int> _plays;
  final Map<String, DateTime> _last;
  int requests = 0;

  SimServer(this.library, this._plays, this._last, {this.bareAlbums = false});

  late final List<(SimTrack, MediaEntity)> _all = [
    for (final t in library.tracks)
      (
        t,
        t.entity.copyWith(
          playCount: _plays[t.entity.id] ?? 0,
          lastPlayedAt: _last[t.entity.id],
        ),
      ),
  ]..sort((a, b) => a.$2.name.compareTo(b.$2.name));

  List<MediaEntity> _sorted(
    Iterable<(SimTrack, MediaEntity)> from,
    SortField? by,
    int limit,
  ) {
    requests++;
    final list = from.toList();
    switch (by) {
      case SortField.dateAdded:
        list.sort((a, b) => b.$1.added.compareTo(a.$1.added));
      case SortField.playCount:
        list.sort((a, b) => b.$2.playCount!.compareTo(a.$2.playCount!));
      case SortField.random:
        list.shuffle(Random(requests));
      default:
    }
    return [for (final (_, e) in list.take(limit)) e];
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
  }) async => _sorted(isFavorite ? const [] : _all, sortBy, limit);

  @override
  Future<List<MediaEntity>> getArtistTracks(String artistId) async =>
      _sorted(_all.where((t) => t.$2.artistId == artistId), null, 1000);

  @override
  Future<List<MediaEntity>> getGenreTracks(
    String genreId, {
    int startIndex = 0,
    int limit = 100,
    SortField? sortBy,
    bool descending = false,
  }) async =>
      _sorted(_all.where((t) => t.$2.genres.contains(genreId)), sortBy, limit);

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) async {
    requests++;
    return [
      for (final name in {
        ..._genreNames.where((_) => library.genreNames == _genreNames),
        for (final t in library.tracks) ...t.entity.genres,
      })
        MediaEntity(id: name, name: name, type: MediaItemType.genre),
    ];
  }

  /// Whether albums come without their genres, as from a share.
  final bool bareAlbums;

  late final List<(SimTrack, MediaEntity)> _albumList = [
    for (final of in library.albums.values)
      (
        of.first,
        MediaEntity(
          id: of.first.entity.albumId!,
          name: of.first.entity.album ?? of.first.entity.albumId!,
          type: MediaItemType.album,
          artist: of.first.entity.artist,
          artistId: of.first.entity.artistId,
          genres: of.first.entity.genres,
          childCount: of.length,
          playCount: of.fold<int>(0, (s, t) => s + (_plays[t.entity.id] ?? 0)),
        ),
      ),
  ];

  List<MediaEntity> _asListed(List<MediaEntity> albums) => bareAlbums
      ? [for (final a in albums) a.copyWith(genres: const [])]
      : albums;

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async =>
      _asListed(_sorted(isFavorite ? const [] : _albumList, sortBy, limit));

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
  }) async {
    requests++;
    return const [];
  }

  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async => _asListed(
    _sorted(_albumList.where((a) => a.$2.artistId == artistId), sortBy, limit),
  );

  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async => _asListed(
    _sorted(
      _albumList.where((a) => a.$2.genres.contains(genreId)),
      sortBy,
      limit,
    ),
  );
}

/// What a feed is worth to the listener it was made for.
class FeedScore {
  final int mixes;

  /// The share of its tracks played in the weeks that followed. Those the
  /// listener found by themselves: nobody showed them the feed.
  final double hits;

  /// How likely they would hear its tracks through, by their hidden taste.
  final double liking;

  /// The same, of the tracks never heard: the ones hits cannot judge.
  final double likingOfNew;

  /// Different artists in a mix, and the share of its first one.
  final double artistsPerMix;
  final double topArtistShare;

  /// The share of a mix that another mix has too.
  final double overlap;

  final double neverHeard;

  FeedScore(
    List<List<MediaEntity>> feed,
    SimListener listener, {
    required Set<String> heardBefore,
    required Set<String> playedAfter,
  }) : this._(
         feed,
         [for (final mix in feed) ...mix],
         listener,
         heardBefore,
         playedAfter,
       );

  FeedScore._(
    List<List<MediaEntity>> feed,
    List<MediaEntity> all,
    SimListener listener,
    Set<String> heardBefore,
    Set<String> playedAfter,
  ) : mixes = feed.length,
      hits = _share(all, (t) => playedAfter.contains(t.id)),
      liking = _mean([for (final t in all) listener.liking(t.id)]),
      likingOfNew = _mean([
        for (final t in all)
          if (!heardBefore.contains(t.id)) listener.liking(t.id),
      ]),
      artistsPerMix = _mean([
        for (final mix in feed)
          {for (final t in mix) t.artistId}.length.toDouble(),
      ]),
      topArtistShare = _mean([
        for (final mix in feed)
          [
                for (final a in {for (final t in mix) t.artistId})
                  mix.where((t) => t.artistId == a).length,
              ].reduce(max) /
              mix.length,
      ]),
      overlap = _mean([
        for (final (i, mix) in feed.indexed)
          _share(mix, (t) {
            for (final (j, other) in feed.indexed) {
              if (i != j && other.any((o) => o.id == t.id)) return true;
            }
            return false;
          }),
      ]),
      neverHeard = _share(all, (t) => !heardBefore.contains(t.id));

  static double _share(List<MediaEntity> of, bool Function(MediaEntity) test) =>
      of.isEmpty ? 0 : of.where(test).length / of.length;

  static double _mean(List<double> of) =>
      of.isEmpty ? 0 : of.reduce((a, b) => a + b) / of.length;
}

/// The share of [after]'s tracks that [before] did not have, over the mixes
/// both have.
double feedChange(
  Map<String, List<MediaEntity>> before,
  Map<String, List<MediaEntity>> after,
) {
  final shares = [
    for (final e in after.entries)
      if (before[e.key] case final old?)
        FeedScore._share(e.value, (t) => old.every((o) => o.id != t.id)),
  ];
  return FeedScore._mean(shares);
}
