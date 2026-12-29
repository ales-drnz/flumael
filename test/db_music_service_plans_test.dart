// How SQLite answers the lookups of an indexed library. Nothing runs ANALYZE,
// so the planner goes by the shape of the query and of the indexes alone, and
// a wrong pick walks the whole server for every row. The statements are taken
// from the service as it runs them.

import 'package:drift/drift.dart';
import 'package:drift/native.dart' as native;
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/models/composite_tag_codec.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/db_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_db_writer.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/metadata_extractor.dart';
import 'package:flutter_test/flutter_test.dart';

class _Service extends DbMusicService {
  _Service({required super.db, required super.serverId})
    : super(indexingNotifier: LocalIndexingNotifier());

  @override
  Future<AudioMetadata> extractMetadata(_) => throw UnimplementedError();

  @override
  Future<Uint8List?> extractArtworkBytes(_) => throw UnimplementedError();

  @override
  IndexingService createIndexingService() => throw UnimplementedError();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Remembers every statement run, with its arguments.
class _Recorder extends QueryInterceptor {
  final List<(String, List<Object?>)> statements = [];

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    statements.add((statement, args));
    return executor.runSelect(statement, args);
  }

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    statements.add((statement, args));
    return executor.runCustom(statement, args);
  }
}

void main() {
  late LocalMusicDatabase db;
  late _Recorder recorder;
  late _Service svc;

  setUp(() async {
    recorder = _Recorder();
    db = LocalMusicDatabase.forTesting(
      native.NativeDatabase.memory().interceptWith(recorder),
    );
    svc = _Service(db: db, serverId: 'a');
    await db
        .into(db.localTracks)
        .insert(
          LocalTracksCompanion.insert(
            id: 't',
            serverId: 'a',
            filePath: '/t',
            title: 'T',
            albumId: const Value('al'),
            artistId: const Value('ar'),
            titleKey: Value(nameKey('T')),
          ),
        );
    await db
        .into(db.localAlbums)
        .insert(
          LocalAlbumsCompanion.insert(
            id: 'al',
            serverId: 'a',
            name: 'Album',
            nameKey: Value(nameKey('Album')),
          ),
        );
    await db
        .into(db.localGenres)
        .insert(
          LocalGenresCompanion.insert(
            id: 'g',
            serverId: 'a',
            name: 'Genre',
            nameKey: Value(nameKey('Genre')),
          ),
        );
    await db
        .into(db.localTrackGenres)
        .insert(
          LocalTrackGenresCompanion.insert(
            trackId: 't',
            genreId: 'g',
            serverId: 'a',
          ),
        );
  });
  tearDown(() => db.close());

  /// The plan steps of what [run] asks that read [table] (or its alias).
  Future<List<String>> stepsOn(
    String table,
    Future<void> Function() run,
  ) async {
    recorder.statements.clear();
    await run();
    final steps = <String>[];
    for (final (sql, args) in List.of(recorder.statements)) {
      final plan = await db
          .customSelect(
            'EXPLAIN QUERY PLAN $sql',
            variables: [for (final arg in args) Variable<Object>(arg)],
          )
          .get();
      steps.addAll([
        for (final row in plan)
          if (RegExp(
            '^(SEARCH|SCAN) $table ',
          ).hasMatch('${row.read<String>('detail')} '))
            row.read<String>('detail'),
      ]);
    }
    expect(steps, isNotEmpty);
    return steps;
  }

  const byAlbum = 'idx_tracks_server_album (server_id=? AND album_id=?';
  const byArtist = 'idx_tracks_server_artist (server_id=? AND artist_id=?';

  final lookups = <String, (String, String, Future<void> Function())>{
    for (final sort in [SortField.playCount, SortField.lastPlayed]) ...{
      'albums by ${sort.name}': (
        't',
        byAlbum,
        () => svc.getAlbums(sortBy: sort),
      ),
      'artists by ${sort.name}': (
        't',
        byArtist,
        () => svc.getArtists(sortBy: sort),
      ),
    },
    for (final played in [PlayedFilter.played, PlayedFilter.unplayed]) ...{
      '${played.name} albums': (
        'local_tracks',
        byAlbum,
        () => svc.getAlbums(played: played),
      ),
      '${played.name} artists': (
        'local_tracks',
        byArtist,
        () => svc.getArtists(played: played),
      ),
    },
    'an album\'s tracks': (
      'local_tracks',
      byAlbum,
      () => svc.getAlbumTracks('al'),
    ),
    'an artist\'s tracks': (
      'local_tracks',
      byArtist,
      () => svc.getArtistTracks('ar'),
    ),
    'an album\'s genres, from its tracks': (
      't',
      byAlbum,
      () => svc.getItem('al'),
    ),
    'an album\'s genres, through their links': (
      'tg',
      'sqlite_autoindex_local_track_genres_1 (track_id=?',
      () => svc.getItem('al'),
    ),
    'the genres of a page of tracks': (
      'local_track_genres',
      'sqlite_autoindex_local_track_genres_1 (track_id=?',
      () => svc.getSongs(),
    ),
    'the links of a page of genres': (
      'tg',
      'idx_track_genres_genre (genre_id=? AND server_id=?)',
      () => svc.getGenres(),
    ),
    'the tracks of a page of genres': (
      't',
      'sqlite_autoindex_local_tracks_1 (id=? AND server_id=?)',
      () => svc.getGenres(),
    ),
  };
  for (final MapEntry(key: name, value: (table, index, run))
      in lookups.entries) {
    test('$name: found by index', () async {
      expect(await stepsOn(table, run), everyElement(contains(index)));
    });
  }

  test('the counts after an index run look up each album and artist', () async {
    final steps = await stepsOn(
      'local_tracks',
      () => IndexingDbWriter.updateCounts(db, 'a'),
    );
    expect(steps, [contains(byAlbum), contains(byArtist)]);
  });

  group('genres', () {
    Future<void> genre(
      String id,
      String name, {
      List<String?> albums = const [],
    }) async {
      await db
          .into(db.localGenres)
          .insert(
            LocalGenresCompanion.insert(
              id: id,
              serverId: 'a',
              name: name,
              nameKey: Value(nameKey(name)),
            ),
          );
      for (final (i, album) in albums.indexed) {
        await db
            .into(db.localTracks)
            .insert(
              LocalTracksCompanion.insert(
                id: '$id-$i',
                serverId: 'a',
                filePath: '/$id-$i',
                title: '$i',
                albumId: Value(album),
                titleKey: Value(nameKey('$i')),
              ),
            );
        await db
            .into(db.localTrackGenres)
            .insert(
              LocalTrackGenresCompanion.insert(
                trackId: '$id-$i',
                genreId: id,
                serverId: 'a',
              ),
            );
      }
    }

    test('page by name, count every album and blend four covers', () async {
      await genre('x', 'ambient', albums: ['1', '1', '2', '3', '4', '5', null]);
      await genre('y', 'Zydeco', albums: ['1']);
      // Neither has an album to show.
      await genre('n', 'Blues');
      await genre('m', 'Celtic', albums: [null]);

      final all = await svc.getGenres();
      expect(all.map((g) => g.name), ['ambient', 'Genre', 'Zydeco']);
      expect(all.map((g) => g.childCount), [5, 1, 1]);
      expect(
        all.first.imageTag,
        CompositeTagCodec.build('x', ['1', '2', '3', '4']),
      );

      final second = await svc.getGenres(startIndex: 1, limit: 1);
      expect(second.single.name, 'Genre');
      final found = await svc.getGenres(searchTerm: 'YDE');
      expect(found.single.id, 'y');
    });
  });

  test('an artist\'s tracks sort without regard to case', () async {
    for (final title in ['Zebra', 'abba', 'Moon']) {
      await db
          .into(db.localTracks)
          .insert(
            LocalTracksCompanion.insert(
              id: title,
              serverId: 'a',
              filePath: '/$title',
              title: title,
              artistId: const Value('mixed'),
              titleKey: Value(nameKey(title)),
            ),
          );
    }
    final tracks = await svc.getArtistTracks('mixed');
    expect(tracks.map((t) => t.name), ['abba', 'Moon', 'Zebra']);
  });
}
