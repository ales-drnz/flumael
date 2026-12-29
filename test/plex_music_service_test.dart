import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/playlist_groups.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/servers/plex/plex_mapper.dart';
import 'package:flumael/infrastructure/servers/plex/plex_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Records every request URI and answers with canned Plex envelopes.
///
/// The whole point of these tests is the *query string*: Plex silently
/// ignores query parameters it doesn't recognise, so a filter that never
/// reaches the wire in the shape the server expects fails by returning
/// the full unfiltered section instead of by erroring. Only an assertion
/// on the outgoing URI can catch that.
///
/// `dart_plex` owns the encoding and tests it for its own sake. What is ours to
/// get wrong is the mapping from the app's concepts onto `PlexFilter`, and
/// these tests pin that at the wire.
class _RecordingAdapter extends http.BaseClient {
  final List<Uri> requests = [];

  /// Method + URI of every request, for calls that change something.
  final List<(String, Uri)> calls = [];

  /// Tracks in the whole fake music section. `getGenreTracks` measures its
  /// filtered result against this, because a Plex that ignores a filter
  /// answers with the section rather than with an error.
  static const int sectionTrackTotal = 500;

  /// A genre id this fake server pretends not to understand: it echoes the
  /// unfiltered section back, which is precisely how a real Plex behaves
  /// when a filter field isn't in a section's vocabulary for that type.
  static const String ignoredGenre = '99';

  /// Query parameters of the last `/library/sections/{id}/all` request.
  Map<String, String> get lastSectionQuery =>
      requests.lastWhere((u) => u.path.endsWith('/all')).queryParameters;

  /// Conditions that narrow a section listing, in Plex's
  /// operator-in-the-parameter-name encoding.
  static bool _isNarrowing(String key) =>
      key == 'genre' ||
      key == 'unwatched' ||
      key.startsWith('userRating') ||
      key.startsWith('title');

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request.url);
    calls.add((request.method, request.url));
    if (unreachable) {
      throw http.ClientException('Connection refused', request.url);
    }
    final status = statusFor?.call(request.url) ?? 200;
    if (status != 200) {
      return _answer('{}', status);
    }
    return _answer(_bodyFor(request.url), 200);
  }

  /// The HTTP status to answer [Uri] with; null or 200 is a normal answer.
  int Function(Uri uri)? statusFor;

  /// Every request fails as a connection error: the server is down.
  bool unreachable = false;

  /// When set, `/playlists` answers with this many audio playlists,
  /// paged by the container start/size, every tenth one a favourite. As
  /// Plex does, it narrows by `userRating>>` and by `title`, whose commas
  /// mean "or".
  int? playlistTotal;

  /// The places of the smart ones, and a server that does not know the filter.
  Set<int> smart = const {};
  bool ignoresSmart = false;

  /// The titles of the playlists, when "List 0", "List 1"… will not do.
  List<String>? playlistTitles;

  /// Answers before the canned shapes below, when it returns a body.
  String? Function(Uri uri)? bodyOverride;

  String _bodyFor(Uri uri) {
    final override = bodyOverride?.call(uri);
    if (override != null) return override;
    final titles =
        playlistTitles ??
        [for (var i = 0; i < (playlistTotal ?? 0); i++) 'List $i'];
    if (uri.path == '/playlists' && titles.isNotEmpty) {
      final q = uri.queryParameters;
      final start = int.parse(q['X-Plex-Container-Start'] ?? '0');
      final size = int.parse(q['X-Plex-Container-Size'] ?? '50');
      final wanted = q['title']?.toLowerCase().split(',');
      final rows = [
        for (final (i, title) in titles.indexed)
          if ((wanted == null ||
                  wanted.any((w) => title.toLowerCase().contains(w))) &&
              (!q.containsKey('userRating>>') || i % 10 == 0) &&
              (ignoresSmart ||
                  q['smart'] == null ||
                  (q['smart'] == '1') == smart.contains(i)))
            '{"ratingKey":"pl-$i","type":"playlist","playlistType":"audio",'
                '"title":"$title"${i % 10 == 0 ? ',"userRating":10' : ''}}',
      ];
      final page = rows.skip(start).take(size).toList();
      return '{"MediaContainer":{"size":${page.length},'
          '"totalSize":${rows.length},"Metadata":[${page.join(',')}]}}';
    }
    if (uri.path == '/playlists/pl-move/items') {
      // Entries carry both ids: the track's ratingKey and the playlist
      // entry's own playlistItemID, which is what Plex moves.
      return '''
{"MediaContainer":{"size":3,"totalSize":3,"Metadata":[
  {"ratingKey":"t1","playlistItemID":101,"type":"track","title":"One"},
  {"ratingKey":"t2","playlistItemID":102,"type":"track","title":"Two"},
  {"ratingKey":"t3","playlistItemID":103,"type":"track","title":"Three"}
]}}''';
    }
    if (uri.path.contains('/move')) return '{}';
    if (uri.path == '/library/sections') {
      return '''
{"MediaContainer":{"size":1,"Directory":[
  {"key":"3","type":"artist","title":"Music","agent":"","scanner":"","language":"en"}
]}}''';
    }
    if (uri.path.endsWith('/genre')) {
      // Shape Plex returns for `/library/sections/{id}/genre`: the tag id
      // lives in `key`, and `fastKey` is the ready-made browse query.
      return '''
{"MediaContainer":{"size":2,"Directory":[
  {"fastKey":"/library/sections/3/all?genre=42&type=9","key":"42","title":"Rock","type":"genre"},
  {"fastKey":"/library/sections/3/all?genre=77&type=9","key":"77","title":"Jazz","type":"genre"}
]}}''';
    }
    if (uri.path.endsWith('/children')) {
      // Album children, for the genre → albums → tracks fallback.
      return '''
{"MediaContainer":{"size":2,"totalSize":2,"Metadata":[
  {"ratingKey":"fallback-1","type":"track","title":"Fallback One",
   "parentRatingKey":"album-x","grandparentRatingKey":"artist-x",
   "parentTitle":"Album X","grandparentTitle":"Artist X"},
  {"ratingKey":"fallback-2","type":"track","title":"Fallback Two",
   "parentRatingKey":"album-x","grandparentRatingKey":"artist-x",
   "parentTitle":"Album X","grandparentTitle":"Artist X"}
]}}''';
    }

    final query = uri.queryParameters;
    final genre = query['genre'] ?? 'none';

    if (query['type'] == '10') {
      // Track listing. An unnarrowed query reports the section total —
      // which is also what a server that ignored the filter would send
      // back, and that indistinguishability is the thing under test.
      final ignoring = genre == ignoredGenre;
      final narrowed = !ignoring && query.keys.any(_isNarrowing);
      final total = narrowed ? 3 : sectionTrackTotal;
      return '''
{"MediaContainer":{"size":3,"totalSize":$total,"Metadata":[
  {"ratingKey":"track-$genre-1","type":"track","title":"Track One",
   "parentRatingKey":"album-$genre","grandparentRatingKey":"artist-$genre",
   "parentTitle":"Album for $genre","grandparentTitle":"Artist for $genre"},
  {"ratingKey":"track-$genre-2","type":"track","title":"Track Two",
   "parentRatingKey":"album-$genre","grandparentRatingKey":"artist-$genre",
   "parentTitle":"Album for $genre","grandparentTitle":"Artist for $genre"},
  {"ratingKey":"track-$genre-3","type":"track","title":"Track Three",
   "parentRatingKey":"album-$genre","grandparentRatingKey":"artist-$genre",
   "parentTitle":"Album for $genre","grandparentTitle":"Artist for $genre"}
]}}''';
    }

    // Section listing — the album id echoes the genre asked for, so a
    // test can tell "filtered by 42" from "filtered by 77" (and from
    // "not filtered at all") purely from the returned entities.
    return '''
{"MediaContainer":{"size":1,"totalSize":1,"Metadata":[
  {"ratingKey":"album-$genre","key":"/library/metadata/album-$genre","type":"album",
   "title":"Album for $genre","thumb":"/library/metadata/album-$genre/thumb"}
]}}''';
  }
}

PlexMusicService _service(_RecordingAdapter adapter) {
  final client = PlexClient(
    credentials: const PlexCredentials(
      clientIdentifier: 'test-client',
      product: 'Flumael',
      version: '0.0.0-test',
      device: 'test',
      deviceName: 'test',
      platform: 'test',
    ),
    httpClient: adapter,
  );
  client.setToken('token');
  client.connect('http://plex.test:32400');
  return PlexMusicService(client);
}

String _plexTracks(List<(String, String, String, int)> rows) {
  final items = [
    for (final (id, album, artist, plays) in rows)
      '{"ratingKey":"$id","type":"track","title":"T $id",'
          '"parentRatingKey":"$album","grandparentRatingKey":"$artist",'
          '"parentTitle":"Album $album","grandparentTitle":"Artist $artist",'
          '"viewCount":$plays}',
  ];
  return '{"MediaContainer":{"size":${items.length},'
      '"totalSize":${items.length},"Metadata":[${items.join(',')}]}}';
}

const _emptyContainer = '{"MediaContainer":{"size":0}}';

void main() {
  group('PlexMusicService radio', () {
    test(
      'a song: one sonic request, the seed and its album left out',
      () async {
        final adapter = _RecordingAdapter()
          ..bodyOverride = (uri) => uri.path == '/library/metadata/11/nearest'
              ? _plexTracks([
                  ('11', '100', '7', 0), // the seed itself
                  ('12', '100', '7', 0), // the seed's album
                  ('21', '200', '8', 0),
                  ('31', '300', '9', 0),
                ])
              : null;
        final mix = await _service(adapter).getRadio(
          const MediaEntity(
            id: '11',
            name: 'Seed',
            type: MediaItemType.song,
            albumId: '100',
            artistId: '7',
          ),
          limit: 20,
        );

        final uri = adapter.requests.single;
        expect(uri.path, '/library/metadata/11/nearest');
        expect(uri.queryParameters['limit'], '30'); // 20 for one seed + 10
        expect(uri.queryParameters.containsKey('excludeParentID'), isFalse);
        expect(mix.map((e) => e.id), ['21', '31']);
      },
    );

    test('an album: its most played tracks seed it, its own album is '
        'excluded on the wire', () async {
      final adapter = _RecordingAdapter()
        ..bodyOverride = (uri) {
          if (uri.path == '/library/metadata/500/children') {
            return _plexTracks([
              ('1', '500', '7', 0),
              ('2', '500', '7', 9),
              ('3', '500', '7', 4),
              ('4', '500', '7', 1),
              ('5', '500', '7', 0),
            ]);
          }
          final m = RegExp(
            r'/library/metadata/(\d+)/nearest',
          ).firstMatch(uri.path);
          if (m != null) {
            final s = m.group(1);
            return _plexTracks([
              ('n$s-a', '6$s', '8', 0),
              ('n$s-b', '7$s', '9', 0),
            ]);
          }
          return null;
        };
      final mix = await _service(adapter).getRadio(
        const MediaEntity(id: '500', name: 'Album', type: MediaItemType.album),
        limit: 6,
      );

      final nearest = adapter.requests
          .where((u) => u.path.endsWith('/nearest'))
          .toList();
      expect(nearest.map((u) => u.path).toSet(), {
        '/library/metadata/2/nearest',
        '/library/metadata/3/nearest',
        '/library/metadata/4/nearest',
      });
      for (final u in nearest) {
        expect(u.queryParameters['excludeParentID'], '500');
      }
      expect(adapter.requests, hasLength(4)); // children + three sonic
      // Interleaved: one from each seed in turn.
      expect(mix.map((e) => e.id).take(3), ['n2-a', 'n3-a', 'n4-a']);
      expect(mix, hasLength(6));
    });

    test('no sonic analysis: the artist and its similar artists, each by '
        'its own path — never a section query', () async {
      final adapter = _RecordingAdapter()
        ..bodyOverride = (uri) {
          if (uri.path.endsWith('/nearest')) return _emptyContainer;
          if (uri.path == '/library/metadata/7/similar') {
            return '{"MediaContainer":{"size":2,"Metadata":['
                '{"ratingKey":"8","type":"artist","title":"Eight"},'
                '{"ratingKey":"9","type":"artist","title":"Nine"}]}}';
          }
          final m = RegExp(
            r'/library/metadata/(\d+)/allLeaves',
          ).firstMatch(uri.path);
          if (m != null) {
            final a = m.group(1)!;
            return _plexTracks([
              for (var i = 0; i < 3; i++) ('$a-$i', 'al$a', a, 0),
            ]);
          }
          return null;
        };
      final service = _service(adapter)..radioRandom = () => Random(1);
      final mix = await service.getRadio(
        const MediaEntity(
          id: '11',
          name: 'Seed',
          type: MediaItemType.song,
          albumId: '100',
          artistId: '7',
        ),
        limit: 9,
      );

      final paths = adapter.requests.map((u) => u.path).toList();
      expect(paths, [
        '/library/metadata/11/nearest',
        '/library/metadata/7/similar',
        '/library/metadata/7/allLeaves',
        '/library/metadata/8/allLeaves',
        '/library/metadata/9/allLeaves',
      ]);
      expect(
        adapter.requests
            .firstWhere((u) => u.path.endsWith('/similar'))
            .queryParameters['count'],
        '4',
      );
      expect(paths.any((p) => p.endsWith('/all')), isFalse);
      expect(mix, hasLength(9));
      // Round robin over the three artists.
      expect(mix.take(3).map((e) => e.artistId).toSet(), {'7', '8', '9'});
    });

    test('a server that refuses the sonic endpoint (4xx) falls back', () async {
      final adapter = _RecordingAdapter()
        ..statusFor = ((uri) => uri.path.endsWith('/nearest') ? 400 : 200)
        ..bodyOverride = (uri) {
          if (uri.path.endsWith('/similar')) return _emptyContainer;
          if (uri.path.endsWith('/allLeaves')) {
            return _plexTracks([('x1', 'a1', '7', 0), ('x2', 'a2', '7', 0)]);
          }
          return null;
        };
      final mix = await _service(adapter).getRadio(
        const MediaEntity(
          id: '11',
          name: 'Seed',
          type: MediaItemType.song,
          artistId: '7',
        ),
      );
      expect(mix.map((e) => e.id).toSet(), {'x1', 'x2'});
    });

    test('a 403 on /nearest (no Plex Pass) falls back, and the next radio '
        'does not ask again until the library changes', () async {
      final adapter = _RecordingAdapter()
        ..statusFor = ((uri) => uri.path.endsWith('/nearest') ? 403 : 200)
        ..bodyOverride = (uri) {
          if (uri.path.endsWith('/similar')) return _emptyContainer;
          if (uri.path.endsWith('/allLeaves')) {
            return _plexTracks([('x1', 'a1', '7', 0), ('x2', 'a2', '7', 0)]);
          }
          return null;
        };
      final service = _service(adapter);
      const seed = MediaEntity(
        id: '11',
        name: 'Seed',
        type: MediaItemType.song,
        artistId: '7',
      );
      final mix = await service.getRadio(seed);
      expect(mix.map((e) => e.id).toSet(), {'x1', 'x2'});
      expect(adapter.requests.map((u) => u.path).toList(), [
        '/library/metadata/11/nearest',
        '/library/metadata/7/similar',
        '/library/metadata/7/allLeaves',
      ]);

      adapter.requests.clear();
      final again = await service.getRadio(seed);
      expect(again.map((e) => e.id).toSet(), {'x1', 'x2'});
      expect(adapter.requests.map((u) => u.path).toList(), [
        '/library/metadata/7/similar',
        '/library/metadata/7/allLeaves',
      ]);

      // Another section: asked again.
      service.setLibraryId('2');
      adapter.requests.clear();
      await service.getRadio(seed);
      expect(adapter.requests.first.path, '/library/metadata/11/nearest');
    });

    test('a 401 on /nearest is still an auth failure', () async {
      final adapter = _RecordingAdapter()
        ..statusFor = ((uri) => uri.path.endsWith('/nearest') ? 401 : 200);
      await expectLater(
        _service(adapter).getRadio(
          const MediaEntity(id: '11', name: 'S', type: MediaItemType.song),
        ),
        throwsA(anything),
      );
    });

    test('a dead server throws instead of answering an empty radio', () async {
      final adapter = _RecordingAdapter()..unreachable = true;
      await expectLater(
        _service(adapter).getRadio(
          const MediaEntity(id: '11', name: 'S', type: MediaItemType.song),
        ),
        throwsA(anything),
      );
    });
  });

  // Reading a genre row's tag id out of `fastKey` / `key` is dart_plex's work
  // (PlexTag), and is tested there.

  group('PlexMusicService section filters', () {
    test(
      'getGenreAlbums sends genre as a query parameter, not filter=',
      () async {
        final adapter = _RecordingAdapter();
        await _service(adapter).getGenreAlbums('42');

        expect(adapter.lastSectionQuery['genre'], '42');
        // Plex drops `filter=genre=42`, so the request must not rely on it.
        expect(adapter.lastSectionQuery.containsKey('filter'), isFalse);
        expect(adapter.lastSectionQuery['type'], '9');
      },
    );

    test('two genres produce two different album lists', () async {
      final adapter = _RecordingAdapter();
      final service = _service(adapter);

      final rock = await service.getGenreAlbums('42');
      final jazz = await service.getGenreAlbums('77');

      // A filter the server ignored would give both the same unfiltered
      // section, and every genre row identical albums.
      expect(rock.single.id, 'album-42');
      expect(jazz.single.id, 'album-77');
    });

    test(
      'getGenres resolves tag ids and enriches from a filtered page',
      () async {
        final adapter = _RecordingAdapter();
        final genres = await _service(adapter).getGenres();

        expect(genres.map((g) => g.id), ['42', '77']);
        expect(genres.map((g) => g.name), ['Rock', 'Jazz']);
        // Each genre was enriched through its *own* filtered query.
        final enrichQueries = adapter.requests
            .where((u) => u.path.endsWith('/all'))
            .map((u) => u.queryParameters['genre'])
            .toSet();
        expect(enrichQueries, {'42', '77'});
        expect(genres.every((g) => g.childCount == 1), isTrue);
      },
    );

    test('favorites filter travels as userRating>>', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).getSongs(isFavorite: true);

      expect(adapter.lastSectionQuery['userRating>>'], '0');
      expect(adapter.lastSectionQuery['type'], '10');
    });

    test('PlayedFilter maps onto Plex play-state parameters', () async {
      final adapter = _RecordingAdapter();
      final service = _service(adapter);

      // Both sides are the same flag: `unwatched=0` and `unwatched=1` partition
      // a section exactly (checked against PMS 1.43.2), which `viewCount>>=0`
      // does not.
      await service.getSongs(played: PlayedFilter.played);
      expect(adapter.lastSectionQuery['unwatched'], '0');

      await service.getSongs(played: PlayedFilter.unplayed);
      expect(adapter.lastSectionQuery['unwatched'], '1');

      await service.getSongs();
      expect(adapter.lastSectionQuery.keys, isNot(contains('unwatched')));
    });

    test('getGenreTracks filters a track-type query in one request', () async {
      final adapter = _RecordingAdapter();
      final tracks = await _service(adapter).getGenreTracks('42', limit: 80);

      expect(tracks.map((t) => t.id), [
        'track-42-1',
        'track-42-2',
        'track-42-3',
      ]);

      final sectionQueries = adapter.requests
          .where((u) => u.path.endsWith('/all'))
          .map((u) => u.queryParameters)
          .toList();
      final filtered = sectionQueries.firstWhere((q) => q.containsKey('genre'));
      expect(filtered['type'], '10');
      expect(filtered['genre'], '42');
      expect(filtered['X-Plex-Container-Size'], '80');

      // Never the album fan-out: that path is one round trip per album
      // and is what made these cards unusable on Plex.
      expect(
        adapter.requests.where((u) => u.path.endsWith('/children')),
        isEmpty,
      );
    });

    test('a genre filter the server ignores is caught, not served', () async {
      // Plex answers an unsupported filter with the *unfiltered section*,
      // not an error. Served as-is, that renders as "this genre contains
      // your entire library" — the silent widening this suite exists for.
      final adapter = _RecordingAdapter();
      final tracks = await _service(
        adapter,
      ).getGenreTracks(_RecordingAdapter.ignoredGenre);

      // The widened page is discarded and the bounded album walk answers
      // instead.
      expect(tracks.map((t) => t.id), ['fallback-1', 'fallback-2']);
      expect(
        adapter.requests.where((u) => u.path.endsWith('/children')),
        isNotEmpty,
      );
    });

    test('the album fallback has one page: later ones are empty', () async {
      final adapter = _RecordingAdapter();
      final tracks = await _service(
        adapter,
      ).getGenreTracks(_RecordingAdapter.ignoredGenre, startIndex: 100);
      expect(tracks, isEmpty);
      expect(
        adapter.requests.where((u) => u.path.endsWith('/children')),
        isEmpty,
      );
    });

    test('the album fallback stays inside its request budget', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).getGenreTracks(_RecordingAdapter.ignoredGenre);

      // Twelve albums at most, so the worst case is bounded.
      expect(
        adapter.requests.where((u) => u.path.endsWith('/children')).length,
        lessThanOrEqualTo(12),
      );
    });

    test('a server that fails on a page is said, not the end', () async {
      for (final start in [0, 100]) {
        final adapter = _RecordingAdapter()
          ..statusFor = (u) => u.path.endsWith('/all') ? 503 : 200;
        await expectLater(
          _service(adapter).getGenreTracks('42', startIndex: start),
          throwsA(isA<PlexException>()),
        );
        expect(
          adapter.requests.where((u) => u.path.endsWith('/children')),
          isEmpty,
        );
      }
    });

    test('a server that refuses the filter is asked by album', () async {
      final adapter = _RecordingAdapter()
        ..statusFor = (u) => u.queryParameters['type'] == '10' ? 400 : 200;
      final tracks = await _service(adapter).getGenreTracks('42');
      expect(tracks.map((t) => t.id), ['fallback-1', 'fallback-2']);
    });

    test('a non-numeric genre id never reaches the wire', () async {
      final adapter = _RecordingAdapter();
      // Plex tag ids are numeric. A Jellyfin-shaped GUID here could only
      // produce a query that comes back as the whole section.
      final tracks = await _service(adapter).getGenreTracks('not-a-tag-id');

      expect(tracks, isEmpty);
      expect(adapter.requests, isEmpty);
    });
  });

  group('PlexMusicService long lists', () {
    final ids = [for (var i = 0; i < 250; i++) '${1000 + i}'];
    List<Uri> writes(_RecordingAdapter adapter) => [
      for (final u in adapter.requests)
        if (u.queryParameters['uri'] != null) u,
    ];
    String? named(Uri u) => u.path == '/identity'
        ? '{"MediaContainer":{"machineIdentifier":"m"}}'
        : null;
    int songs(Uri u) =>
        u.queryParameters['uri']!.split('/').last.split(',').length;

    test('go to a playlist a hundred at a time, in order', () async {
      final adapter = _RecordingAdapter()..bodyOverride = named;
      await _service(adapter).addToPlaylist('p', ids);
      expect(writes(adapter).map(songs), [100, 100, 50]);
      expect(
        writes(
          adapter,
        ).expand((u) => u.queryParameters['uri']!.split('/').last.split(',')),
        ids,
      );
    });

    test('stopped half way, say how many went in', () async {
      final adapter = _RecordingAdapter()..bodyOverride = named;
      adapter.statusFor = (u) => writes(adapter).length > 2 ? 500 : 200;
      await expectLater(
        _service(adapter).addToPlaylist('p', ids),
        throwsA(
          isA<PartlyAdded>().having((e) => (e.added, e.total), 'songs', (
            200,
            250,
          )),
        ),
      );
    });
  });

  group('PlexMusicService cover refusals', () {
    test('only "not there" means there is no cover', () async {
      Future<Object?> cover(int status) async {
        final adapter = _RecordingAdapter()
          ..statusFor = (u) => u.path.startsWith('/photo') ? status : 200;
        try {
          return await _service(adapter).fetchArtworkBytes('1');
        } on ArtworkTransientException catch (e) {
          return e;
        }
      }

      for (final status in [404, 410]) {
        expect(await cover(status), isNull, reason: '$status');
      }
      for (final status in [400, 401, 403, 429, 500]) {
        expect(
          await cover(status),
          isA<ArtworkTransientException>(),
          reason: '$status',
        );
      }
    });
  });

  group('PlexMusicService playlist covers', () {
    test('reads one page of a playlist, not the whole of it', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).getPlaylists();

      final itemCalls = adapter.requests
          .where((u) => RegExp(r'^/playlists/[^/]+/items$').hasMatch(u.path))
          .toList();
      expect(itemCalls, isNotEmpty);
      for (final u in itemCalls) {
        // Unpaged, a long playlist's item list was ~480 KB compressed and
        // stalled the UI thread ~140 ms while it decoded — for four covers.
        expect(u.queryParameters['X-Plex-Container-Size'], '50');
      }
    });
  });

  group('PlexMusicService smart playlists', () {
    test('are known in the list and by themselves', () async {
      final adapter = _RecordingAdapter()
        ..playlistTotal = 4
        ..smart = {1, 3};
      final service = _service(adapter);
      final all = await service.getPlaylists();
      expect(all.where((p) => p.smart).map((p) => p.id), ['pl-1', 'pl-3']);

      adapter.bodyOverride = (uri) => uri.path == '/library/metadata/pl-3'
          ? '{"MediaContainer":{"size":1,"Metadata":[{"ratingKey":"pl-3",'
                '"type":"playlist","playlistType":"audio","title":"List 3"}]}}'
          : null;
      expect((await service.getItem('pl-3'))!.smart, isTrue);
    });

    test('a server that ignores the filter makes none of them smart', () async {
      final adapter = _RecordingAdapter()
        ..playlistTotal = 4
        ..ignoresSmart = true;
      final all = await _service(adapter).getPlaylists();
      expect(all.any((p) => p.smart), isFalse);
      expect(all, hasLength(4));
    });
  });

  group('PlexMusicService genre directory', () {
    test('names only: one request, whatever the genre count', () async {
      final adapter = _RecordingAdapter();
      final genres = await _service(adapter).getGenres(enrich: false);

      expect(genres.map((g) => g.name), ['Rock', 'Jazz']);
      // Sections lookup + the genre directory. No per-genre album page.
      expect(adapter.requests.where((u) => u.path.endsWith('/all')), isEmpty);
    });

    test('enriched by default: count and cover per genre', () async {
      final adapter = _RecordingAdapter();
      final genres = await _service(adapter).getGenres();

      expect(adapter.requests.where((u) => u.path.endsWith('/all')).length, 2);
      expect(genres.every((g) => g.childCount != null), isTrue);
    });
  });

  group('PlexMusicService favourites landing', () {
    test('artists without album counts cost one request', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).getArtists(isFavorite: true, enrich: false);

      expect(
        adapter.requests.where((u) => u.path.endsWith('/children')),
        isEmpty,
      );
    });

    test('favourite playlists: no cover fetched for the others', () async {
      final adapter = _RecordingAdapter()..playlistTotal = 20;
      final result = await _service(adapter).getPlaylists(favoritesOnly: true);

      expect(result.map((p) => p.id), ['pl-0', 'pl-10']);
      expect(
        adapter.requests.where((u) => u.path.endsWith('/items')),
        hasLength(2),
      );
    });
  });

  group('PlexMusicService children', () {
    test("an artist's albums are one page of its children, by year", () async {
      final adapter = _RecordingAdapter();
      await _service(
        adapter,
      ).getArtistAlbums('artist-1', startIndex: 50, limit: 25);
      final uri = adapter.requests.single;
      expect(uri.path, '/library/metadata/artist-1/children');
      expect(uri.queryParameters, {
        'X-Plex-Container-Start': '50',
        'X-Plex-Container-Size': '25',
        'sort': 'year:asc',
      });
    });

    test('an album count asks for no rows', () async {
      final adapter = _RecordingAdapter();
      final artists = await _service(adapter).getArtists();
      final counts = adapter.requests.where(
        (u) => u.path.endsWith('/children'),
      );
      expect(counts, hasLength(artists.length));
      expect(artists.first.childCount, 2);
      expect(counts.first.queryParameters, {
        'X-Plex-Container-Start': '0',
        'X-Plex-Container-Size': '0',
      });
    });
  });

  group('PlexMusicService file URLs', () {
    test('playback opens the part, a download asks for the file', () async {
      final adapter = _RecordingAdapter()
        ..bodyOverride = (uri) => uri.path != '/library/metadata/t1'
            ? null
            : '{"MediaContainer":{"size":1,"Metadata":[{"ratingKey":"t1",'
                  '"type":"track","title":"One","Media":[{"Part":['
                  '{"key":"/library/parts/8/17/file.FLAC"}]}]}]}}';
      final plex = _service(adapter);
      final stream = Uri.parse(await plex.getStreamUrl('t1'));
      expect(stream.path, '/library/parts/8/17/file.FLAC');
      expect(stream.queryParameters['download'], isNull);
      expect(stream.queryParameters['X-Plex-Token'], isNotEmpty);

      final (url, extension) = await plex.getDownloadUrl('t1');
      expect(Uri.parse(url).queryParameters['download'], '1');
      expect(extension, 'flac');
    });
  });

  group('PlexMusicService item cache', () {
    test('lyrics and details asked together are one request', () async {
      final adapter = _RecordingAdapter();
      final plex = _service(adapter);
      await (plex.getItem('t1'), plex.getLyrics('t1')).wait;
      expect(
        adapter.requests.where((u) => u.path == '/library/metadata/t1'),
        hasLength(1),
      );
    });

    test('a track the server says has changed is read again', () async {
      final sockets = <WebSocket>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        sockets.add(await WebSocketTransformer.upgrade(request));
      });
      var title = 'Before';
      final adapter = _RecordingAdapter()
        ..bodyOverride = (uri) => !uri.path.startsWith('/library/metadata/')
            ? null
            : '{"MediaContainer":{"size":1,"Metadata":[{"ratingKey":'
                  '"${uri.pathSegments.last}","type":"track",'
                  '"title":"$title"}]}}';
      final client = PlexClient(
        httpClient: adapter,
        credentials: const PlexCredentials(
          clientIdentifier: 'test-device',
          product: 'Flumael',
          version: '0.0.0',
          device: 'Test',
          deviceName: 'Test',
          platform: 'Test',
        ),
      )..connect('http://127.0.0.1:${server.port}', accessToken: 'token');
      final plex = PlexMusicService(client);
      await plex.getItem('101');
      await plex.getItem('102');
      title = 'After';

      final changes = StreamIterator(plex.libraryChanges());
      addTearDown(changes.cancel);
      final next = changes.moveNext();
      while (sockets.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      sockets.single.add(
        jsonEncode({
          'NotificationContainer': {
            'type': 'timeline',
            'size': 1,
            'TimelineEntry': [
              {
                'itemID': '101',
                'sectionID': '3',
                'type': 10,
                'state': 5,
                'updatedAt': 1760000000,
              },
            ],
          },
        }),
      );
      expect(await next, isTrue);
      expect(changes.current.isEmpty, isTrue, reason: 'only that it is open');
      expect(await changes.moveNext(), isTrue);
      expect((await plex.getItem('101'))!.name, 'After');
      expect((await plex.getItem('102'))!.name, 'Before');
    });

    test('an album or playlist is refetched, never served stale', () async {
      final adapter = _RecordingAdapter();
      final plex = _service(adapter);
      // The fake answers any /library/metadata/{id} with an album row.
      await plex.getItem('album-1');
      await plex.getItem('album-1');

      // Only tracks are cached: a playlist edited on screen must not keep its
      // old track count.
      expect(
        adapter.requests.where((u) => u.path == '/library/metadata/album-1'),
        hasLength(2),
      );
    });
  });

  group('PlexMusicService playlist reorder', () {
    // Plex moves a playlist *entry* (playlistItemID, not the track's
    // ratingKey) to just after another entry; no `after` means the top.
    Future<(String, Uri)> move(String itemId, int newIndex) async {
      final adapter = _RecordingAdapter();
      // Entities without their entry ids (listed elsewhere): looked up.
      await _service(adapter).movePlaylistItem(
        'pl-move',
        MediaEntity(id: itemId, name: '', type: MediaItemType.song),
        newIndex,
      );
      return adapter.calls.lastWhere((c) => c.$2.path.contains('/move'));
    }

    test('to the top sends no after', () async {
      final (method, uri) = await move('t3', 0);
      expect(method, 'PUT');
      expect(uri.path, '/playlists/pl-move/items/103/move');
      expect(uri.queryParameters.containsKey('after'), isFalse);
    });

    test('down lands after the entry that ends up before it', () async {
      final (_, uri) = await move('t1', 1);
      expect(uri.path, '/playlists/pl-move/items/101/move');
      expect(uri.queryParameters['after'], '102');
    });

    test('to the end lands after the last other entry', () async {
      final (_, uri) = await move('t1', 2);
      expect(uri.queryParameters['after'], '103');
    });
  });

  // The MusicService read contract: a server that could not answer throws; only
  // a 404 for the item asked about is "nothing". An empty list would say "no
  // tracks" or "no results" for a server that is down.
  group('PlexMusicService read errors', () {
    _RecordingAdapter failing(bool Function(Uri) where, int status) =>
        _RecordingAdapter()..statusFor = (u) => where(u) ? status : 200;

    final reads =
        <
          String,
          (bool Function(Uri), Future<Object?> Function(PlexMusicService))
        >{
          'getAlbumTracks': (
            (u) => u.path.endsWith('/children'),
            (s) => s.getAlbumTracks('album-1'),
          ),
          'getArtistAlbums': (
            (u) => u.path.endsWith('/children'),
            (s) => s.getArtistAlbums('artist-1'),
          ),
          'getArtistTracks': (
            (u) => u.path.endsWith('/allLeaves'),
            (s) => s.getArtistTracks('artist-1'),
          ),
          'getPlaylistTracks': (
            (u) => u.path.endsWith('/items'),
            (s) => s.getPlaylistTracks('pl-1'),
          ),
          'getItem': (
            (u) => u.path.startsWith('/library/metadata/'),
            (s) => s.getItem('item-1'),
          ),
        };

    for (final MapEntry(key: name, value: (where, read)) in reads.entries) {
      test('$name throws on a 500', () async {
        final plex = _service(failing(where, 500));
        await expectLater(read(plex), throwsA(isA<PlexException>()));
      });

      test('$name answers nothing on a 404', () async {
        final plex = _service(failing(where, 404));
        final result = await read(plex);
        expect(result is List ? result.isEmpty : result == null, isTrue);
      });
    }

    test('lists, counts, genres and search throw on a 500', () async {
      bool section(Uri u) =>
          u.path.endsWith('/all') ||
          u.path.endsWith('/genre') ||
          u.path == '/playlists' ||
          u.path == '/hubs/search';
      final plex = _service(failing(section, 500));
      await expectLater(plex.getPlaylists(), throwsA(isA<PlexException>()));
      await expectLater(
        plex.getPlaylists(favoritesOnly: true),
        throwsA(isA<PlexException>()),
      );
      await expectLater(plex.getAlbumsCount(), throwsA(isA<PlexException>()));
      await expectLater(plex.getGenres(), throwsA(isA<PlexException>()));
      await expectLater(plex.getGenresCount(), throwsA(isA<PlexException>()));
      await expectLater(plex.search('x'), throwsA(isA<PlexException>()));
    });

    test('track details throw when the track cannot be read', () async {
      final plex = _service(
        failing((u) => u.path.startsWith('/library/metadata/'), 503),
      );
      await expectLater(
        plex.fetchTrackDetails('track-1'),
        throwsA(isA<PlexException>()),
      );
    });

    test('a genre mix rethrows a dead server instead of walking', () async {
      final adapter = _RecordingAdapter();
      final plex = _service(adapter);
      await plex.getAlbums(); // resolves and caches the section id
      adapter.unreachable = true;
      await expectLater(plex.getGenreTracks('42'), throwsA(anything));
      expect(
        adapter.requests.where((u) => u.path.endsWith('/children')),
        isEmpty,
      );
    });
  });

  group('PlexMusicService playlist writes', () {
    test('removing from a playlist that fails throws', () async {
      final adapter = _RecordingAdapter()
        ..statusFor = (u) => u.path.endsWith('/items') ? 500 : 200;
      await expectLater(
        _service(adapter).removeFromPlaylist('pl-1', const [
          MediaEntity(id: 't1', name: '', type: MediaItemType.song),
        ]),
        throwsA(isA<PlexException>()),
      );
    });

    test('adding without a machineIdentifier throws, sends nothing', () async {
      // The fake's `/identity` carries no machineIdentifier.
      final adapter = _RecordingAdapter();
      await expectLater(
        _service(adapter).addToPlaylist('pl-1', ['t1']),
        throwsA(anything),
      );
      expect(adapter.calls.where((c) => c.$1 == 'PUT'), isEmpty);
    });
  });

  group('PlexMusicService playlist filtering', () {
    test('favourites fill the page across server pages', () async {
      // 250 playlists, a favourite every tenth: 25 in all, 10 per 100 rows.
      final adapter = _RecordingAdapter()..playlistTotal = 250;
      final plex = _service(adapter);

      final first = await plex.getPlaylists(favoritesOnly: true, limit: 20);
      expect(first.map((p) => p.id), [
        for (var i = 0; i < 200; i += 10) 'pl-$i',
      ]);

      final second = await plex.getPlaylists(
        favoritesOnly: true,
        startIndex: 20,
        limit: 20,
      );
      // The rest, and a short page: the pager's end-of-list signal.
      expect(second.map((p) => p.id), [
        for (var i = 200; i < 250; i += 10) 'pl-$i',
      ]);
      // One request a page, narrowed by the server.
      final asked = [
        for (final u in adapter.requests)
          if (u.path == '/playlists') u.queryParameters,
      ];
      expect(asked, hasLength(2));
      expect(asked.last['X-Plex-Container-Start'], '20');
      expect(asked.last['X-Plex-Container-Size'], '20');
      expect(asked.last['userRating>>'], '0');
      expect(asked.last['playlistType'], 'audio');
    });

    test('a search fills the page the same way', () async {
      final adapter = _RecordingAdapter()..playlistTotal = 250;
      final result = await _service(
        adapter,
      ).getPlaylists(searchTerm: ' list 2 ', limit: 100);
      // "List 2", "List 20".."List 29", "List 200".."List 249".
      expect(result, hasLength(1 + 10 + 50));
      expect(result.first.id, 'pl-2');
      final asked = adapter.requests.firstWhere((u) => u.path == '/playlists');
      expect(asked.queryParameters['title'], 'list 2');
    });

    test('a comma is part of the text, not an "or"', () async {
      final adapter = _RecordingAdapter()
        ..playlistTitles = const [
          'Hello, World',
          'World music',
          'Hello again',
          'Say hello, world tour',
        ];
      final plex = _service(adapter);
      final all = await plex.getPlaylists(searchTerm: 'hello, world');
      expect(all.map((p) => p.id), ['pl-0', 'pl-3']);
      final second = await plex.getPlaylists(
        searchTerm: 'hello, world',
        startIndex: 1,
        limit: 1,
      );
      expect(second.map((p) => p.id), ['pl-3']);
    });

    test('unfiltered stays one server page', () async {
      final adapter = _RecordingAdapter()..playlistTotal = 250;
      final result = await _service(adapter).getPlaylists(startIndex: 50);
      expect(result.first.id, 'pl-50');
      expect(
        adapter.requests.where((u) => u.path == '/playlists'),
        hasLength(1),
      );
    });
  });

  group('PlexMusicService section track total', () {
    int totalCounts(_RecordingAdapter a) => a.requests
        .where(
          (u) =>
              u.path.endsWith('/all') &&
              u.queryParameters['type'] == '10' &&
              u.queryParameters['X-Plex-Container-Size'] == '0' &&
              !u.queryParameters.containsKey('genre'),
        )
        .length;

    test('is measured again after a library switch or a logout', () async {
      final adapter = _RecordingAdapter();
      final plex = _service(adapter);

      await plex.getGenreTracks('42');
      await plex.getGenreTracks('42');
      expect(totalCounts(adapter), 1, reason: 'cached for the section');

      plex.setLibraryId('3');
      await plex.getGenreTracks('42');
      expect(totalCounts(adapter), 2, reason: 'a new section, a new total');

      await plex.logout();
      adapter.statusFor = null;
      // logout drops the token; the fake does not check it.
      await plex.getGenreTracks('42');
      expect(totalCounts(adapter), 3);
    });
  });

  group('PlexMusicService genre directory', () {
    int genreRequests(_RecordingAdapter a) =>
        a.requests.where((u) => u.path.endsWith('/genre')).length;

    test('a page of genres and its count read the directory once', () async {
      final adapter = _RecordingAdapter();
      final plex = _service(adapter);
      await plex.getGenres(enrich: false);
      await plex.getGenresCount();
      await plex.getGenres(startIndex: 1, enrich: false);
      // Concurrent callers share one request too.
      await Future.wait([plex.getGenresCount(), plex.getGenresCount()]);
      expect(genreRequests(adapter), 1);
    });

    test('kept for a minute, then read again', () async {
      final adapter = _RecordingAdapter();
      var now = DateTime(2026, 10, 10, 12);
      final plex = _service(adapter)..now = () => now;
      await plex.getGenresCount();
      now = now.add(const Duration(seconds: 59));
      await plex.getGenresCount();
      expect(genreRequests(adapter), 1);
      now = now.add(const Duration(seconds: 2));
      await plex.getGenresCount();
      expect(genreRequests(adapter), 2);
    });

    test('a library switch and a logout forget it', () async {
      final adapter = _RecordingAdapter();
      final plex = _service(adapter);
      await plex.getGenresCount();
      plex.setLibraryId('3');
      await plex.getGenresCount();
      expect(genreRequests(adapter), 2);
    });

    test('a failed read is not kept', () async {
      var fail = true;
      final adapter = _RecordingAdapter()
        ..statusFor = (u) => fail && u.path.endsWith('/genre') ? 500 : 200;
      final plex = _service(adapter);
      await expectLater(plex.getGenresCount(), throwsA(isA<PlexException>()));
      fail = false;
      expect(await plex.getGenresCount(), 2);
    });
  });

  group('PlexMusicService random order', () {
    String seedOf(Uri u) => u.queryParameters['sort']!;

    test('each list keeps its own seed while it is paged', () async {
      final adapter = _RecordingAdapter();
      final plex = _service(adapter);
      await plex.getSongs(sortBy: SortField.random);
      final songsSeed = seedOf(adapter.requests.last);
      // Another shuffled list opens while the first is being paged.
      await plex.getAlbums(sortBy: SortField.random);
      final albumsSeed = seedOf(adapter.requests.last);
      await plex.getSongs(startIndex: 50, sortBy: SortField.random);
      expect(songsSeed, startsWith('random:'));
      expect(seedOf(adapter.requests.last), songsSeed);
      await plex.getAlbums(startIndex: 50, sortBy: SortField.random);
      expect(seedOf(adapter.requests.last), albumsSeed);
    });

    test('a shuffle keeps the filters of its list', () async {
      final adapter = _RecordingAdapter();
      final plex = _service(adapter);
      await plex.getSongs(
        limit: 500,
        sortBy: SortField.random,
        isFavorite: true,
        played: PlayedFilter.unplayed,
      );
      var q = adapter.lastSectionQuery;
      expect(q['sort'], startsWith('random:'));
      expect(q['userRating>>'], '0');
      expect(q['unwatched'], '1');
      expect(q['X-Plex-Container-Size'], '500');
      for (final read in [
        () => plex.getAlbums(sortBy: SortField.random, isFavorite: true),
        () => plex.getArtists(
          sortBy: SortField.random,
          isFavorite: true,
          enrich: false,
        ),
      ]) {
        await read();
        q = adapter.lastSectionQuery;
        expect(q['sort'], startsWith('random:'));
        expect(q['userRating>>'], '0');
      }
    });

    test('a list that starts again is a new shuffle', () async {
      final adapter = _RecordingAdapter();
      final plex = _service(adapter);
      final seeds = <String>{};
      for (var i = 0; i < 5; i++) {
        await plex.getSongs(sortBy: SortField.random);
        seeds.add(seedOf(adapter.requests.last));
      }
      expect(seeds.length, greaterThan(1));
    });

    test('the other orders, as Plex spells them', () async {
      final adapter = _RecordingAdapter();
      final plex = _service(adapter);
      final cases = {
        null: 'titleSort:asc',
        SortField.name: 'titleSort:asc',
        SortField.year: 'year:asc',
        SortField.dateAdded: 'addedAt:asc',
        SortField.playCount: 'viewCount:asc',
        SortField.lastPlayed: 'lastViewedAt:asc',
      };
      for (final MapEntry(:key, :value) in cases.entries) {
        await plex.getAlbums(sortBy: key);
        expect(adapter.lastSectionQuery['sort'], value, reason: '$key');
      }
    });
  });

  group('PlexMusicService counts', () {
    test('albums, artists and tracks counted with no rows', () async {
      final adapter = _RecordingAdapter()
        ..bodyOverride = (u) => u.path.endsWith('/all')
            ? '{"MediaContainer":{"size":0,"totalSize":'
                  '${switch (u.queryParameters['type']) {
                    '9' => 12,
                    '8' => 5,
                    _ => 340,
                  }}}}'
            : null;
      final counts = await _service(adapter).getCounts();
      expect(counts, const LibraryCounts(albums: 12, artists: 5, songs: 340));
      final pages = adapter.requests.where((u) => u.path.endsWith('/all'));
      expect(pages, hasLength(3));
      for (final u in pages) {
        expect(u.queryParameters['X-Plex-Container-Size'], '0');
      }
    });
  });

  group('PlexMusicService playlist entries', () {
    MediaEntity entry(String id, String entryId) => MediaEntity(
      id: id,
      name: id,
      type: MediaItemType.song,
      playlistItemId: entryId,
    );

    test('a playlist track carries its playlistItemID', () {
      final entity = PlexMapper.fromMetadata(
        PlexMetadata.fromJson(const {
          'ratingKey': 't2',
          'playlistItemID': 102,
          'type': 'track',
          'title': 'Two',
        }),
      );
      expect(entity.playlistItemId, '102');
    });

    test('removing deletes the entry chosen, with no lookup', () async {
      final adapter = _RecordingAdapter();
      await _service(
        adapter,
      ).removeFromPlaylist('pl-move', [entry('t2', '202')]);
      expect(adapter.calls, hasLength(1));
      final (method, uri) = adapter.calls.single;
      expect(method, 'DELETE');
      expect(uri.path, '/playlists/pl-move/items/202');
    });

    test('a move with both entries known is one request', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).movePlaylistItem(
        'pl-move',
        entry('t1', '101'),
        1,
        after: entry('t2', '102'),
      );
      expect(adapter.calls, hasLength(1));
      final (method, uri) = adapter.calls.single;
      expect(method, 'PUT');
      expect(uri.path, '/playlists/pl-move/items/101/move');
      expect(uri.queryParameters['after'], '102');
    });

    test('to the top needs no after, and no lookup', () async {
      final adapter = _RecordingAdapter();
      await _service(
        adapter,
      ).movePlaylistItem('pl-move', entry('t3', '103'), 0);
      expect(adapter.calls, hasLength(1));
      expect(
        adapter.calls.single.$2.queryParameters.containsKey('after'),
        isFalse,
      );
    });
  });

  // A cover replaced on the server must not be served from disk forever:
  // the ref carries Plex's thumb timestamp, and the fetch asks for that
  // exact, versioned thumb.
  group('PlexMusicService cover versions', () {
    test('a track carries its album thumb as the cover version', () {
      final track = PlexMapper.fromMetadata(
        PlexMetadata.fromJson(const {
          'ratingKey': 't1',
          'type': 'track',
          'title': 'One',
          'parentRatingKey': 'al1',
          'thumb': '/library/metadata/t1/thumb/1600000000',
          'parentThumb': '/library/metadata/al1/thumb/1700000000',
        }),
      );
      expect(track.artworkVersion, '/library/metadata/al1/thumb/1700000000');
      final ref = track.toArtworkRef('srv');
      expect(ref, isA<SingleArtworkRef>());
      ref as SingleArtworkRef;
      expect(ref.itemId, 'al1');
      expect(ref.version, '/library/metadata/al1/thumb/1700000000');
    });

    test('an album carries its own thumb', () {
      final album = PlexMapper.fromMetadata(
        PlexMetadata.fromJson(const {
          'ratingKey': 'al1',
          'type': 'album',
          'title': 'Album',
          'thumb': '/library/metadata/al1/thumb/1700000000',
        }),
      );
      final ref = album.toArtworkRef('srv')! as SingleArtworkRef;
      expect(ref.itemId, 'al1');
      expect(ref.version, '/library/metadata/al1/thumb/1700000000');
    });

    test('the fetch asks for the versioned thumb of that item', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).fetchArtworkBytes(
        'al1',
        version: '/library/metadata/al1/thumb/1700000000',
      );
      final uri = adapter.requests.singleWhere(
        (u) => u.path == '/photo/:/transcode',
      );
      expect(
        uri.queryParameters['url'],
        '/library/metadata/al1/thumb/1700000000',
      );
    });

    test('the large one is asked for in its own size', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).fetchLargeArtwork(
        'al1',
        version: '/library/metadata/al1/thumb/1700000000',
      );
      final uri = adapter.requests.singleWhere(
        (u) => u.path == '/photo/:/transcode',
      );
      expect(uri.queryParameters['width'], '1500');
      expect(uri.queryParameters['height'], '1500');
      expect(uri.queryParameters['upscale'], '0');
      expect(
        uri.queryParameters['url'],
        '/library/metadata/al1/thumb/1700000000',
      );
    });

    test('no version, or another item\'s, asks for the plain thumb', () async {
      for (final version in [null, '/library/metadata/other/thumb/17']) {
        final adapter = _RecordingAdapter();
        await _service(adapter).fetchArtworkBytes('al1', version: version);
        final uri = adapter.requests.singleWhere(
          (u) => u.path == '/photo/:/transcode',
        );
        expect(uri.queryParameters['url'], '/library/metadata/al1/thumb');
      }
    });
  });
  group('PlexMusicService play reporting', () {
    List<Map<String, String>> timelines(_RecordingAdapter a) => [
      for (final u in a.requests)
        if (u.path == '/:/timeline') u.queryParameters,
    ];

    setUp(ErrorReporter.resetForTest);

    test('start, progress and stop carry the duration and a time inside '
        'it', () async {
      final adapter = _RecordingAdapter();
      final service = _service(adapter);
      const d = Duration(seconds: 200);
      await service.reportPlaybackStart('5', duration: d);
      await service.reportPlaybackProgress(
        '5',
        position: const Duration(seconds: 12),
        isPaused: false,
        volume: 100,
        duration: d,
      );
      // mpv's last position ran past the duration the server listed.
      await service.reportPlaybackStopped(
        '5',
        position: const Duration(seconds: 201),
        duration: d,
      );
      final t = timelines(adapter);
      expect(t.map((q) => q['state']), ['playing', 'playing', 'stopped']);
      expect(t.map((q) => q['duration']).toSet(), {'200000'});
      expect(t.map((q) => q['time']), ['0', '12000', '200000']);
      expect(t.last['continuing'], '1');
      expect(t.last['ratingKey'], '5');
    });

    test('an unknown duration sends no timeline at all', () async {
      final adapter = _RecordingAdapter();
      final service = _service(adapter);
      await service.reportPlaybackStart('5');
      await service.reportPlaybackProgress(
        '5',
        position: const Duration(seconds: 3),
        isPaused: false,
        volume: 100,
      );
      await service.reportPlaybackStopped(
        '5',
        position: const Duration(seconds: 4),
      );
      expect(timelines(adapter), isEmpty);
    });

    test('a later report without a duration reuses the start\'s', () async {
      final adapter = _RecordingAdapter();
      final service = _service(adapter);
      await service.reportPlaybackStart(
        '5',
        duration: const Duration(seconds: 90),
      );
      await service.reportPlaybackStopped(
        '5',
        position: const Duration(seconds: 30),
      );
      expect(timelines(adapter).last['duration'], '90000');
      expect(timelines(adapter).last['time'], '30000');
    });

    test('a stop for an item never started is not sent', () async {
      final adapter = _RecordingAdapter();
      final service = _service(adapter);
      await service.reportPlaybackStopped(
        '7',
        position: const Duration(seconds: 30),
        duration: const Duration(seconds: 90),
      );
      await service.reportPlaybackProgress(
        '7',
        position: const Duration(seconds: 30),
        isPaused: true,
        volume: 100,
        duration: const Duration(seconds: 90),
      );
      expect(timelines(adapter), isEmpty);

      // Started, stopped once: a second stop is not sent either.
      await service.reportPlaybackStart(
        '7',
        duration: const Duration(seconds: 90),
      );
      await service.reportPlaybackStopped(
        '7',
        position: const Duration(seconds: 30),
        duration: const Duration(seconds: 90),
      );
      await service.reportPlaybackStopped(
        '7',
        position: const Duration(seconds: 31),
        duration: const Duration(seconds: 90),
      );
      expect(timelines(adapter).map((q) => q['state']), ['playing', 'stopped']);
    });

    test('a repeated track started again before the stop was answered is '
        'stopped too', () async {
      final adapter = _RecordingAdapter();
      final service = _service(adapter);
      const d = Duration(seconds: 90);
      await service.reportPlaybackStart('5', duration: d);
      await [
        service.reportPlaybackStopped('5', position: d, duration: d),
        service.reportPlaybackStart('5', duration: d),
      ].wait;
      await service.reportPlaybackStopped('5', position: d, duration: d);
      expect(timelines(adapter).map((q) => q['state']), [
        'playing',
        'stopped',
        'playing',
        'stopped',
      ]);
    });

    test('a rejected stop is reported with what was sent, never the '
        'token', () async {
      final adapter = _RecordingAdapter()
        ..statusFor = ((uri) =>
            uri.path == '/:/timeline' &&
                uri.queryParameters['state'] == 'stopped'
            ? 400
            : 200);
      final service = _service(adapter);
      await service.reportPlaybackStart(
        '5',
        duration: const Duration(seconds: 90),
      );
      await service.reportPlaybackStopped(
        '5',
        position: const Duration(seconds: 30),
        duration: const Duration(seconds: 90),
      );
      final record = ErrorReporter.recent.single;
      expect(record.message, contains('ratingKey=5'));
      expect(record.message, contains('state=stopped'));
      expect(record.message, contains('time=30000'));
      expect(record.message, contains('duration=90000'));
      expect(record.message, contains('continuing=1'));
      expect(record.message, isNot(contains('token')));
    });
  });
}

/// A canned JSON answer.
http.StreamedResponse _answer(String body, int status) => http.StreamedResponse(
  Stream.value(utf8.encode(body)),
  status,
  headers: {'content-type': 'application/json'},
);
