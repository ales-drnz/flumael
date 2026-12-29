import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter/foundation.dart';

/// What a genre is matched by, whoever wrote its name: "Hip-Hop", "hip hop"
/// and "HipHop" are one, "R&B" and "RnB" too. Empty for a name with no letter
/// or digit in it.
String genreKey(String name) {
  final known = _genreKeys[name];
  if (known != null) return known;
  final words = [
    for (final m in _word.allMatches(_unaccented(name.toLowerCase())))
      if (!_joining.contains(m[0])) m[0]!,
  ];
  final key = words.join();
  // The names of a library are a few hundred; what they fold into is asked
  // for each track of each mix.
  if (_genreKeys.length > 4096) _genreKeys.clear();
  return _genreKeys[name] = _aliases[key] ?? key;
}

final Map<String, String> _genreKeys = {};
final _word = RegExp(r'[\p{L}\p{N}]+', unicode: true);
const _joining = {'and', 'n', 'e', 'und', 'et', 'y'};
const _aliases = {
  'rnb': 'rb',
  'rhythmblues': 'rb',
  'dnb': 'drumbass',
  'hiphoprap': 'hiphop',
  'raphiphop': 'hiphop',
  'electronica': 'electronic',
  'classicalmusic': 'classical',
};

const _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', //
  'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ì': 'i', //
  'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', //
  'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ù': 'u', 'ú': 'u', //
  'û': 'u', 'ü': 'u', 'ý': 'y',
};

String _unaccented(String text) =>
    text.split('').map((c) => _accents[c] ?? c).join();

/// A genre to choose from: every spelling the library has for it, as one.
@immutable
class GenreChoice {
  /// See [genreKey].
  final String key;

  /// The commonest spelling, as the library writes it.
  final String name;

  /// The server's ids, one a spelling, the commonest first.
  final List<String> ids;

  /// Up to four albums of it by different artists, for its picture.
  final List<MediaEntity> covers;

  /// Whether the server has it among what was played or loved.
  final bool known;

  const GenreChoice({
    required this.key,
    required this.name,
    this.ids = const [],
    this.covers = const [],
    this.known = false,
  });
}

/// What a new listener said they like. Said, not heard: `TasteProfile` leans
/// on it while there are few listens, and nothing here is ever a play.
@immutable
class TasteAnswers {
  /// Key ([genreKey]) to name, in the order they were picked.
  final Map<String, String> genres;

  /// With their genres, by which others are found near them.
  final List<MediaEntity> artists;
  final List<MediaEntity> albums;

  /// When they were given again: they count afresh from there on, whatever was
  /// heard before. Null for the first ones.
  final DateTime? since;

  const TasteAnswers({
    this.genres = const {},
    this.artists = const [],
    this.albums = const [],
    this.since,
  });

  static const none = TasteAnswers();

  bool get isEmpty => genres.isEmpty && artists.isEmpty && albums.isEmpty;

  /// Tells one set of answers from another, whatever the order; empty for
  /// none. Kept with the feed made from them.
  String get signature => [
    for (final key in genres.keys.toList()..sort()) 'g:$key',
    for (final id in [for (final a in artists) a.id]..sort()) 'a:$id',
    for (final id in [for (final a in albums) a.id]..sort()) 'r:$id',
    if (since case final since?) 't:${since.millisecondsSinceEpoch}',
  ].join(' ');

  /// The same, given again at [time].
  TasteAnswers again(DateTime time) => TasteAnswers(
    genres: genres,
    artists: artists,
    albums: albums,
    since: time,
  );

  bool hasGenre(String key) => genres.containsKey(key);

  bool has(MediaEntity item) =>
      (item.type == MediaItemType.album ? albums : artists).any(
        (e) => e.id == item.id,
      );

  TasteAnswers toggleGenre(GenreChoice genre) => TasteAnswers(
    genres: hasGenre(genre.key)
        ? {
            for (final e in genres.entries)
              if (e.key != genre.key) e.key: e.value,
          }
        : {...genres, genre.key: genre.name},
    artists: artists,
    albums: albums,
  );

  TasteAnswers toggleArtist(MediaEntity artist) => TasteAnswers(
    genres: genres,
    artists: _toggled(artists, artist),
    albums: albums,
  );

  TasteAnswers toggleAlbum(MediaEntity album) => TasteAnswers(
    genres: genres,
    artists: artists,
    albums: _toggled(albums, album),
  );

  /// With what is in the Library too: whoever chose it said the same thing. A
  /// song counts for its artist. Only the last [most], so that a long Library
  /// does not drown what was answered.
  TasteAnswers withPieces(List<MediaEntity> pieces, {int most = 60}) {
    final artists = {for (final a in this.artists) a.id: a};
    final albums = {for (final a in this.albums) a.id: a};
    for (final p in pieces.reversed.take(most)) {
      switch (p.type) {
        case MediaItemType.artist:
          artists[p.id] ??= p;
        case MediaItemType.album:
          albums[p.id] ??= p;
        case MediaItemType.song:
          if (p.artistId case final id?) {
            artists[id] ??= MediaEntity(
              id: id,
              name: p.artist ?? '',
              type: MediaItemType.artist,
              genres: p.genres,
            );
          }
        case _:
          break;
      }
    }
    return TasteAnswers(
      genres: genres,
      artists: [...artists.values],
      albums: [...albums.values],
      since: since,
    );
  }

  static List<MediaEntity> _toggled(List<MediaEntity> of, MediaEntity item) =>
      of.any((e) => e.id == item.id)
      ? [
          for (final e in of)
            if (e.id != item.id) e,
        ]
      : [...of, item];

  Map<String, dynamic> toJson() => {
    'version': 1,
    'genres': [for (final e in genres.entries) e.value],
    'artists': [for (final a in artists) a.toJson()],
    'albums': [for (final a in albums) a.toJson()],
    'since': ?since?.millisecondsSinceEpoch,
  };

  /// What can be read of [raw]: an entry gone bad costs itself alone.
  static TasteAnswers fromJson(Object? raw) {
    if (raw is! Map<String, dynamic> || raw['version'] != 1) return none;
    List<Object?> list(String name) => switch (raw[name]) {
      final List<Object?> l => l,
      _ => const [],
    };
    List<MediaEntity> items(String name) {
      final out = <MediaEntity>[];
      for (final entry in list(name)) {
        if (entry is! Map<String, dynamic>) continue;
        try {
          out.add(MediaEntity.fromJson(entry));
        } catch (_) {
          // Best effort: the other answers still stand.
        }
      }
      return out;
    }

    return TasteAnswers(
      genres: {
        for (final name in list('genres'))
          if (name is String && genreKey(name).isNotEmpty) genreKey(name): name,
      },
      artists: items('artists'),
      albums: items('albums'),
      since: switch (raw['since']) {
        final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
        _ => null,
      },
    );
  }
}
