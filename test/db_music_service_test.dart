// DB-layer tests focused on the isolation between servers: every Drift query
// filters on `serverId`, so two servers with overlapping ids never see each
// other's rows.
//
// Tests use an in-memory SQLite via `NativeDatabase.memory()`,
// the test-only `LocalMusicDatabase.forTesting(...)` constructor,
// and a minimal concrete `DbMusicService` subclass.

import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart' as native;
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/db_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/metadata_extractor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Minimal DbMusicService used for query-layer tests. Only the four
/// abstract `@protected` methods are stubbed; everything else falls
/// through to noSuchMethod with a clear error if a query path
/// accidentally hits it.
class _TestDbService extends DbMusicService {
  _TestDbService({
    required super.db,
    required super.serverId,
    required super.indexingNotifier,
  });

  Future<Set<String>> favourites(List<String> ids) => favoritesSetForIds(ids);

  @override
  Future<AudioMetadata> extractMetadata(_) =>
      throw UnimplementedError('not used in query tests');

  @override
  Future<Uint8List?> extractArtworkBytes(_) =>
      throw UnimplementedError('not used in query tests');

  @override
  IndexingService createIndexingService() =>
      throw UnimplementedError('not used in query tests');

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    '${invocation.memberName} is not stubbed for query tests',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalMusicDatabase db;

  setUp(() {
    db = LocalMusicDatabase.forTesting(native.NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  // ─── Helpers ─────────────────────────────────────────────────────────────

  Future<void> seedTrack({
    required String serverId,
    required String trackId,
    required String title,
    required String albumId,
    required String albumName,
    String? artistName,
  }) async {
    await db
        .into(db.localTracks)
        .insert(
          LocalTracksCompanion.insert(
            id: trackId,
            serverId: serverId,
            filePath: '/fake/$trackId',
            title: title,
            albumId: Value(albumId),
            albumName: Value(albumName),
            artistName: Value(artistName ?? 'Unknown'),
            titleKey: Value(nameKey(title)),
            namesKey: Value(nameKey('${artistName ?? 'Unknown'}\n$albumName')),
          ),
        );
  }

  Future<void> seedAlbum({
    required String serverId,
    required String albumId,
    required String name,
  }) async {
    await db
        .into(db.localAlbums)
        .insert(
          LocalAlbumsCompanion.insert(
            id: albumId,
            serverId: serverId,
            name: name,
            nameKey: Value(nameKey(name)),
          ),
        );
  }

  Future<void> seedGenre({
    required String serverId,
    required String genreId,
    required String name,
  }) async {
    await db
        .into(db.localGenres)
        .insert(
          LocalGenresCompanion.insert(
            id: genreId,
            serverId: serverId,
            name: name,
            nameKey: Value(nameKey(name)),
          ),
        );
  }

  Future<void> linkTrackToGenre({
    required String serverId,
    required String trackId,
    required String genreId,
  }) async {
    await db
        .into(db.localTrackGenres)
        .insert(
          LocalTrackGenresCompanion.insert(
            trackId: trackId,
            genreId: genreId,
            serverId: serverId,
          ),
        );
  }

  // ─── Tests ───────────────────────────────────────────────────────────────

  group('getGenreAlbums per-server isolation', () {
    test(
      'two servers sharing track/album/genre ids never leak across the boundary',
      () async {
        // Both servers have a genre "rock" with the SAME id ("g1").
        // Both servers have a track ("t1") in the same album ("a1").
        // Both servers link "t1" to "g1".
        // Filtered on track and album id alone, getGenreAlbums("g1") on serverA
        // would also return serverB's album.
        for (final serverId in ['serverA', 'serverB']) {
          await seedGenre(serverId: serverId, genreId: 'g1', name: 'rock');
          await seedAlbum(
            serverId: serverId,
            albumId: 'a1',
            name: serverId == 'serverA' ? 'A_album' : 'B_album',
          );
          await seedTrack(
            serverId: serverId,
            trackId: 't1',
            title: 't1_title',
            albumId: 'a1',
            albumName: serverId == 'serverA' ? 'A_album' : 'B_album',
          );
          await linkTrackToGenre(
            serverId: serverId,
            trackId: 't1',
            genreId: 'g1',
          );
        }

        final notifier = LocalIndexingNotifier();
        final svc = _TestDbService(
          db: db,
          serverId: 'serverA',
          indexingNotifier: notifier,
        );
        final result = await svc.getGenreAlbums('g1');

        // Only A_album comes back. Without the filter the result is either both
        // albums, or a single one whose name comes from whichever server's row
        // was selected.
        expect(
          result,
          hasLength(1),
          reason: 'must return only the active server\'s albums',
        );
        expect(result.first.id, 'a1');
        expect(
          result.first.name,
          'A_album',
          reason: 'name must be from serverA, not serverB',
        );
      },
    );

    test(
      'serverB sees ONLY serverB\'s albums even when serverA has more genres',
      () async {
        // Asymmetric: serverA has 3 albums on genre g1; serverB has 1.
        // A query without the server filter would see serverA's 3 albums too if
        // any track id collided.
        await seedGenre(serverId: 'serverA', genreId: 'g1', name: 'rock');
        await seedGenre(serverId: 'serverB', genreId: 'g1', name: 'rock');

        for (var i = 0; i < 3; i++) {
          await seedAlbum(
            serverId: 'serverA',
            albumId: 'aa$i',
            name: 'A_album_$i',
          );
          await seedTrack(
            serverId: 'serverA',
            trackId: 'at$i',
            title: 't',
            albumId: 'aa$i',
            albumName: 'A_album_$i',
          );
          await linkTrackToGenre(
            serverId: 'serverA',
            trackId: 'at$i',
            genreId: 'g1',
          );
        }
        await seedAlbum(serverId: 'serverB', albumId: 'bb0', name: 'B_album_0');
        await seedTrack(
          serverId: 'serverB',
          trackId: 'bt0',
          title: 't',
          albumId: 'bb0',
          albumName: 'B_album_0',
        );
        await linkTrackToGenre(
          serverId: 'serverB',
          trackId: 'bt0',
          genreId: 'g1',
        );

        final notifier = LocalIndexingNotifier();
        final svcB = _TestDbService(
          db: db,
          serverId: 'serverB',
          indexingNotifier: notifier,
        );
        final result = await svcB.getGenreAlbums('g1');

        expect(result, hasLength(1));
        expect(result.first.id, 'bb0');
        expect(result.first.name, 'B_album_0');
      },
    );

    test('getArtistTracks does not leak across servers', () async {
      // serverA has 1 track for artist "ar1"; serverB has 1 track for the SAME
      // artistId "ar1".
      for (final s in ['serverA', 'serverB']) {
        await db
            .into(db.localArtists)
            .insert(
              LocalArtistsCompanion.insert(
                id: 'ar1',
                serverId: s,
                name: 'Artist',
                nameKey: Value(nameKey('Artist')),
              ),
            );
        await seedTrack(
          serverId: s,
          trackId: 'shared-track',
          title: '${s}_song',
          albumId: 'a1',
          albumName: 'a',
        );
        // Patch the artistId so getArtistTracks finds it.
        await (db.update(
              db.localTracks,
            )..where((t) => t.id.equals('shared-track') & t.serverId.equals(s)))
            .write(const LocalTracksCompanion(artistId: Value('ar1')));
      }

      final notifier = LocalIndexingNotifier();
      final svcA = _TestDbService(
        db: db,
        serverId: 'serverA',
        indexingNotifier: notifier,
      );
      final tracksA = await svcA.getArtistTracks('ar1');
      expect(tracksA, hasLength(1));
      expect(tracksA.first.name, 'serverA_song');
    });

    test(
      'empty result when the genre exists only on the other server',
      () async {
        // serverA has rock genre + albums; serverB has neither — same
        // genreId queried from serverB must return [].
        await seedGenre(serverId: 'serverA', genreId: 'g1', name: 'rock');
        await seedAlbum(serverId: 'serverA', albumId: 'aa', name: 'a');
        await seedTrack(
          serverId: 'serverA',
          trackId: 'at',
          title: 't',
          albumId: 'aa',
          albumName: 'a',
        );
        await linkTrackToGenre(
          serverId: 'serverA',
          trackId: 'at',
          genreId: 'g1',
        );

        final notifier = LocalIndexingNotifier();
        final svcB = _TestDbService(
          db: db,
          serverId: 'serverB',
          indexingNotifier: notifier,
        );
        expect(await svcB.getGenreAlbums('g1'), isEmpty);
      },
    );
  });

  group('played filter on albums', () {
    // A filter that is accepted and ignored answers "Unplayed" with every
    // album.
    test(
      'played / unplayed narrow albums by their tracks, per server',
      () async {
        await seedAlbum(serverId: 'serverA', albumId: 'heard', name: 'Heard');
        await seedAlbum(serverId: 'serverA', albumId: 'fresh', name: 'Fresh');
        await seedTrack(
          serverId: 'serverA',
          trackId: 't1',
          title: 'One',
          albumId: 'heard',
          albumName: 'Heard',
        );
        await seedTrack(
          serverId: 'serverA',
          trackId: 't2',
          title: 'Two',
          albumId: 'fresh',
          albumName: 'Fresh',
        );
        // Another server played "fresh": that must not count here.
        await seedAlbum(serverId: 'serverB', albumId: 'fresh', name: 'Fresh');
        await seedTrack(
          serverId: 'serverB',
          trackId: 't2',
          title: 'Two',
          albumId: 'fresh',
          albumName: 'Fresh',
        );
        await (db.update(db.localTracks)..where(
              (t) =>
                  (t.id.equals('t1') & t.serverId.equals('serverA')) |
                  (t.id.equals('t2') & t.serverId.equals('serverB')),
            ))
            .write(const LocalTracksCompanion(playCount: Value(3)));

        final svc = _TestDbService(
          db: db,
          serverId: 'serverA',
          indexingNotifier: LocalIndexingNotifier(),
        );
        final unplayed = await svc.getAlbums(played: PlayedFilter.unplayed);
        final played = await svc.getAlbums(played: PlayedFilter.played);
        expect([for (final a in unplayed) a.id], ['fresh']);
        expect([for (final a in played) a.id], ['heard']);
        expect(await svc.getAlbums(), hasLength(2));
      },
    );
  });

  _TestDbService svcFor(String serverId) => _TestDbService(
    db: db,
    serverId: serverId,
    indexingNotifier: LocalIndexingNotifier(),
  );

  group('search', () {
    test(
      'is cut per kind and ranks exact, then prefix, then the rest',
      () async {
        for (var i = 0; i < 30; i++) {
          await seedTrack(
            serverId: 'serverA',
            trackId: 'x$i',
            title: 'Song with love $i',
            albumId: 'a',
            albumName: 'Album',
          );
        }
        await seedTrack(
          serverId: 'serverA',
          trackId: 'exact',
          title: 'Love',
          albumId: 'a',
          albumName: 'Album',
        );
        await seedTrack(
          serverId: 'serverA',
          trackId: 'prefix',
          title: 'love me do',
          albumId: 'a',
          albumName: 'Album',
        );
        // The other server's match never shows.
        await seedTrack(
          serverId: 'serverB',
          trackId: 'other',
          title: 'Love',
          albumId: 'a',
          albumName: 'Album',
        );

        final svc = svcFor('serverA');
        final songs = (await svc.search('love')).songs;
        expect(songs, hasLength(DbMusicService.searchLimitPerKind));
        expect(songs[0].id, 'exact');
        expect(songs[1].id, 'prefix');

        expect((await svc.search('love', limit: 3)).songs, hasLength(3));
      },
    );

    test('% and _ match themselves', () async {
      await seedTrack(
        serverId: 'serverA',
        trackId: 'pct',
        title: '100% Pure',
        albumId: 'a',
        albumName: 'Album',
      );
      await seedTrack(
        serverId: 'serverA',
        trackId: 'num',
        title: '1000 Pure',
        albumId: 'a',
        albumName: 'Album',
      );
      await seedTrack(
        serverId: 'serverA',
        trackId: 'us',
        title: 'a_b',
        albumId: 'a',
        albumName: 'Album',
      );
      await seedTrack(
        serverId: 'serverA',
        trackId: 'axb',
        title: 'aXb',
        albumId: 'a',
        albumName: 'Album',
      );
      final svc = svcFor('serverA');
      expect([for (final s in (await svc.search('100%')).songs) s.id], ['pct']);
      expect([for (final s in (await svc.search('a_b')).songs) s.id], ['us']);
      expect(
        [for (final s in await svc.getSongs(searchTerm: '0%')) s.id],
        ['pct'],
      );
    });

    test('finds playlists too', () async {
      final svc = svcFor('serverA');
      await svc.createPlaylist('Road trip');
      await svc.createPlaylist('Gym');
      await svcFor('serverB').createPlaylist('Road again');
      final found = (await svc.search('road')).playlists;
      expect([for (final p in found) p.name], ['Road trip']);
    });

    test('albums whose name matches come before artist-only matches', () async {
      await db
          .into(db.localAlbums)
          .insert(
            LocalAlbumsCompanion.insert(
              id: 'by-artist',
              serverId: 'serverA',
              name: 'Parachutes',
              artistName: const Value('Kelmo'),
              nameKey: Value(nameKey('Parachutes')),
              artistKey: const Value('coldplay'),
            ),
          );
      await seedAlbum(serverId: 'serverA', albumId: 'by-name', name: 'Play');
      final albums = (await svcFor('serverA').search('play')).albums;
      expect([for (final a in albums) a.id], ['by-name', 'by-artist']);
    });
  });

  group('names sort without regard to case', () {
    test('songs, albums and artists', () async {
      for (final (i, name) in ['beta', 'Alpha', 'gamma', 'Delta'].indexed) {
        await seedTrack(
          serverId: 'serverA',
          trackId: 't$i',
          title: name,
          albumId: 'a$i',
          albumName: name,
        );
        await seedAlbum(serverId: 'serverA', albumId: 'a$i', name: name);
        await db
            .into(db.localArtists)
            .insert(
              LocalArtistsCompanion.insert(
                id: 'r$i',
                serverId: 'serverA',
                name: name,
                nameKey: Value(nameKey(name)),
              ),
            );
      }
      final svc = svcFor('serverA');
      const order = ['Alpha', 'beta', 'Delta', 'gamma'];
      expect([for (final s in await svc.getSongs()) s.name], order);
      expect([for (final a in await svc.getAlbums()) a.name], order);
      expect([for (final a in await svc.getArtists()) a.name], order);
    });
  });

  group('getGenreAlbums', () {
    test('sorts and pages in the query, as asked', () async {
      await seedGenre(serverId: 'serverA', genreId: 'g', name: 'rock');
      for (final (i, (name, year)) in [
        ('b', 1990),
        ('A', 2010),
        ('c', 2000),
      ].indexed) {
        await db
            .into(db.localAlbums)
            .insert(
              LocalAlbumsCompanion.insert(
                id: 'a$i',
                serverId: 'serverA',
                name: name,
                year: Value(year),
                nameKey: Value(nameKey(name)),
              ),
            );
        // Two tracks per album: the album must still come back once.
        for (final n in [1, 2]) {
          await seedTrack(
            serverId: 'serverA',
            trackId: 't$i-$n',
            title: 't',
            albumId: 'a$i',
            albumName: name,
          );
          await linkTrackToGenre(
            serverId: 'serverA',
            trackId: 't$i-$n',
            genreId: 'g',
          );
        }
      }
      final svc = svcFor('serverA');
      expect(
        [for (final a in await svc.getGenreAlbums('g')) a.name],
        ['A', 'b', 'c'],
      );
      expect(
        [
          for (final a in await svc.getGenreAlbums(
            'g',
            sortBy: SortField.year,
            descending: true,
          ))
            a.name,
        ],
        ['A', 'c', 'b'],
      );
      expect(
        [
          for (final a in await svc.getGenreAlbums(
            'g',
            startIndex: 1,
            limit: 1,
          ))
            a.name,
        ],
        ['b'],
      );
    });
  });

  group('playlists', () {
    test('tracks are appended after the last position', () async {
      final svc = svcFor('serverA');
      for (final id in ['t1', 't2', 't3']) {
        await seedTrack(
          serverId: 'serverA',
          trackId: id,
          title: id,
          albumId: 'a',
          albumName: 'a',
        );
      }
      final p = await svc.createPlaylist('P', itemIds: ['t1']);
      await svc.addToPlaylist(p.id, ['t2', 't3']);
      expect(
        [for (final t in await svc.getPlaylistTracks(p.id)) t.id],
        ['t1', 't2', 't3'],
      );
    });

    test(
      'a playlist track never resolves to the other server\'s row',
      () async {
        for (final s in ['serverA', 'serverB']) {
          await seedTrack(
            serverId: s,
            trackId: 'same',
            title: '${s}_song',
            albumId: 'a',
            albumName: 'a',
          );
        }
        final svc = svcFor('serverA');
        final p = await svc.createPlaylist('P', itemIds: ['same']);
        final tracks = await svc.getPlaylistTracks(p.id);
        expect([for (final t in tracks) t.name], ['serverA_song']);
        expect((await svc.getItem(p.id))!.childCount, 1);
      },
    );

    test('delete removes the playlist and its entries', () async {
      final svc = svcFor('serverA');
      await seedTrack(
        serverId: 'serverA',
        trackId: 't1',
        title: 't1',
        albumId: 'a',
        albumName: 'a',
      );
      final p = await svc.createPlaylist('P', itemIds: ['t1']);
      await svc.deletePlaylist(p.id);
      expect(await svc.getPlaylists(), isEmpty);
      expect(await db.select(db.localPlaylistTracks).get(), isEmpty);
    });
  });

  group('radio (local mix)', () {
    // Library on serverA:
    //   seed album al1 (artist ar1, rock): s1, s2
    //   al2 (ar1, rock): a1, a2, a3, a4      — same artist
    //   al3 (ar2, rock): b1, b2               — same genre
    //   al4 (ar3, jazz): c1, c2               — unrelated
    // and serverB holds a rock track with an id of its own, which must
    // never come back.
    Future<void> track(
      String server,
      String id,
      String album,
      String artist, {
      int plays = 0,
      String? genre,
    }) async {
      await db
          .into(db.localTracks)
          .insert(
            LocalTracksCompanion.insert(
              id: id,
              serverId: server,
              filePath: '/fake/$id',
              title: 'T $id',
              albumId: Value(album),
              albumName: Value('Album $album'),
              artistId: Value(artist),
              artistName: Value('Artist $artist'),
              playCount: Value(plays),
              titleKey: Value(nameKey('T $id')),
              namesKey: Value(nameKey('Artist $artist\nAlbum $album')),
            ),
          );
      if (genre != null) {
        await linkTrackToGenre(serverId: server, trackId: id, genreId: genre);
      }
    }

    late _TestDbService svc;

    setUp(() async {
      for (final s in ['serverA', 'serverB']) {
        await seedGenre(serverId: s, genreId: 'rock', name: 'Rock');
      }
      await seedGenre(serverId: 'serverA', genreId: 'jazz', name: 'Jazz');
      await track('serverA', 's1', 'al1', 'ar1', genre: 'rock');
      await track('serverA', 's2', 'al1', 'ar1', genre: 'rock');
      for (final id in ['a1', 'a2', 'a3', 'a4']) {
        await track('serverA', id, 'al2', 'ar1', genre: 'rock', plays: 3);
      }
      await track('serverA', 'b1', 'al3', 'ar2', genre: 'rock');
      await track('serverA', 'b2', 'al3', 'ar2', genre: 'rock', plays: 9);
      await track('serverA', 'c1', 'al4', 'ar3', genre: 'jazz');
      await track('serverA', 'c2', 'al4', 'ar3', genre: 'jazz');
      await track('serverB', 'other', 'alX', 'ar1', genre: 'rock');
      svc = _TestDbService(
        db: db,
        serverId: 'serverA',
        indexingNotifier: LocalIndexingNotifier(),
      )..radioRandom = () => Random(42);
    });

    const seedSong = MediaEntity(
      id: 's1',
      name: 'T s1',
      type: MediaItemType.song,
      albumId: 'al1',
      artistId: 'ar1',
    );

    test('a song: same genre and artist, never the seed album, never '
        'another server, never an unrelated genre', () async {
      final mix = await svc.getRadio(seedSong);
      final ids = mix.map((e) => e.id).toSet();
      expect(ids, isNot(contains('s1')));
      expect(ids, isNot(contains('s2'))); // the seed's album
      expect(ids, isNot(contains('other')));
      expect(ids, isNot(contains('c1')));
      expect(ids.intersection({'b1', 'b2'}), isNotEmpty);
      // At most three tracks of one album.
      expect(
        ids.where((id) => id.startsWith('a')).length,
        lessThanOrEqualTo(3),
      );
    });

    test('the same draw gives the same radio', () async {
      final one = await svc.getRadio(seedSong);
      final two = await svc.getRadio(seedSong);
      expect(one.map((e) => e.id), two.map((e) => e.id));
    });

    test('a genre seeds by itself', () async {
      final mix = await svc.getRadio(
        const MediaEntity(id: 'jazz', name: 'Jazz', type: MediaItemType.genre),
      );
      expect(mix.map((e) => e.id).toSet(), {'c1', 'c2'});
    });

    test('an album leaves its own tracks out', () async {
      final mix = await svc.getRadio(
        const MediaEntity(id: 'al1', name: 'A', type: MediaItemType.album),
      );
      expect(mix.where((e) => e.albumId == 'al1'), isEmpty);
      expect(mix, isNotEmpty);
    });

    test('per-artist cap holds on a short radio', () async {
      final mix = await svc.getRadio(seedSong, limit: 6);
      final byArtist = <String?, int>{};
      for (final t in mix) {
        byArtist[t.artistId] = (byArtist[t.artistId] ?? 0) + 1;
      }
      expect(byArtist.values.every((n) => n <= 2), isTrue);
    });

    test('a seed with nothing to go on answers nothing', () async {
      final mix = await svc.getRadio(
        const MediaEntity(id: 'nope', name: 'N', type: MediaItemType.song),
      );
      expect(mix, isEmpty);
    });
  });

  test(
    'a playlist longer than SQLite takes values is read and emptied',
    () async {
      const n = 33000;
      await db.customStatement(
        'WITH RECURSIVE i(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM i '
        'WHERE n < $n) INSERT INTO local_tracks '
        '(id, server_id, file_path, title, artist_name) '
        "SELECT 't' || n, 's', '/' || n, 'Song ' || n, 'Ann' FROM i",
      );
      await db.customStatement(
        'INSERT INTO local_playlist_tracks '
        '(playlist_id, track_id, server_id, position) '
        "SELECT 'p', id, 's', rowid FROM local_tracks",
      );
      for (final (id, genre) in const [('g1', 'Folk'), ('g2', 'Jazz')]) {
        await seedGenre(serverId: 's', genreId: id, name: genre);
        await db.customStatement(
          'INSERT INTO local_track_genres (track_id, genre_id, server_id) '
          "VALUES ('t$n', ?, 's')",
          [id],
        );
      }
      await db.customStatement(
        'INSERT INTO local_favorites (item_id, server_id, item_type) '
        "VALUES ('t$n', 's', 'song')",
      );
      final service = _TestDbService(
        db: db,
        serverId: 's',
        indexingNotifier: LocalIndexingNotifier(),
      );
      final tracks = await service.getPlaylistTracks('p');
      expect(tracks, hasLength(n));
      expect(await service.favourites([for (final t in tracks) t.id]), {'t$n'});
      expect(tracks.last.genres, ['Folk', 'Jazz']);

      await service.removeFromPlaylist('p', tracks.sublist(1));
      expect((await service.getPlaylistTracks('p')).single.id, 't1');
    },
  );

  test('a song saved long ago is told where it is filed now', () async {
    await db
        .into(db.localTracks)
        .insert(
          LocalTracksCompanion.insert(
            id: 't',
            serverId: 's',
            filePath: '/t',
            title: 'America',
            artistId: const Value('new-artist'),
            albumId: const Value('new-album'),
          ),
        );
    final service = _TestDbService(
      db: db,
      serverId: 's',
      indexingNotifier: LocalIndexingNotifier(),
    );
    MediaEntity saved(String id) => MediaEntity(
      id: id,
      name: 'America',
      type: MediaItemType.song,
      artistId: 'old-artist',
      albumId: 'old-album',
    );
    final [moved, gone] = await service.filedNow([saved('t'), saved('gone')]);
    expect((moved.artistId, moved.albumId), ('new-artist', 'new-album'));
    expect(gone, saved('gone'));
  });
}
