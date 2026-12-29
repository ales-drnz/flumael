import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/database/id_groups.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';

/// Loads the tracks of a radio's seed: an album, an artist or a playlist.
typedef TracksOf = Future<List<MediaEntity>> Function(String id);

/// Builds the radio of an indexed library from its own database.
class DbRadio {
  DbRadio({
    required LocalMusicDatabase db,
    required String serverId,
    required TracksOf albumTracks,
    required TracksOf artistTracks,
    required TracksOf playlistTracks,
    required Future<List<MediaEntity>> Function(List<LocalTrack> rows)
    toEntities,
    required Random Function() random,
  }) : _db = db,
       _serverId = serverId,
       _albumTracks = albumTracks,
       _artistTracks = artistTracks,
       _playlistTracks = playlistTracks,
       _toEntities = toEntities,
       _random = random;

  final LocalMusicDatabase _db;
  final String _serverId;

  final TracksOf _albumTracks;
  final TracksOf _artistTracks;
  final TracksOf _playlistTracks;

  /// Rows as the entities the service hands out, favourites and genres
  /// included.
  final Future<List<MediaEntity>> Function(List<LocalTrack> rows) _toEntities;

  /// The draw that orders the candidates, a new one for each radio.
  final Random Function() _random;

  /// Candidates a radio considers, at most (one query).
  static const radioCandidateLimit = 1500;

  /// A radio with no server to ask: a **local mix**, worked out here.
  ///
  /// The seed's genres (up to five, the most frequent among its tracks; a
  /// genre seed is itself) and its artists (up to eight) select the
  /// candidates — any track sharing a genre, or by one of those artists —
  /// in one query, which also counts each candidate's shared genres. They
  /// are scored by genre overlap (1.0 for all of them), being by a seed
  /// artist (0.5), the play count (up to 0.4, log-scaled against the most
  /// played candidate) and a random draw (up to 0.8, [_random]), so two
  /// radios from one seed differ. Then, best first: at most three tracks
  /// per album, and per artist a sixth of the radio — a third for the
  /// artist of an artist radio. The seed's own tracks are never in it, nor,
  /// for a song or an album, the seed's album. "Related artists" are the
  /// ones sharing genres: an indexed library knows no other similarity.
  Future<List<MediaEntity>> build(MediaEntity seed, {int limit = 50}) async {
    if (limit <= 0) return const [];
    final List<MediaEntity> seedTracks;
    switch (seed.type) {
      case MediaItemType.song:
        seedTracks = [seed];
      case MediaItemType.album:
        seedTracks = await _albumTracks(seed.id);
      case MediaItemType.artist:
        seedTracks = await _artistTracks(seed.id);
      case MediaItemType.playlist:
        seedTracks = await _playlistTracks(seed.id);
      case MediaItemType.genre:
        seedTracks = const [];
      default:
        return const [];
    }

    final seedIds = {for (final t in seedTracks) t.id};
    final List<String> genreIds;
    if (seed.type == MediaItemType.genre) {
      genreIds = [seed.id];
    } else if (seedIds.isEmpty) {
      genreIds = const [];
    } else {
      final links = [
        for (final ids in idGroups(seedIds))
          ...await (_db.select(_db.localTrackGenres)..where(
                (g) => g.serverId.equals(_serverId) & g.trackId.isIn(ids),
              ))
              .get(),
      ];
      genreIds = _mostFrequent(links.map((l) => l.genreId), 5);
    }
    final artistIds = seed.type == MediaItemType.artist
        ? [seed.id]
        : _mostFrequent(seedTracks.map((t) => t.artistId).nonNulls, 8);
    if (genreIds.isEmpty && artistIds.isEmpty) return const [];

    String marks(int n) => List.filled(n, '?').join(', ');
    final genreIn = marks(genreIds.length);
    final shared = genreIds.isEmpty
        ? '0'
        : '(SELECT COUNT(*) FROM local_track_genres tg '
              'WHERE tg.server_id = t.server_id AND tg.track_id = t.id '
              'AND tg.genre_id IN ($genreIn))';
    final matches = [
      if (artistIds.isNotEmpty) 't.artist_id IN (${marks(artistIds.length)})',
      if (genreIds.isNotEmpty)
        'EXISTS (SELECT 1 FROM local_track_genres tg2 '
            'WHERE tg2.server_id = t.server_id AND tg2.track_id = t.id '
            'AND tg2.genre_id IN ($genreIn))',
    ].join(' OR ');
    final rows = await _db
        .customSelect(
          '''
      SELECT t.id, t.artist_id, t.artist_name, t.album_id, t.play_count,
             $shared AS shared
      FROM local_tracks t
      WHERE t.server_id = ? AND ($matches)
      ORDER BY shared DESC, t.play_count DESC, t.id
      LIMIT ?
      ''',
          variables: [
            for (final g in genreIds) Variable.withString(g),
            Variable.withString(_serverId),
            for (final a in artistIds) Variable.withString(a),
            for (final g in genreIds) Variable.withString(g),
            Variable.withInt(radioCandidateLimit),
          ],
          readsFrom: {_db.localTracks, _db.localTrackGenres},
        )
        .get();

    final excludeAlbums = {
      if (seed.type == MediaItemType.album) seed.id,
      if (seed.type == MediaItemType.song && seed.albumId != null)
        seed.albumId!,
    };
    final candidates = [
      for (final r in rows)
        if (!seedIds.contains(r.read<String>('id')) &&
            !excludeAlbums.contains(r.readNullable<String>('album_id')))
          r,
    ];
    if (candidates.isEmpty) return const [];

    final random = _random();
    final seedArtists = artistIds.toSet();
    final maxPlays = candidates
        .map((r) => r.read<int>('play_count'))
        .fold(0, max);
    final scored = [
      for (final r in candidates)
        (
          row: r,
          score:
              (genreIds.isEmpty
                  ? 0.0
                  : r.read<int>('shared') / genreIds.length) +
              (seedArtists.contains(r.readNullable<String>('artist_id'))
                  ? 0.5
                  : 0.0) +
              (maxPlays == 0
                  ? 0.0
                  : 0.4 *
                        log(1 + r.read<int>('play_count')) /
                        log(1 + maxPlays)) +
              0.8 * random.nextDouble(),
        ),
    ]..sort((a, b) => b.score.compareTo(a.score));

    final perArtistCap = max(2, (limit / 6).ceil());
    final seedArtistCap = max(perArtistCap, (limit / 3).ceil());
    final perArtist = <String, int>{};
    final perAlbum = <String, int>{};
    final picked = <String>[];
    for (final s in scored) {
      if (picked.length >= limit) break;
      final artist =
          s.row.readNullable<String>('artist_id') ??
          s.row.readNullable<String>('artist_name');
      final album = s.row.readNullable<String>('album_id');
      if (artist != null) {
        final cap = seed.type == MediaItemType.artist && artist == seed.id
            ? seedArtistCap
            : perArtistCap;
        if ((perArtist[artist] ?? 0) >= cap) continue;
      }
      if (album != null && (perAlbum[album] ?? 0) >= 3) continue;
      if (artist != null) perArtist[artist] = (perArtist[artist] ?? 0) + 1;
      if (album != null) perAlbum[album] = (perAlbum[album] ?? 0) + 1;
      picked.add(s.row.read<String>('id'));
    }

    final tracks = await (_db.select(
      _db.localTracks,
    )..where((t) => t.serverId.equals(_serverId) & t.id.isIn(picked))).get();
    final byId = {for (final e in await _toEntities(tracks)) e.id: e};
    return [for (final id in picked) ?byId[id]];
  }

  /// The [count] most frequent of [values], ties by name.
  static List<String> _mostFrequent(Iterable<String> values, int count) {
    final freq = <String, int>{};
    for (final v in values) {
      freq[v] = (freq[v] ?? 0) + 1;
    }
    final keys = freq.keys.toList()
      ..sort((a, b) {
        final byCount = freq[b]!.compareTo(freq[a]!);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    return keys.take(count).toList();
  }
}
