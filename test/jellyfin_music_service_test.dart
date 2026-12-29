import 'dart:convert';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:flumael/infrastructure/domain/lyrics.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/playlist_groups.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/servers/jellyfin/jellyfin_mapper.dart';
import 'package:flumael/infrastructure/servers/jellyfin/jellyfin_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Records every request URI and answers with canned Jellyfin envelopes.
///
/// Same rationale as the Plex suite: Jellyfin drops query parameters it
/// doesn't recognise, so a filter or a scope that doesn't reach the wire
/// fails silently by widening the result set.
class _RecordingAdapter extends http.BaseClient {
  final List<Uri> requests = [];

  /// Method + URI of every request, for calls that change something.
  final List<(String, Uri)> calls = [];

  /// The JSON body of every request that has one, by path.
  final List<(String, Map<String, dynamic>)> bodies = [];

  /// The HTTP status to answer [Uri] with; null or 200 is a normal answer.
  int Function(Uri uri)? statusFor;

  /// How many songs a shuffled list has; more than a few have ids as long as
  /// the server's own.
  int shuffled = 7;
  String shuffledId(int i) => shuffled > 7 ? '$i'.padLeft(32, 'a') : 'r$i';

  /// The server's views include a music library.
  bool hasMusicLibrary = true;

  Map<String, String> get lastItemsQuery =>
      requests.lastWhere((u) => u.path == '/Items').queryParameters;

  /// Multi-value view of the last `/Items` query.
  ///
  /// dart_jellyfin sends every multi-value parameter as one repeated parameter
  /// per value (`genreIds=a&genreIds=b`), and `Uri.queryParameters` silently
  /// keeps only the last of those, so anything list-shaped has to be asserted
  /// through here.
  Map<String, List<String>> get lastItemsQueryAll =>
      requests.lastWhere((u) => u.path == '/Items').queryParametersAll;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request.url);
    calls.add((request.method, request.url));
    if (request is http.Request && request.body.isNotEmpty) {
      bodies.add((
        request.url.path,
        jsonDecode(request.body) as Map<String, dynamic>,
      ));
    }
    if (request.url.path == '/Audio/unreachable/Lyrics') {
      throw http.ClientException('Connection refused', request.url);
    }
    final status = statusFor?.call(request.url) ?? 200;
    if (status != 200) {
      return _answer('{}', status);
    }
    return _answer(_bodyFor(request.url), 200);
  }

  String _bodyFor(Uri uri) {
    if (uri.path.endsWith('/InstantMix')) {
      return '''
{"Items":[
  {"Id":"mix-1","Name":"One","Type":"Audio","AlbumId":"al-9"},
  {"Id":"mix-album","Name":"Not a song","Type":"MusicAlbum"},
  {"Id":"mix-2","Name":"Two","Type":"Audio","AlbumId":"al-9"}
],"TotalRecordCount":3}''';
    }
    if (uri.path == '/Playlists/pl-move/Items') {
      return '''
{"Items":[
  {"Id":"t1","PlaylistItemId":"e1","Name":"One","Type":"Audio"},
  {"Id":"t2","PlaylistItemId":"e2","Name":"Two","Type":"Audio"}
],"TotalRecordCount":2}''';
    }
    if (uri.path.contains('/Move/')) return '{}';
    if (uri.path == '/Items/Counts') {
      return '{"AlbumCount":12,"ArtistCount":5,"SongCount":340,'
          '"MovieCount":3}';
    }
    // A shuffled list: the ids, light (no fields, no images).
    if (uri.path == '/Items' &&
        uri.queryParametersAll['sortBy']?.contains('Random') == true) {
      return '{"Items":[${[for (var i = 1; i <= shuffled; i++) '{"Id":"${shuffledId(i)}","Name":"","Type":"Audio"}'].join(',')}]}';
    }
    // Asked by id: answered in reverse, as a server may.
    final ids = uri.queryParametersAll['ids'];
    if (uri.path == '/Items' && ids != null && ids.isNotEmpty) {
      return '{"Items":[${[for (final id in ids.reversed) '{"Id":"$id","Name":"Song $id","Type":"Audio"}'].join(',')}]}';
    }
    if (uri.path == '/UserViews' && !hasMusicLibrary) {
      return '{"Items":[{"Id":"movie-view","Name":"Films",'
          '"CollectionType":"movies"}],"TotalRecordCount":1}';
    }
    if (uri.path == '/UserViews') {
      return '''
{"Items":[
  {"Id":"music-view","Name":"Music","CollectionType":"music"},
  {"Id":"movie-view","Name":"Films","CollectionType":"movies"}
],"TotalRecordCount":2}''';
    }
    if (uri.path == '/Genres') {
      return '''
{"Items":[
  {"Id":"genre-rock","Name":"Rock","Type":"MusicGenre","ImageTags":{}},
  {"Id":"genre-jazz","Name":"Jazz","Type":"MusicGenre","ImageTags":{}}
],"TotalRecordCount":2}''';
    }
    if (uri.path == '/Audio/track-1/Lyrics') {
      // One word-synced line plus one plain one, in the shape Jellyfin's
      // own ELRC reader produces: `Position`/`EndPosition` bound the word
      // itself, so the spaces between words are in neither cue's range.
      // 1 tick = 100ns, so 10 000 000 ticks = 1s.
      return '''
{"Lyrics":[
  {"Start":10000000,"Text":"alpha beta gamma","Cues":[
     {"Start":10000000,"End":15000000,"Position":0,"EndPosition":5},
     {"Start":15000000,"End":20000000,"Position":6,"EndPosition":10},
     {"Start":20000000,"End":25000000,"Position":11,"EndPosition":16}
  ]},
  {"Start":300000000,"Text":"delta epsilon"}
]}''';
    }
    // `/Items` — echo the genre asked for into the album id so a test can
    // tell one filtered page from another.
    final genre = uri.queryParameters['genreIds'] ?? 'none';
    return '''
{"Items":[
  {"Id":"album-$genre","Name":"Album for $genre","Type":"MusicAlbum",
   "ImageTags":{"Primary":"tag-$genre"}}
],"TotalRecordCount":1}''';
  }
}

MediaEntity _entry(String id, {String? entry}) => MediaEntity(
  id: id,
  name: id,
  type: MediaItemType.song,
  playlistItemId: entry,
);

JellyfinMusicService _service(_RecordingAdapter adapter) {
  final client = JellyfinClient(
    credentials: const JellyfinCredentials(
      client: 'Flumael',
      device: 'test',
      deviceId: 'test-device',
      version: '0.0.0-test',
    ),
    baseUrl: 'http://jellyfin.test:8096',
    httpClient: adapter,
  );
  client.setSession(token: 'token', userId: 'user-1');
  return JellyfinMusicService(client);
}

void main() {
  group('JellyfinMusicService radio (instant mix)', () {
    const cases = <(MediaItemType, String)>[
      (MediaItemType.song, '/Songs/seed-1/InstantMix'),
      (MediaItemType.album, '/Albums/seed-1/InstantMix'),
      (MediaItemType.artist, '/Artists/seed-1/InstantMix'),
      (MediaItemType.playlist, '/Playlists/seed-1/InstantMix'),
      // The /MusicGenres variants are obsolete in Jellyfin 12.
      (MediaItemType.genre, '/Items/seed-1/InstantMix'),
    ];
    for (final (type, path) in cases) {
      test('a ${type.name} seed asks $path, with the music fields', () async {
        final adapter = _RecordingAdapter();
        final service = _service(adapter);
        final mix = await service.getRadio(
          MediaEntity(id: 'seed-1', name: 'Seed', type: type),
          limit: 40,
        );

        final uri = adapter.requests.single;
        expect(uri.path, path);
        expect(uri.queryParameters['limit'], '40');
        expect(uri.queryParameters['userId'], 'user-1');
        // Without `fields` the mix comes back without MediaSources/Genres.
        expect(uri.queryParametersAll['fields'], contains('MediaSources'));
        expect(uri.queryParametersAll['fields'], contains('Genres'));
        // Songs only: a mix item of another kind cannot be queued.
        expect(mix.map((e) => e.id), ['mix-1', 'mix-2']);
      });
    }

    test('a kind with no mix asks nothing', () async {
      final adapter = _RecordingAdapter();
      final mix = await _service(adapter).getRadio(
        const MediaEntity(id: 'c', name: 'C', type: MediaItemType.collection),
      );
      expect(mix, isEmpty);
      expect(adapter.requests, isEmpty);
    });

    test('a server error is thrown, not an empty radio', () async {
      final adapter = _RecordingAdapter()..statusFor = (_) => 500;
      await expectLater(
        _service(adapter).getRadio(
          const MediaEntity(id: 's', name: 'S', type: MediaItemType.song),
        ),
        throwsA(anything),
      );
    });
  });

  group('JellyfinMusicService genres', () {
    test('getGenreAlbums scopes to the selected music library', () async {
      final adapter = _RecordingAdapter();
      final albums = await _service(adapter).getGenreAlbums('genre-rock');

      expect(albums.single.id, 'album-genre-rock');
      expect(adapter.lastItemsQueryAll['genreIds'], ['genre-rock']);
      // Without parentId the query spans every library on the server, so
      // a second music library's albums would leak into the genre page.
      expect(adapter.lastItemsQuery['parentId'], 'music-view');
      expect(adapter.lastItemsQuery['recursive'], 'true');
      expect(adapter.lastItemsQueryAll['includeItemTypes'], ['MusicAlbum']);
      // A grid of albums asks for what it draws — not MediaSources and
      // the rest of the music set — and for no total it never reads.
      expect(
        adapter.lastItemsQueryAll['fields'],
        JellyfinItemsApi.browseFields,
      );
      expect(adapter.lastItemsQuery['enableTotalRecordCount'], 'false');
    });

    test(
      'getGenres enriches each genre through its own scoped query',
      () async {
        final adapter = _RecordingAdapter();
        final genres = await _service(adapter).getGenres();

        expect(genres.map((g) => g.id), ['genre-rock', 'genre-jazz']);
        final itemQueries = adapter.requests
            .where((u) => u.path == '/Items')
            .map((u) => u.queryParameters);
        expect(itemQueries.map((q) => q['genreIds']).toSet(), {
          'genre-rock',
          'genre-jazz',
        });
        expect(itemQueries.every((q) => q['parentId'] == 'music-view'), isTrue);
        // The genre list and its per-genre album pages must be scoped
        // alike, or the tile count disagrees with the page it opens.
        // Count and composite cover both come from that one page.
        expect(genres.every((g) => g.childCount == 1), isTrue);
        expect(genres.first.imageTag, startsWith('composite://genre-rock'));
      },
    );

    test('getGenreTracks narrows to audio in one request', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).getGenreTracks('genre-rock', limit: 80);

      expect(adapter.lastItemsQueryAll['genreIds'], ['genre-rock']);
      // Audio, not MusicAlbum: the whole point of this endpoint is
      // skipping the album → tracks-per-album walk that cost one round
      // trip per album.
      expect(adapter.lastItemsQueryAll['includeItemTypes'], ['Audio']);
      expect(adapter.lastItemsQuery['parentId'], 'music-view');
      expect(adapter.lastItemsQuery['limit'], '80');
      // The recommendation engine scores genre affinity off the `Genres`
      // field; dropping the explicit field set would return it empty and
      // the genre mixes would silently stop being about genres.
      expect(adapter.lastItemsQueryAll['fields'], contains('Genres'));

      // Exactly one /Items call plus the one-off library lookup — no
      // per-album fan-out.
      expect(adapter.requests.where((u) => u.path == '/Items'), hasLength(1));
    });

    test('the genre list itself is scoped to the music library', () async {
      final adapter = _RecordingAdapter();
      final genres = await _service(adapter).getGenres(enrich: false);

      // `/Genres` under the music library answers the MusicGenre items —
      // the ids genre filters and instant mixes take. `/MusicGenres` is
      // deprecated.
      expect(
        adapter.requests.map((u) => u.path),
        isNot(contains('/MusicGenres')),
      );
      final genreQuery = adapter.requests
          .firstWhere((u) => u.path == '/Genres')
          .queryParameters;
      expect(genreQuery['parentId'], 'music-view');
      // Image tags always come: they are no field.
      expect(genreQuery['fields'], 'ItemCounts');
      expect(genres.map((g) => g.id), ['genre-rock', 'genre-jazz']);
    });

    test('no music library: the whole server\'s genres of tracks', () async {
      // A mixed library is no `music` view. `/Genres` without a parentId
      // answers the Genre items, narrowed to tracks' genres.
      final adapter = _RecordingAdapter()..hasMusicLibrary = false;
      await _service(adapter).getGenres(enrich: false);
      final q = adapter.requests
          .firstWhere((u) => u.path == '/Genres')
          .queryParametersAll;
      expect(q['parentId'], isNull);
      expect(q['includeItemTypes'], ['Audio']);
    });
  });

  group('JellyfinMusicService filters', () {
    // These are typed `isPlayed` / `isFavorite` parameters, not entries of the
    // `filters=` list.
    test('PlayedFilter maps onto the tri-state isPlayed parameter', () async {
      final adapter = _RecordingAdapter();
      final service = _service(adapter);

      await service.getSongs(played: PlayedFilter.played);
      expect(adapter.lastItemsQuery['isPlayed'], 'true');

      await service.getSongs(played: PlayedFilter.unplayed);
      expect(adapter.lastItemsQuery['isPlayed'], 'false');

      // "any" must omit the parameter — sending isPlayed=false here would
      // silently turn every unfiltered list into an unplayed-only list.
      await service.getSongs();
      expect(adapter.lastItemsQuery.containsKey('isPlayed'), isFalse);
      expect(adapter.lastItemsQuery.containsKey('filters'), isFalse);
    });

    test('isFavorite combines with the play-state narrowing', () async {
      final adapter = _RecordingAdapter();
      await _service(
        adapter,
      ).getAlbums(isFavorite: true, played: PlayedFilter.played);

      expect(adapter.lastItemsQuery['isFavorite'], 'true');
      expect(adapter.lastItemsQuery['isPlayed'], 'true');
    });

    test('isFavorite is omitted rather than sent false', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).getAlbums();

      expect(adapter.lastItemsQuery.containsKey('isFavorite'), isFalse);
    });
  });

  group('JellyfinMusicService lyrics', () {
    test('word cues keep the spaces between the words', () async {
      final raw = await _service(_RecordingAdapter()).getLyrics('track-1');

      // Slicing each cue to its own EndPosition drops every character no
      // cue claims — which is exactly the spaces — and the line comes out
      // as "alphabetagamma".
      expect(raw, contains('<00:01.00>alpha <00:01.50>beta <00:02.00>gamma'));

      final doc = parseLyrics(raw);
      expect(doc.lines.first.syllables.map((s) => s.text), [
        'alpha ',
        'beta ',
        'gamma',
      ]);
      expect(doc.lines.first.text, 'alpha beta gamma');
    });

    test('the last cue\'s End becomes the line end', () async {
      final doc = parseLyrics(
        await _service(_RecordingAdapter()).getLyrics('track-1'),
      );
      // Without it the final word's highlight runs on a 500ms guess.
      expect(doc.lines.first.endTime, const Duration(milliseconds: 2500));
      expect(
        doc.lines.first.syllables.last.endTime,
        const Duration(milliseconds: 2500),
      );
    });

    test('a line with no cues stays a plain synced line', () async {
      final doc = parseLyrics(
        await _service(_RecordingAdapter()).getLyrics('track-1'),
      );
      expect(doc.lines.last.startTime, const Duration(seconds: 30));
      expect(doc.lines.last.text, 'delta epsilon');
      expect(doc.lines.last.syllables, isEmpty);
    });
  });

  group('JellyfinMusicService playlist reorder', () {
    test('moves the playlist entry, not the track id', () async {
      final adapter = _RecordingAdapter();
      // An entity without its entry id (listed elsewhere): looked up.
      await _service(adapter).movePlaylistItem(
        'pl-move',
        const MediaEntity(id: 't2', name: '', type: MediaItemType.song),
        0,
      );
      final (method, uri) = adapter.calls.lastWhere(
        (c) => c.$2.path.contains('/Move/'),
      );
      expect(method, 'POST');
      expect(uri.path, '/Playlists/pl-move/Items/e2/Move/0');
    });
  });

  group('JellyfinMusicService lyrics failures', () {
    // "Could not reach the server" is not "this track has no lyrics": the
    // player keeps asking only if the failure reaches it.
    test('a network failure is rethrown, not read as no lyrics', () async {
      final adapter = _RecordingAdapter();
      await expectLater(
        _service(adapter).getLyrics('unreachable'),
        throwsA(isA<JellyfinException>()),
      );
    });

    test('a server that fails is said; a 404 is only no lyrics', () async {
      ErrorReporter.resetForTest();
      addTearDown(ErrorReporter.resetForTest);
      final adapter = _RecordingAdapter()..statusFor = (_) => 404;
      expect(await _service(adapter).getLyrics('t1'), isNull);
      expect(ErrorReporter.recent, isEmpty);

      adapter.statusFor = (_) => 500;
      await expectLater(
        _service(adapter).getLyrics('t1'),
        throwsA(isA<JellyfinException>()),
      );
    });
  });

  group('JellyfinMusicService play reporting', () {
    test(
      'a transcoded session is reported as one, the others are not',
      () async {
        final adapter = _RecordingAdapter();
        final jellyfin = _service(adapter);
        await jellyfin.getStreamUrl(
          't1',
          playSessionId: 's1',
          maxStreamingBitrate: 128000,
        );
        await jellyfin.getStreamUrl('t2', playSessionId: 's2');

        Future<List<Object?>> methods(String item, String session) async {
          adapter.bodies.clear();
          await jellyfin.reportPlaybackStart(item, playSessionId: session);
          await jellyfin.reportPlaybackProgress(
            item,
            position: Duration.zero,
            isPaused: false,
            volume: 100,
            playSessionId: session,
          );
          return [for (final (_, body) in adapter.bodies) body['PlayMethod']];
        }

        expect(await methods('t1', 's1'), ['Transcode', 'Transcode']);
        expect(await methods('t2', 's2'), ['DirectPlay', 'DirectPlay']);
        // The queue goes back to a track that was stopped.
        await jellyfin.reportPlaybackStopped(
          't1',
          position: Duration.zero,
          playSessionId: 's1',
        );
        expect(await methods('t1', 's1'), ['Transcode', 'Transcode']);
      },
    );
  });

  group('JellyfinMusicService whole lists', () {
    // `_getItems` defaults to 50 rows. Without a limit of their own these three
    // would cut every album, playlist and artist to 50 tracks: on the page, on
    // Play, in a download and in a room.
    final whole = <String, Future<Object?> Function(JellyfinMusicService)>{
      'getAlbumTracks': (s) => s.getAlbumTracks('album-1'),
      'getArtistTracks': (s) => s.getArtistTracks('artist-1'),
    };
    for (final MapEntry(key: name, value: read) in whole.entries) {
      test('$name asks for every track', () async {
        final adapter = _RecordingAdapter();
        await read(_service(adapter));
        expect(adapter.lastItemsQuery.containsKey('limit'), isFalse);
        expect(adapter.lastItemsQueryAll['includeItemTypes'], ['Audio']);
      });
    }

    test('getPlaylistTracks reads the playlist itself, every entry', () async {
      final adapter = _RecordingAdapter();
      final tracks = await _service(adapter).getPlaylistTracks('pl-move');
      final uri = adapter.requests.single;
      expect(uri.path, '/Playlists/pl-move/Items');
      expect(uri.queryParameters.containsKey('limit'), isFalse);
      expect(uri.queryParametersAll['fields'], contains('MediaSources'));
      // Each entry carries its own id: a removal or a move names it.
      expect(tracks.map((t) => t.playlistItemId), ['e1', 'e2']);
    });

    test('paged lists keep their page size', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).getAlbums();
      expect(adapter.lastItemsQuery['limit'], '50');
    });
  });

  group('JellyfinMusicService playlists', () {
    test('favourites are narrowed by the server', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).getPlaylists(favoritesOnly: true);
      final query = adapter.requests
          .firstWhere(
            (u) =>
                u.path == '/Items' &&
                u.queryParametersAll['includeItemTypes']!.contains('Playlist'),
          )
          .queryParameters;
      expect(query['isFavorite'], 'true');
    });

    test('without the filter, no isFavorite is sent', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).getPlaylists();
      final query = adapter.requests
          .firstWhere(
            (u) =>
                u.path == '/Items' &&
                u.queryParametersAll['includeItemTypes']!.contains('Playlist'),
          )
          .queryParameters;
      expect(query.containsKey('isFavorite'), isFalse);
    });
  });

  group('JellyfinMusicService covers', () {
    test('asks for a JPEG at the cache quality', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).fetchArtworkBytes('album-1');
      final uri = adapter.requests.singleWhere(
        (u) => u.path == '/Items/album-1/Images/Primary',
      );
      expect(uri.queryParameters['format'], 'Jpg');
      expect(uri.queryParameters['quality'], '85');
      expect(uri.queryParameters['maxWidth'], '512');
      expect(uri.queryParameters['maxHeight'], '512');
    });
  });

  group('JellyfinMusicService long lists', () {
    final ids = [for (var i = 0; i < 250; i++) 'song-$i'];
    List<List<String>> sent(_RecordingAdapter adapter, String name) => [
      for (final (_, uri) in adapter.calls)
        if (uri.path == '/Playlists/p/Items') uri.queryParametersAll[name]!,
    ];

    test('go to a playlist a hundred at a time, in order', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).addToPlaylist('p', ids);
      final groups = sent(adapter, 'ids');
      expect(groups.map((g) => g.length), [100, 100, 50]);
      expect(groups.expand((g) => g), ids);
    });

    test('leave it the same way', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).removeFromPlaylist('p', [
        for (final id in ids)
          MediaEntity(
            id: id,
            name: '',
            type: MediaItemType.song,
            playlistItemId: 'e-$id',
          ),
      ]);
      expect(sent(adapter, 'entryIds').map((g) => g.length), [100, 100, 50]);
    });

    test('stopped half way, say how many went in', () async {
      final adapter = _RecordingAdapter();
      adapter.statusFor = (u) => sent(adapter, 'ids').length > 1 ? 500 : 200;
      await expectLater(
        _service(adapter).addToPlaylist('p', ids),
        throwsA(
          isA<PartlyAdded>()
              .having((e) => (e.added, e.total), 'songs', (100, 250))
              .having((e) => e.cause, 'cause', isA<JellyfinException>()),
        ),
      );
      expect(sent(adapter, 'ids'), hasLength(2), reason: 'no third');
    });

    test('refused at once, are a plain failure', () async {
      final adapter = _RecordingAdapter()..statusFor = (_) => 500;
      await expectLater(
        _service(adapter).addToPlaylist('p', ids),
        throwsA(isA<JellyfinException>()),
      );
    });
  });

  group('JellyfinMusicService cover refusals', () {
    Future<Object?> cover(int status) async {
      final adapter = _RecordingAdapter()
        ..statusFor = (u) => u.path.contains('/Images/') ? status : 200;
      try {
        return await _service(adapter).fetchArtworkBytes('album-1');
      } on ArtworkTransientException catch (e) {
        return e;
      }
    }

    test('only "not there" means there is no cover', () async {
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

  // The MusicService read contract: a server that could not answer throws;
  // only a 404 is "nothing".
  group('JellyfinMusicService read errors', () {
    _RecordingAdapter failing(bool Function(Uri) where, int status) =>
        _RecordingAdapter()..statusFor = (u) => where(u) ? status : 200;

    test('getItem throws on a 500 and answers null on a 404', () async {
      bool item(Uri u) => u.path == '/Items/item-1';
      await expectLater(
        _service(failing(item, 500)).getItem('item-1'),
        throwsA(isA<JellyfinException>()),
      );
      expect(await _service(failing(item, 404)).getItem('item-1'), isNull);
    });

    test('track details throw when the track cannot be read', () async {
      await expectLater(
        _service(
          failing((u) => u.path == '/Items', 503),
        ).fetchTrackDetails('track-1'),
        throwsA(isA<JellyfinException>()),
      );
    });

    test('the library list throws instead of reading as empty', () async {
      await expectLater(
        _service(failing((u) => u.path == '/UserViews', 500)).fetchLibraries(),
        throwsA(isA<JellyfinException>()),
      );
    });

    test('genres are not queried unscoped when the views fail', () async {
      final adapter = failing((u) => u.path == '/UserViews', 500);
      await expectLater(
        _service(adapter).getGenreAlbums('genre-rock'),
        throwsA(isA<JellyfinException>()),
      );
      expect(adapter.requests.where((u) => u.path == '/Items'), isEmpty);
      await expectLater(
        _service(adapter).getGenresCount(),
        throwsA(isA<JellyfinException>()),
      );
    });

    test('removing from a playlist that fails throws', () async {
      await expectLater(
        _service(
          failing((u) => u.path == '/Playlists/pl-move/Items', 500),
        ).removeFromPlaylist('pl-move', const [
          MediaEntity(id: 't1', name: '', type: MediaItemType.song),
        ]),
        throwsA(isA<JellyfinException>()),
      );
    });
  });

  group('JellyfinMusicService capabilities', () {
    test('albums and artists offer no play orders; tracks every one', () {
      final caps = _service(_RecordingAdapter()).capabilities;
      expect(caps.sortsBy(SortScope.albums, SortField.playCount), isFalse);
      expect(caps.sortsBy(SortScope.artists, SortField.lastPlayed), isFalse);
      expect(caps.sortsBy(SortScope.songs, SortField.playCount), isTrue);
      expect(caps.sortsBy(SortScope.albums, SortField.year), isTrue);
      expect(caps.serverTranscode, isTrue);
      expect(caps.indexed, isFalse);
      expect(caps.playlistDuplicates, isFalse);
    });
  });

  group('JellyfinMusicService list payloads', () {
    for (final (kind, path, read)
        in <(String, String, Future<void> Function(JellyfinMusicService))>[
          ('albums', '/Items', (s) => s.getAlbums()),
          // `/Artists`: the one artist list that honours `parentId`.
          ('artists', '/Artists', (s) => s.getArtists()),
          ('playlists', '/Items', (s) => s.getPlaylists()),
        ]) {
      test('a page of $kind asks for the browse fields', () async {
        final adapter = _RecordingAdapter();
        await read(_service(adapter));
        final q = adapter.requests
            .firstWhere((u) => u.path == path)
            .queryParametersAll;
        expect(q['fields'], JellyfinItemsApi.browseFields);
        // What the grids draw is in the library's set.
        expect(q['fields'], containsAll(['Genres', 'ChildCount']));
        expect(q['fields'], isNot(contains('MediaSources')));
        // `/Items` is asked for no total it never reads.
        if (path == '/Items') expect(q['enableTotalRecordCount'], ['false']);
      });
    }

    test(
      'songs keep the music fields: the queue reads their bitrate',
      () async {
        final adapter = _RecordingAdapter();
        await _service(adapter).getSongs();
        expect(adapter.lastItemsQueryAll['fields'], contains('MediaSources'));
        expect(adapter.lastItemsQuery['enableTotalRecordCount'], 'false');
      },
    );

    test(
      'a sort is sent as Jellyfin spells it, the name as tie-break',
      () async {
        final adapter = _RecordingAdapter();
        await _service(adapter).getAlbums(sortBy: SortField.dateAdded);
        expect(adapter.lastItemsQueryAll['sortBy'], [
          'DateCreated',
          'SortName',
        ]);
        await _service(adapter).getAlbums();
        expect(adapter.lastItemsQueryAll['sortBy'], ['SortName']);
      },
    );
  });

  group('JellyfinMusicService counts', () {
    test('the music library\'s albums, artists and songs, at once', () async {
      // `/Items/Counts` counts every library on the server.
      final adapter = _RecordingAdapter();
      final counts = await _service(adapter).getCounts();
      expect(counts, const LibraryCounts(albums: 1, artists: 1, songs: 1));
      final paths = adapter.requests.map((u) => u.path);
      expect(paths, isNot(contains('/Items/Counts')));
      final counted = [
        for (final u in adapter.requests)
          if (u.path == '/Items' || u.path == '/Artists') u.queryParametersAll,
      ];
      expect(counted, hasLength(3));
      for (final q in counted) {
        expect(q['parentId'], ['music-view']);
        expect(q['limit'], ['0']);
      }
      expect(
        counted.map((q) => q['includeItemTypes']?.single),
        unorderedEquals(['MusicAlbum', null, 'Audio']),
      );
    });

    test('no music view: one request, /Items/Counts', () async {
      final adapter = _RecordingAdapter()..hasMusicLibrary = false;
      final counts = await _service(adapter).getCounts();
      expect(counts, const LibraryCounts(albums: 12, artists: 5, songs: 340));
      expect(adapter.requests.map((u) => u.path), [
        '/UserViews',
        '/Items/Counts',
      ]);
      expect(adapter.requests.last.queryParameters['userId'], 'user-1');
    });
  });

  group('JellyfinMusicService scopes to the music library', () {
    // As Plex does with its section: a second music library on the server
    // stays out of the lists, the search and the counts.
    test('albums and songs: `/Items` under the library', () async {
      final adapter = _RecordingAdapter();
      final service = _service(adapter);
      await service.getAlbums();
      expect(adapter.lastItemsQuery['parentId'], 'music-view');
      expect(adapter.lastItemsQuery['recursive'], 'true');
      await service.getSongs();
      expect(adapter.lastItemsQuery['parentId'], 'music-view');
    });

    test('artists: `/Artists` under the library, never `/Items`', () async {
      // `/Items` ignores parentId for MusicArtist (dart_jellyfin).
      final adapter = _RecordingAdapter();
      await _service(adapter).getArtists(
        isFavorite: true,
        played: PlayedFilter.unplayed,
        sortBy: SortField.dateAdded,
        descending: true,
      );
      expect(adapter.requests.map((u) => u.path), isNot(contains('/Items')));
      final q = adapter.requests
          .firstWhere((u) => u.path == '/Artists')
          .queryParametersAll;
      expect(q['parentId'], ['music-view']);
      expect(q['isFavorite'], ['true']);
      expect(q['filters'], ['IsUnplayed']);
      expect(q['sortBy'], ['DateCreated', 'SortName']);
      expect(q['sortOrder'], ['Descending']);
    });

    test('an artist\'s albums and tracks: `/Items` under the library, '
        'by artist id', () async {
      // An artist id is the same in every library: without parentId the artist
      // page would list the albums of a second music library too.
      final adapter = _RecordingAdapter();
      final service = _service(adapter);
      await service.getArtistAlbums('artist-1');
      var q = adapter.requests.lastWhere((u) => u.path == '/Items');
      expect(q.queryParametersAll['parentId'], ['music-view']);
      expect(q.queryParameters['recursive'], 'true');
      expect(q.queryParametersAll['artistIds'], ['artist-1']);
      expect(q.queryParametersAll['includeItemTypes'], ['MusicAlbum']);

      await service.getArtistTracks('artist-1');
      q = adapter.requests.lastWhere((u) => u.path == '/Items');
      expect(q.queryParametersAll['parentId'], ['music-view']);
      expect(q.queryParameters['recursive'], 'true');
      expect(q.queryParametersAll['artistIds'], ['artist-1']);
      expect(q.queryParametersAll['includeItemTypes'], ['Audio']);
    });

    test('a shuffled artist list draws from `/Artists`, pages by id', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).getArtists(limit: 3, sortBy: SortField.random);
      final draw = adapter.requests.firstWhere((u) => u.path == '/Artists');
      expect(draw.queryParametersAll['sortBy'], ['Random']);
      expect(draw.queryParameters['parentId'], 'music-view');
      expect(
        adapter.requests.where(
          (u) => u.path == '/Items' && u.queryParametersAll['ids'] != null,
        ),
        hasLength(1),
      );
    });

    test('the search: artists, albums, songs scoped; playlists not', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).search('min');
      final artists = adapter.requests.firstWhere((u) => u.path == '/Artists');
      expect(artists.queryParameters['parentId'], 'music-view');
      final items = adapter.requests.where((u) => u.path == '/Items');
      for (final u in items) {
        final kind = u.queryParametersAll['includeItemTypes']!.single;
        expect(
          u.queryParameters['parentId'],
          kind == 'Playlist' ? isNull : 'music-view',
          reason: kind,
        );
      }
      expect(items, hasLength(3));
    });
  });

  group('JellyfinMusicService random order', () {
    test('pages of one shuffled list neither repeat nor skip', () async {
      final adapter = _RecordingAdapter();
      final service = _service(adapter);
      final first = await service.getSongs(limit: 3, sortBy: SortField.random);
      // The shuffled ids once, light; then the page by id (after the
      // one-off music library lookup).
      final items = adapter.requests.where((u) => u.path == '/Items').toList();
      final idsQuery = items[0].queryParametersAll;
      expect(idsQuery['sortBy'], ['Random']);
      expect(idsQuery['enableImages'], ['false']);
      expect(idsQuery['fields'], isNull);
      expect(idsQuery['parentId'], ['music-view']);
      expect(items[1].queryParametersAll['ids'], ['r1', 'r2', 'r3']);
      // In the shuffled order, whatever order the server answered in.
      expect(first.map((e) => e.id), ['r1', 'r2', 'r3']);

      adapter.requests.clear();
      final second = await service.getSongs(
        startIndex: 3,
        limit: 3,
        sortBy: SortField.random,
      );
      expect(adapter.requests, hasLength(1), reason: 'no new draw');
      expect(second.map((e) => e.id), ['r4', 'r5', 'r6']);
      final third = await service.getSongs(
        startIndex: 6,
        limit: 3,
        sortBy: SortField.random,
      );
      expect(third.map((e) => e.id), ['r7']);
    });

    test('a shuffle keeps the filters of its list', () async {
      final adapter = _RecordingAdapter();
      final service = _service(adapter);
      Uri draw() => adapter.requests.lastWhere(
        (u) => u.queryParametersAll['sortBy']?.contains('Random') == true,
      );
      for (final read in [service.getSongs, service.getAlbums]) {
        await read(
          sortBy: SortField.random,
          isFavorite: true,
          played: PlayedFilter.unplayed,
        );
        expect(draw().path, '/Items');
        expect(draw().queryParameters['isFavorite'], 'true');
        expect(draw().queryParameters['isPlayed'], 'false');
      }
      await service.getArtists(
        sortBy: SortField.random,
        isFavorite: true,
        played: PlayedFilter.unplayed,
        enrich: false,
      );
      expect(draw().path, '/Artists');
      expect(draw().queryParameters['isFavorite'], 'true');
      expect(draw().queryParametersAll['filters'], ['IsUnplayed']);
    });

    test('five hundred songs are asked for in addresses a server takes, '
        'and keep their order', () async {
      final adapter = _RecordingAdapter()..shuffled = 500;
      final songs = await _service(
        adapter,
      ).getSongs(limit: 500, sortBy: SortField.random);
      expect(songs.map((s) => s.id), [
        for (var i = 1; i <= 500; i++) adapter.shuffledId(i),
      ]);
      for (final u in adapter.requests) {
        expect('$u'.length, lessThan(8000));
      }
    });

    test('a list that starts again is shuffled again', () async {
      final adapter = _RecordingAdapter();
      final service = _service(adapter);
      await service.getSongs(limit: 3, sortBy: SortField.random);
      await service.getSongs(limit: 3, sortBy: SortField.random);
      expect(
        adapter.requests.where(
          (u) => u.queryParametersAll['sortBy']?.contains('Random') == true,
        ),
        hasLength(2),
      );
    });
  });

  group('JellyfinMusicService playlist entries', () {
    test('removing names the entry chosen, with no lookup', () async {
      final adapter = _RecordingAdapter();
      await _service(
        adapter,
      ).removeFromPlaylist('pl-move', [_entry('t2', entry: 'e2b')]);
      expect(adapter.calls, hasLength(1));
      final (method, uri) = adapter.calls.single;
      expect(method, 'DELETE');
      expect(uri.path, '/Playlists/pl-move/Items');
      expect(uri.queryParametersAll['entryIds'], ['e2b']);
    });

    test('a track listed elsewhere is looked up: every entry of it', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).removeFromPlaylist('pl-move', [_entry('t1')]);
      expect(adapter.calls.first.$2.path, '/Playlists/pl-move/Items');
      expect(adapter.calls.last.$1, 'DELETE');
      expect(adapter.calls.last.$2.queryParametersAll['entryIds'], ['e1']);
    });

    test('a move is one request when the entry is known', () async {
      final adapter = _RecordingAdapter();
      await _service(
        adapter,
      ).movePlaylistItem('pl-move', _entry('t2', entry: 'e2'), 0);
      expect(adapter.calls, hasLength(1));
      expect(
        adapter.calls.single.$2.path,
        '/Playlists/pl-move/Items/e2/Move/0',
      );
    });

    test('a playlist track carries its entry id', () {
      final entity = JellyfinMapper.fromItem(
        JellyfinItem.fromJson(const {
          'Id': 't1',
          'PlaylistItemId': 'e1',
          'Name': 'One',
          'Type': 'Audio',
        }),
      );
      expect(entity.playlistItemId, 'e1');
    });
  });

  group('JellyfinMusicService streams', () {
    test(
      'a transcoded stream names this device, as its auth header does',
      () async {
        final url = await _service(
          _RecordingAdapter(),
        ).getStreamUrl('t1', maxStreamingBitrate: 192000);
        final uri = Uri.parse(url);
        expect(uri.queryParameters['DeviceId'], 'test-device');
        expect(url, isNot(contains('flumael_client')));
      },
    );
  });

  // A cover replaced on the server must not be served from disk forever:
  // the ref carries Jellyfin's image tag, and the fetch puts it on the URL.
  group('JellyfinMusicService cover versions', () {
    test('a song carries its album\'s image tag as the cover version', () {
      final song = JellyfinMapper.fromItem(
        JellyfinItem.fromJson(const {
          'Id': 't1',
          'Name': 'One',
          'Type': 'Audio',
          'AlbumId': 'al1',
          'ImageTags': {'Primary': 'track-tag'},
          'AlbumPrimaryImageTag': 'album-tag',
        }),
      );
      expect(song.artworkVersion, 'album-tag');
      final ref = song.toArtworkRef('srv')! as SingleArtworkRef;
      expect(ref.itemId, 'al1');
      expect(ref.version, 'album-tag');
    });

    test('an album carries its own Primary tag', () {
      final album = JellyfinMapper.fromItem(
        JellyfinItem.fromJson(const {
          'Id': 'al1',
          'Name': 'Album',
          'Type': 'MusicAlbum',
          'ImageTags': {'Primary': 'album-tag'},
        }),
      );
      final ref = album.toArtworkRef('srv')! as SingleArtworkRef;
      expect(ref.version, 'album-tag');
    });

    test('the fetch sends the tag', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).fetchArtworkBytes('al1', version: 'album-tag');
      final uri = adapter.requests.singleWhere(
        (u) => u.path == '/Items/al1/Images/Primary',
      );
      expect(uri.queryParameters['tag'], 'album-tag');
    });

    test('the large one is asked for in its own size', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).fetchLargeArtwork('al1', version: 'album-tag');
      final query = adapter.requests
          .singleWhere((u) => u.path == '/Items/al1/Images/Primary')
          .queryParameters;
      expect(
        (query['maxWidth'], query['maxHeight'], query['quality'], query['tag']),
        ('1500', '1500', '90', 'album-tag'),
      );
    });

    test('no version, no tag', () async {
      final adapter = _RecordingAdapter();
      await _service(adapter).fetchArtworkBytes('al1');
      final uri = adapter.requests.singleWhere(
        (u) => u.path == '/Items/al1/Images/Primary',
      );
      expect(uri.queryParameters.containsKey('tag'), isFalse);
    });
  });
}

/// A canned JSON answer.
http.StreamedResponse _answer(String body, int status) => http.StreamedResponse(
  Stream.value(utf8.encode(body)),
  status,
  headers: {'content-type': 'application/json'},
);
