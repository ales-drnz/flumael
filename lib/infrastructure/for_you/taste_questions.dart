import 'dart:math' as math;

import 'package:flumael/infrastructure/for_you/day_draw.dart';
import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';

/// What to ask a new listener, and in what order: genres, then artists, then
/// albums, each calibrated by the answers before it.
///
/// Pure: it knows the part of the library it was given ([addGenres],
/// [addAlbums], [addTracks]) and never asks. `TasteSurvey` does.
///
/// - **Recognisable** is the first quality of a question: an artist nobody
///   knows teaches nothing. A private library has no charts, so what stands in
///   for them is what was played or loved on the server and, without that, how
///   many of an artist's albums somebody cared to put there.
/// - **Near** is by shared tags alone, a rare one worth more than a common
///   one: the only likeness that every kind of server can tell.
/// - What was shown and passed over is not held against it. Most of it was
///   simply not known.
class TasteQuestions {
  /// Genres worth offering, at most: past these they are crumbs.
  static const int maxGenres = 30;

  final DayDraw _draw;
  final Map<String, _Genre> _genres = {};
  final Map<String, _Album> _albums = {};
  final Map<String, _Artist> _artists = {};

  /// [draw] breaks ties: the same questions if the setup is opened again.
  TasteQuestions({required DayDraw draw}) : _draw = draw;

  // ───────────────────────────────────────────────────────────────────────
  // What is known of the library
  // ───────────────────────────────────────────────────────────────────────

  /// The server's list of genres: the ids to ask by, and the sizes where it
  /// tells them.
  void addGenres(Iterable<MediaEntity> directory) {
    for (final g in directory) {
      final key = genreKey(g.name);
      if (!_isGenre(key)) continue;
      (_genres[key] ??= _Genre()).spellings.add((
        id: g.id,
        name: g.name,
        albums: g.childCount ?? 0,
      ));
    }
  }

  /// Albums met anywhere. [under] is the genre they were asked by, for the
  /// servers that list albums without their tags.
  void addAlbums(Iterable<MediaEntity> albums, {String? under}) {
    for (final a in albums) {
      final artistId = a.artistId;
      if (artistId == null || !_isArtist(a.artist)) continue;
      final album = _albums[a.id] ??= _Album(a);
      final artist = _artists[artistId] ??= _Artist(artistId, a.artist!);
      artist.albums.add(a.id);
      for (final name in [...a.genres, ?under]) {
        final key = genreKey(name);
        if (!_isGenre(key)) continue;
        if (album.tags.add(key)) {
          (_genres[key] ??= _Genre()).albums.add(a.id);
          artist.tags[key] = (artist.tags[key] ?? 0) + 1;
        }
        final spelt = (_genres[key] ??= _Genre()).spelt;
        spelt[name] = (spelt[name] ?? 0) + 1;
      }
      final known = _knownOf(a);
      album.known = math.max(album.known, known);
      artist.known = math.max(artist.known, known);
    }
  }

  /// Tracks as albums: for a server whose albums come without tags, and for
  /// what was played most.
  void addTracks(Iterable<MediaEntity> tracks) {
    final byAlbum = <String, List<MediaEntity>>{};
    for (final t in tracks) {
      if (t.albumId case final id?) (byAlbum[id] ??= []).add(t);
    }
    addAlbums([
      for (final e in byAlbum.entries)
        MediaEntity(
          id: e.key,
          name: e.value.first.album ?? e.value.first.name,
          type: MediaItemType.album,
          artist: e.value.first.artist,
          artistId: e.value.first.artistId,
          artworkVersion: e.value.first.artworkVersion,
          productionYear: e.value.first.productionYear,
          genres: {for (final t in e.value) ...t.genres}.toList(),
          playCount: e.value.fold<int>(0, (s, t) => s + (t.playCount ?? 0)),
        ),
    ]);
  }

  /// An artist marked as loved, met before or not.
  void addFavouriteArtists(Iterable<MediaEntity> artists) {
    for (final a in artists) {
      if (!_isArtist(a.name)) continue;
      final artist = _artists[a.id] ??= _Artist(a.id, a.name);
      artist.known = math.max(artist.known, _loved);
    }
  }

  /// Every album met, with the tags it was found to have.
  List<MediaEntity> get pool => [
    for (final a in _albums.values) a.entity.copyWith(genres: _names(a.tags)),
  ];

  /// Whether any album so far carries a genre.
  bool get hasTags => _albums.values.any((a) => a.tags.isNotEmpty);

  /// Whether anything is known of the artist called [id].
  bool knows(String id) => _artists[id]?.albums.isNotEmpty ?? false;

  /// How many artists were met.
  int get artistCount => _artists.length;

  /// How many artists were played or loved.
  int get knownArtists => _artists.values.where((a) => a.known > 0).length;

  // ───────────────────────────────────────────────────────────────────────
  // Genres
  // ───────────────────────────────────────────────────────────────────────

  /// The genres in the order to offer them: the listener's own first, then
  /// the largest, each worth less for what it repeats of those before it.
  List<GenreChoice> genres() {
    final sized = _genres.values.any((g) => g.albums.isNotEmpty);
    // On a large library one album in a sample is chance; on a small one it
    // is all there is.
    final least = _albums.length < 60 ? 1 : 2;
    final left = {
      for (final e in _genres.entries)
        // Without an id nothing more can be asked of it.
        if (e.value.spellings.isNotEmpty &&
            (!sized || _artistsOf(e.value) >= least))
          e.key: e.value,
    };
    final known = <String, double>{};
    for (final a in _artists.values) {
      if (a.known <= 0) continue;
      for (final tag in a.tags.keys) {
        known[tag] = (known[tag] ?? 0) + a.known;
      }
    }
    final most = known.values.fold(0.0, math.max);
    bool isKnown(String key) => most > 0 && (known[key] ?? 0) >= most * 0.15;

    final out = <String>[];
    while (left.isNotEmpty && out.length < maxGenres) {
      String? best;
      var top = -1.0;
      for (final e in left.entries) {
        var score = math.sqrt(1 + _sizeOf(e.value));
        if (isKnown(e.key)) score *= 10 * (1 + known[e.key]! / most);
        for (final before in out) {
          score *= 1 - 0.7 * _repeats(e.key, before);
        }
        if (score > top || (score == top && e.key.compareTo(best!) < 0)) {
          (best, top) = (e.key, score);
        }
      }
      out.add(best!);
      left.remove(best);
    }
    return [
      for (final key in out)
        GenreChoice(
          key: key,
          name: _names([key]).single,
          ids: _genres[key]!.ids,
          covers: _coversOf(_genres[key]!),
          known: isKnown(key),
        ),
    ];
  }

  int _artistsOf(_Genre g) =>
      {for (final id in g.albums) _albums[id]!.entity.artistId}.length;

  double _sizeOf(_Genre g) => math.max(
    g.albums.length.toDouble(),
    // The share of the whole that the server's count is, in the sample's own
    // measure, or a counted genre would dwarf the others.
    _genres.values.any((o) => o.albums.isNotEmpty) ? 0 : g.counted.toDouble(),
  );

  /// How much of [key] was already offered as [before], 0 to 1: the albums it
  /// shares, or the kind of music they are both called.
  double _repeats(String key, String before) {
    final a = _genres[key]!.albums, b = _genres[before]!.albums;
    final shared = a.isEmpty || b.isEmpty
        ? 0.0
        : a.intersection(b).length / math.min(a.length, b.length);
    final sameKind =
        key.length > 3 &&
        before.length > 3 &&
        (key.endsWith(before) || before.endsWith(key) || _kin(key, before));
    return math.max(shared, sameKind ? 0.6 : 0);
  }

  /// "Indie Rock" and "Hard Rock": the last word is the kind.
  bool _kin(String a, String b) {
    final x = _kind(a), y = _kind(b);
    return x != null && x == y;
  }

  String? _kind(String key) {
    final words = _names([key]).single.toLowerCase().split(RegExp(r'[\s\-/]+'));
    return words.length < 2 ? null : words.last;
  }

  List<MediaEntity> _coversOf(_Genre g) {
    final artists = <String?>{};
    final ranked = [for (final id in g.albums) _albums[id]!]
      ..sort((a, b) => _byWorth(b, a));
    return [
      for (final a in ranked)
        if (artists.length < 4 && artists.add(a.entity.artistId)) a.entity,
    ];
  }

  // ───────────────────────────────────────────────────────────────────────
  // Artists
  // ───────────────────────────────────────────────────────────────────────

  /// The next [count] artists to show, never one of [shown].
  ///
  /// The first are an equal share of each picked genre (of the library's own,
  /// if none was), the most recognisable first. After a pick they take turns:
  /// one near what was picked, one from the genre shown least, one unlike
  /// anything shown. With [near], who goes with that artist comes first.
  List<MediaEntity> artists(
    TasteAnswers answers, {
    Set<String> shown = const {},
    int count = 18,
    String? near,
  }) {
    final seen = {...shown, for (final a in answers.artists) a.id};
    final groups = _groups(answers);
    final on = [for (final id in seen) ?_artists[id]];
    final picked = [for (final a in answers.artists) ?_artists[a.id]];
    final left = [
      for (final a in _artists.values)
        if (!seen.contains(a.id) && a.albums.isNotEmpty) a,
    ];
    final out = <_Artist>[];

    _Artist? best(double Function(_Artist) score) {
      _Artist? at;
      var top = 0.0;
      for (final a in left) {
        final s = score(a) * _worth(a);
        if (s > top) (at, top) = (a, s);
      }
      return at;
    }

    _Artist? ofGroups() {
      final order = [...groups]
        ..sort((a, b) {
          int shownOf(String g) =>
              [...on, ...out].where((x) => x.tags.containsKey(g)).length;
          return shownOf(a).compareTo(shownOf(b));
        });
      for (final g in order) {
        final a = best((x) => x.tags.containsKey(g) ? 1 : 0);
        if (a != null) return a;
      }
      return groups.isEmpty ? best((_) => 1) : null;
    }

    bool inGroups(_Artist a) =>
        answers.genres.isEmpty || groups.any(a.tags.containsKey);
    for (var i = 0; out.length < count && left.isNotEmpty; i++) {
      final beside = switch (_artists[near]) {
        final _Artist to => best((a) => _near(a.tags, to.tags)),
        null => null,
      };
      final next =
          beside ??
          (picked.isEmpty
              ? ofGroups()
              : switch (i % 3) {
                  // The last picks lead: that is what was just said.
                  0 => best(
                    (a) => picked.reversed.indexed.fold(
                      0,
                      (s, p) => s + _near(a.tags, p.$2.tags) / (1 + p.$1),
                    ),
                  ),
                  1 => ofGroups(),
                  _ => best((a) {
                    if (!inGroups(a)) return 0;
                    final alike = [
                      ...on,
                      ...out,
                    ].fold(0.0, (m, o) => math.max(m, _near(a.tags, o.tags)));
                    return 1.05 - alike;
                  }),
                });
      // Nothing in the genres picked is left: the rest of the library is no
      // answer to what was asked.
      final a = next ?? ofGroups();
      if (a == null) break;
      out.add(a);
      left.remove(a);
    }
    return [for (final a in out) _entity(a)];
  }

  /// The genres to share a wall among.
  List<String> _groups(TasteAnswers answers) => answers.genres.isNotEmpty
      ? [
          for (final key in answers.genres.keys)
            if (_genres.containsKey(key)) key,
        ]
      : [for (final g in genres().take(8)) g.key];

  MediaEntity _entity(_Artist a) => MediaEntity(
    id: a.id,
    name: a.name,
    type: MediaItemType.artist,
    genres: _names(a.tags.keys),
  );

  // ───────────────────────────────────────────────────────────────────────
  // Albums
  // ───────────────────────────────────────────────────────────────────────

  /// The next [count] albums to show, never one of [shown]: one of each
  /// picked artist, among them one for every two by an artist near them, and
  /// a second of the same artist only when these are over.
  List<MediaEntity> albums(
    TasteAnswers answers, {
    Set<String> shown = const {},
    int count = 18,
  }) {
    final seen = {...shown, for (final a in answers.albums) a.id};
    final perArtist = <String, int>{};
    for (final id in seen) {
      if (_albums[id]?.entity.artistId case final artist?) {
        perArtist[artist] = (perArtist[artist] ?? 0) + 1;
      }
    }
    final own = [for (final a in answers.artists) ?_artists[a.id]];
    final around = own.isEmpty
        ? artists(answers, count: count + seen.length)
        : [
            for (final a in artists(answers, count: (count + seen.length) * 2))
              a,
          ];
    final others = [for (final a in around) ?_artists[a.id]];
    if (own.isNotEmpty) {
      double near(_Artist a) =>
          own.fold(0, (m, p) => math.max(m, _near(a.tags, p.tags)));
      others.sort((a, b) {
        final c = near(b).compareTo(near(a));
        return c != 0 ? c : _worth(b).compareTo(_worth(a));
      });
    }

    _Album? of(_Artist artist, int nth) {
      if ((perArtist[artist.id] ?? 0) != nth) return null;
      final left = [
        for (final id in artist.albums)
          if (!seen.contains(id)) _albums[id]!,
      ]..sort((a, b) => _byWorth(b, a));
      return left.firstOrNull;
    }

    final out = <MediaEntity>[];
    for (var nth = 0; nth < 4 && out.length < count; nth++) {
      final a = [for (final x in own) ?of(x, nth)];
      final b = [for (final x in others) ?of(x, nth)];
      while (out.length < count && (a.isNotEmpty || b.isNotEmpty)) {
        final from = a.isEmpty || (b.isNotEmpty && out.length % 3 == 2) ? b : a;
        final album = from.removeAt(0);
        out.add(album.entity.copyWith(genres: _names(album.tags)));
        seen.add(album.entity.id);
        final artist = album.entity.artistId!;
        perArtist[artist] = (perArtist[artist] ?? 0) + 1;
      }
    }
    return out;
  }

  // ───────────────────────────────────────────────────────────────────────
  // Measures
  // ───────────────────────────────────────────────────────────────────────

  static const double _loved = 3;

  static double _knownOf(MediaEntity a) =>
      (a.isFavorite == true ? _loved : 0) +
      math.log(1 + (a.playCount ?? 0)) / math.ln2;

  /// How likely an artist is to be recognised. See the class.
  double _worth(_Artist a) =>
      (1 + 2 * a.known + math.sqrt(a.albums.length)) * _draw.factor(a.id, 0.03);

  /// What was played or loved, then a whole record before a single.
  int _byWorth(_Album a, _Album b) {
    double worth(_Album x) =>
        (1 + x.known) *
        ((x.entity.childCount ?? 6) < 6 ? 0.3 : 1) *
        _draw.factor(x.entity.id, 0.2);
    return worth(a).compareTo(worth(b));
  }

  /// See [tagLikeness].
  double _near(Map<String, int> a, Map<String, int> b) =>
      tagLikeness(a.keys, b.keys, (tag) => _genres[tag]?.albums.length ?? 0);

  List<String> _names(Iterable<String> keys) => [
    for (final key in keys) _genres[key]?.name ?? key,
  ];

  /// Tags that name no music.
  static bool _isGenre(String key) =>
      key.isNotEmpty && !_catchAlls.contains(key) && !_number.hasMatch(key);

  static final _number = RegExp(r'^\d+$');
  static const _catchAlls = {
    'other', 'others', 'unknown', 'unknowngenre', 'misc', 'miscellaneous', //
    'various', 'variousartists', 'none', 'genre', 'music', 'general', //
    'undefined', 'default', 'na', 'nogenre', 'notset', 'untagged', //
    'altro', 'vari', 'sconosciuto', 'varie', 'musica', 'unclassifiable',
  };

  static bool _isArtist(String? name) =>
      name != null &&
      name.trim().isNotEmpty &&
      !const {
        'various artists', 'various', 'artisti vari', 'va', 'v.a.', //
        'unknown artist', '[unknown]', 'unknown', 'soundtrack',
      }.contains(name.trim().toLowerCase());
}

/// How alike two sets of tags are, 0 to 1: what they share over what they
/// have, each tag worth less the more albums carry it.
double tagLikeness(
  Iterable<String> a,
  Iterable<String> b,
  int Function(String tag) albumsWith,
) {
  double weight(String tag) => 1 / math.log(math.e + albumsWith(tag));
  final x = a.toSet(), y = b.toSet();
  double sum(Set<String> of) => of.fold(0, (s, t) => s + weight(t));
  final all = sum(x.union(y));
  return all == 0 ? 0 : sum(x.intersection(y)) / all;
}

class _Genre {
  final List<({String id, String name, int albums})> spellings = [];

  /// How often each spelling was met on an album.
  final Map<String, int> spelt = {};
  final Set<String> albums = {};

  int get counted => spellings.fold(0, (m, s) => math.max(m, s.albums));

  List<({String id, String name, int albums})> get _byUse =>
      [...spellings]..sort((a, b) {
        final c = (spelt[b.name] ?? 0).compareTo(spelt[a.name] ?? 0);
        if (c != 0) return c;
        final n = b.albums.compareTo(a.albums);
        return n != 0 ? n : a.name.compareTo(b.name);
      });

  List<String> get ids => [for (final s in _byUse) s.id];

  String get name => _byUse.firstOrNull?.name ?? spelt.keys.first;
}

class _Album {
  final MediaEntity entity;
  final Set<String> tags = {};
  double known = 0;
  _Album(this.entity);
}

class _Artist {
  final String id;
  final String name;
  final Set<String> albums = {};

  /// Tag to how many of the albums met carry it.
  final Map<String, int> tags = {};
  double known = 0;
  _Artist(this.id, this.name);
}
