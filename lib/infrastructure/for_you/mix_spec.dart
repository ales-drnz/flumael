import 'package:flumael/infrastructure/for_you/day_draw.dart';
import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/for_you/taste_profile.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter/foundation.dart';

/// Where a mix's tracks come from: a description, not a request, so that
/// [MixCatalog] stays pure and what a feed costs is known before it is asked.
/// `CandidateHarvester` runs it.
@immutable
sealed class CandidateSource {
  const CandidateSource();
}

/// Every track by the given artists: one request each.
class ArtistTracksSource extends CandidateSource {
  final List<String> artistIds;
  const ArtistTracksSource(this.artistIds);
}

/// Some tracks of a genre, drawn at random: one request.
class GenreTracksSource extends CandidateSource {
  final String genreId;
  final int limit;
  const GenreTracksSource(this.genreId, {this.limit = 120});
}

/// The newest tracks of the library: enough of them that one large import does
/// not hide all that came before it.
class RecentlyAddedSource extends CandidateSource {
  final int limit;
  const RecentlyAddedSource({this.limit = 500});
}

/// What the server counted as most played: the history of a listener this
/// app has just met.
class TopPlayedSource extends CandidateSource {
  final int limit;
  const TopPlayedSource({this.limit = 150});
}

/// A handful of the library at random, to see what it is made of.
class LibrarySampleSource extends CandidateSource {
  final int limit;
  const LibrarySampleSource({this.limit = 150});
}

/// What kind of mix this is. The names are saved with the feed.
enum MixKind {
  dailyMix,
  heavyRotation,
  rediscover,
  deepCuts,
  freshFinds,
  genre,
}

/// The recipe of one card: where to look, what may enter, and how much of it
/// is new. The ranking is the same for all of them.
@immutable
class MixSpec {
  /// Stable within a server: `daily_mix_1`, `genre_42`. The key of the page
  /// and of the composite cover.
  final String id;

  final MixKind kind;

  /// Data, not a label: saved with the feed.
  final String title;

  /// Why this mix is here, in one line.
  final String? reason;

  final List<CandidateSource> sources;

  /// What may enter at all. A track played yesterday is not a low-scoring
  /// Rediscover, it does not belong there.
  final bool Function(MediaEntity track)? filter;

  /// The share of tracks never heard, or null to take what ranks best.
  final double? newShare;

  /// Whether it is about what the user is into now, or has loved over time.
  final bool now;

  /// Whether a track heard an hour ago may be here: only where being heard
  /// again and again is the point.
  final bool repeats;

  const MixSpec({
    required this.id,
    required this.kind,
    required this.title,
    required this.sources,
    this.reason,
    this.filter,
    this.newShare,
    this.now = true,
    this.repeats = false,
  });
}

/// Which mixes are worth trying for a listener.
///
/// A mix is proposed only when its premise holds, and each answers its own
/// question: what goes together (Daily Mix), what is on repeat, what was
/// left behind, what was never opened, what has just come in. Genres stand in
/// for the Daily Mixes until there are some.
///
/// The order is the order on Home.
abstract final class MixCatalog {
  /// Artists a mix asks for: enough for variety under the builder's cap, few
  /// enough for the requests of a feed.
  static const int _artistsPerMix = 5;

  /// A rotation is a fact, not a draw: its first artists, a few more of them.
  static const int _rotationArtists = 8;

  /// Without a play for this long a track is worth meeting again.
  static const Duration _quietFor = Duration(days: 60);

  /// Tracks that make a rotation or a return, at least: the shortest mix.
  static const int _enoughTracks = 12;

  /// How well a new track has to suit a listener who is known. New to the
  /// library is not enough: under this it is there by chance.
  static const double _leastAppeal = 0.1;

  static List<MixSpec> forProfile(
    TasteProfile profile, {
    required List<MediaEntity> genres,
    required DayDraw draw,
    List<MediaEntity> sample = const [],
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    final byName = <String, List<MediaEntity>>{};
    for (final g in genres) {
      if (genreKey(g.name) case final key when key.isNotEmpty) {
        (byName[key] ??= []).add(g);
      }
    }
    if (profile.isColdStart) {
      return [
        for (final name in _commonGenres(sample))
          if (byName[name] case final genre?)
            _genre(genre, 'A genre your library has plenty of'),
        _freshFinds(profile),
      ];
    }
    final daily = _dailyMixes(profile, byName, draw);
    final covered = {for (final c in profile.clusters) c.genre};
    // Without listens the other mixes have little to go by, and a third
    // genre is a better answer to what was picked than an empty Home.
    final places = profile.fewListens ? 3 : 2;
    final named = [
      for (final key
          in profile
              .topGenres()
              .where((g) => byName.containsKey(g) && !covered.contains(g))
              .take(places - daily.length.clamp(0, places)))
        _genre(byName[key]!, switch (profile) {
          TasteProfile(fewListens: false) =>
            'One of the genres you listen to most',
          TasteProfile(:final answers) when answers.hasGenre(key) =>
            'One of the genres you chose',
          _ => 'A genre close to what you chose',
        }, newShare: profile.fewListens ? null : profile.newShare),
    ];
    return [
      ...daily,
      ...named,
      // One artist picked and nothing else: no worse off than who passed.
      if (profile.fewListens && daily.length + named.length < 2)
        for (final key in _commonGenres(sample))
          if (byName[key] case final genre?
              when named.every((m) => m.id != 'genre_${genre.first.id}'))
            _genre(genre, 'A genre your library has plenty of'),
      ?_heavyRotation(profile),
      ?_deepCuts(profile, draw),
      ?_rediscover(profile, clock, draw),
      _freshFinds(profile),
    ];
  }

  static List<MixSpec> _dailyMixes(
    TasteProfile profile,
    Map<String, List<MediaEntity>> genres,
    DayDraw draw,
  ) => [
    for (final (i, cluster) in profile.clusters.indexed)
      MixSpec(
        id: 'daily_mix_${i + 1}',
        kind: MixKind.dailyMix,
        title: 'Daily Mix ${i + 1}',
        reason: cluster.topArtistNames.isEmpty
            ? null
            : 'Built around ${_joinNames(cluster.topArtistNames)}',
        sources: [
          ArtistTracksSource(
            _draw(cluster.artistIds, (id) => profile.artists[id]!.now, draw),
          ),
          // The way in for artists never heard.
          ..._genreSources(genres[cluster.genre] ?? const []),
        ],
        newShare: profile.newShare,
      ),
  ];

  static MixSpec _genre(
    List<MediaEntity> spellings,
    String reason, {
    double? newShare,
  }) => MixSpec(
    id: 'genre_${spellings.first.id}',
    kind: MixKind.genre,
    title: spellings.first.name,
    reason: reason,
    sources: _genreSources(spellings),
    newShare: newShare,
  );

  /// One request a spelling, three at most.
  static List<CandidateSource> _genreSources(List<MediaEntity> spellings) => [
    for (final g in spellings.take(3)) GenreTracksSource(g.id),
  ];

  /// Tracks heard at least twice in the last month.
  static MixSpec? _heavyRotation(TasteProfile profile) {
    final onRepeat = {
      for (final e in profile.tracks.entries)
        if (e.value.lately >= 2) e.key: e.value,
    };
    if (onRepeat.length < _enoughTracks) return null;
    final mass = _massByArtist(onRepeat.values, (l) => l.now);
    final artists = mass.keys.toList()
      ..sort((a, b) {
        final c = mass[b]!.compareTo(mass[a]!);
        return c != 0 ? c : a.compareTo(b);
      });
    return MixSpec(
      id: 'heavy_rotation',
      kind: MixKind.heavyRotation,
      title: 'Heavy Rotation',
      reason: 'What you have had on repeat lately',
      sources: [ArtistTracksSource(artists.take(_rotationArtists).toList())],
      filter: (track) => onRepeat.containsKey(track.id),
      repeats: true,
    );
  }

  /// Tracks heard more than once and not for two months.
  static MixSpec? _rediscover(
    TasteProfile profile,
    DateTime clock,
    DayDraw draw,
  ) {
    final before = clock.subtract(_quietFor);
    final quiet = {
      for (final e in profile.tracks.entries)
        if (e.value.listens >= 2 && e.value.last.isBefore(before))
          e.key: e.value,
    };
    if (quiet.length < _enoughTracks) return null;
    final mass = _massByArtist(quiet.values, (l) => l.ever);
    return MixSpec(
      id: 'rediscover',
      kind: MixKind.rediscover,
      title: 'Rediscover',
      reason: 'You loved these once and have not played them in a while',
      sources: [
        ArtistTracksSource(_draw(mass.keys.toList(), (id) => mass[id]!, draw)),
      ],
      filter: (track) => quiet.containsKey(track.id),
      now: false,
    );
  }

  static MixSpec? _deepCuts(TasteProfile profile, DayDraw draw) {
    final loved = profile.topArtists(now: false);
    if (loved.length < 4) return null;
    return MixSpec(
      id: 'deep_cuts',
      kind: MixKind.deepCuts,
      title: 'Deep Cuts',
      reason: 'Tracks by artists you love that you have never played',
      sources: [
        ArtistTracksSource(
          _draw(loved, (id) => profile.artists[id]!.ever, draw),
        ),
      ],
      filter: (track) => !profile.isHeard(track),
      now: false,
    );
  }

  static MixSpec _freshFinds(TasteProfile profile) => MixSpec(
    id: 'fresh_finds',
    kind: MixKind.freshFinds,
    title: 'Fresh Finds',
    reason: 'Recently added to your library, picked to match your taste',
    sources: const [RecentlyAddedSource()],
    filter: switch (profile) {
      // Nothing to go by.
      TasteProfile(isColdStart: true) => (track) => !profile.isHeard(track),
      // With answers and no listens to rank by, what is unlike all of them
      // would come in as well as anything: it has to share a genre at least.
      TasteProfile(fewListens: true) =>
        (track) => !profile.isHeard(track) && profile.appeal(track) > 0,
      _ =>
        (track) =>
            !profile.isHeard(track) &&
            profile.appeal(track, now: false) >= _leastAppeal,
    },
    now: false,
  );

  /// The two genres most common in [sample].
  static List<String> _commonGenres(List<MediaEntity> sample) {
    final count = <String, int>{};
    for (final track in sample) {
      for (final genre in track.genres) {
        final key = genreKey(genre);
        if (key.isEmpty) continue;
        count[key] = (count[key] ?? 0) + 1;
      }
    }
    final names = count.keys.toList()
      ..sort((a, b) {
        final c = count[b]!.compareTo(count[a]!);
        return c != 0 ? c : a.compareTo(b);
      });
    return names.take(2).toList();
  }

  /// What [weigh] says of [tracks], summed by artist.
  static Map<String, double> _massByArtist(
    Iterable<Listening> tracks,
    double Function(Listening) weigh,
  ) {
    final mass = <String, double>{};
    for (final l in tracks) {
      final id = l.artistId;
      if (id != null) mass[id] = (mass[id] ?? 0) + weigh(l);
    }
    return mass;
  }

  /// [_artistsPerMix] of [ids], today's draw by [weight]: the
  /// favourites come up most days, the others now and then.
  static List<String> _draw(
    List<String> ids,
    double Function(String) weight,
    DayDraw draw,
  ) {
    final keyed = [
      for (final id in ids) (id, weight(id) * draw.factor(id, 0.5)),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final (id, _) in keyed.take(_artistsPerMix)) id];
  }

  static String _joinNames(List<String> names) => names.length < 2
      ? names.join()
      : '${names.take(names.length - 1).join(', ')} and ${names.last}';
}
