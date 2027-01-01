// Upgrades from older schemas. A database written by the v7 app (its
// schema copied verbatim from a real one) is opened by the current code;
// the data must survive, the new indexes exist, the retired ones are gone,
// and the result matches what a fresh database gets.

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flutter_test/flutter_test.dart';

const _v7Schema = [
  '''CREATE TABLE "local_tracks" ("id" TEXT NOT NULL, "server_id" TEXT NOT NULL, "file_path" TEXT NOT NULL, "title" TEXT NOT NULL, "album_id" TEXT NULL, "artist_id" TEXT NULL, "artist_name" TEXT NULL, "album_name" TEXT NULL, "track_number" INTEGER NULL, "disc_number" INTEGER NULL, "year" INTEGER NULL, "release_date" TEXT NULL, "composer" TEXT NULL, "duration_ms" INTEGER NULL, "bitrate" INTEGER NULL, "sample_rate" INTEGER NULL, "bit_depth" INTEGER NULL, "channels" INTEGER NULL, "codec" TEXT NULL, "container" TEXT NULL, "file_size" INTEGER NULL, "play_count" INTEGER NOT NULL DEFAULT 0, "last_played_at" INTEGER NULL, "added_at" INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER)), "file_modified_at" INTEGER NULL, "folder_image_path" TEXT NULL, "artist_folder_image_path" TEXT NULL, PRIMARY KEY ("id", "server_id"))''',
  '''CREATE TABLE "local_albums" ("id" TEXT NOT NULL, "server_id" TEXT NOT NULL, "name" TEXT NOT NULL, "artist_id" TEXT NULL, "artist_name" TEXT NULL, "year" INTEGER NULL, "track_count" INTEGER NOT NULL DEFAULT 0, "date_created" INTEGER NULL, PRIMARY KEY ("id", "server_id"))''',
  '''CREATE TABLE "local_artists" ("id" TEXT NOT NULL, "server_id" TEXT NOT NULL, "name" TEXT NOT NULL, "album_count" INTEGER NOT NULL DEFAULT 0, PRIMARY KEY ("id", "server_id"))''',
  '''CREATE TABLE "local_genres" ("id" TEXT NOT NULL, "server_id" TEXT NOT NULL, "name" TEXT NOT NULL, PRIMARY KEY ("id", "server_id"))''',
  '''CREATE TABLE "local_track_genres" ("track_id" TEXT NOT NULL, "genre_id" TEXT NOT NULL, "server_id" TEXT NOT NULL, PRIMARY KEY ("track_id", "genre_id", "server_id"))''',
  '''CREATE TABLE "local_favorites" ("item_id" TEXT NOT NULL, "server_id" TEXT NOT NULL, "item_type" TEXT NOT NULL, "created_at" INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER)), PRIMARY KEY ("item_id", "server_id"))''',
  '''CREATE TABLE "local_playlists" ("id" TEXT NOT NULL, "server_id" TEXT NOT NULL, "name" TEXT NOT NULL, "created_at" INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER)), PRIMARY KEY ("id", "server_id"))''',
  '''CREATE TABLE "local_playlist_tracks" ("playlist_id" TEXT NOT NULL, "track_id" TEXT NOT NULL, "server_id" TEXT NOT NULL, "position" INTEGER NOT NULL DEFAULT 0, PRIMARY KEY ("playlist_id", "track_id", "server_id"))''',
  'CREATE INDEX idx_tracks_server ON local_tracks(server_id)',
  'CREATE INDEX idx_tracks_album ON local_tracks(album_id)',
  'CREATE INDEX idx_tracks_artist ON local_tracks(artist_id)',
  'CREATE INDEX idx_tracks_play_count ON local_tracks(play_count)',
  'CREATE INDEX idx_albums_server ON local_albums(server_id)',
  'CREATE INDEX idx_albums_artist ON local_albums(artist_id)',
  'CREATE INDEX idx_artists_server ON local_artists(server_id)',
  'CREATE INDEX idx_genres_server ON local_genres(server_id)',
  'CREATE INDEX idx_favorites_server ON local_favorites(server_id)',
  '''CREATE TABLE "play_events" ("id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "server_id" TEXT NOT NULL, "track_id" TEXT NOT NULL, "album_id" TEXT NULL, "artist_id" TEXT NULL, "artist_name" TEXT NULL, "genres" TEXT NOT NULL DEFAULT '', "production_year" INTEGER NULL, "started_at" INTEGER NOT NULL, "played_ms" INTEGER NOT NULL DEFAULT 0, "duration_ms" INTEGER NULL, "completed" INTEGER NOT NULL DEFAULT 0 CHECK ("completed" IN (0, 1)), "skipped" INTEGER NOT NULL DEFAULT 0 CHECK ("skipped" IN (0, 1)))''',
  'CREATE INDEX idx_play_events_server_time ON play_events(server_id, started_at)',
  'CREATE INDEX idx_play_events_server_artist ON play_events(server_id, artist_id)',
  'CREATE INDEX idx_play_events_server_track ON play_events(server_id, track_id)',
  "INSERT INTO local_tracks (id, server_id, file_path, title, play_count) VALUES ('t1', 's', '/a.mp3', 'Song', 4)",
  "INSERT INTO local_playlists (id, server_id, name) VALUES ('p1', 's', 'Mine')",
  "INSERT INTO play_events (server_id, track_id, started_at) VALUES ('s', 't1', 1700000000)",
  'PRAGMA user_version = 7',
];

/// What v9 added to v8, with one download.
const _v9Additions = [
  '''CREATE TABLE "downloads" ("server_id" TEXT NOT NULL, "item_id" TEXT NOT NULL, "track_json" TEXT NOT NULL, "album_id" TEXT NULL, "format" TEXT NOT NULL, "ext" TEXT NOT NULL, "bitrate" INTEGER NULL, "quality_label" TEXT NULL, "codec" TEXT NULL, "size" INTEGER NULL, "downloaded_at" INTEGER NOT NULL, PRIMARY KEY ("server_id", "item_id"))''',
  '''CREATE TABLE "album_snapshots" ("server_id" TEXT NOT NULL, "album_id" TEXT NOT NULL, "kind" TEXT NOT NULL, "entity_json" TEXT NOT NULL, "saved_at" INTEGER NOT NULL, PRIMARY KEY ("server_id", "album_id"))''',
  '''CREATE TABLE "album_snapshot_tracks" ("server_id" TEXT NOT NULL, "album_id" TEXT NOT NULL, "position" INTEGER NOT NULL, "track_id" TEXT NOT NULL, "track_json" TEXT NOT NULL, PRIMARY KEY ("server_id", "album_id", "position"))''',
  'CREATE INDEX idx_downloads_server_album ON downloads(server_id, album_id)',
  "INSERT INTO downloads (server_id, item_id, track_json, format, ext, downloaded_at) VALUES ('s', 't1', '{}', 'mp3', 'mp3', 1700000000)",
  'PRAGMA user_version = 9',
];

Future<Set<String>> _indexes(LocalMusicDatabase db) async => {
  for (final row
      in await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND name NOT LIKE 'sqlite_autoindex%'",
          )
          .get())
    row.read<String>('name'),
};

void main() {
  // Two databases at once (the upgraded one and a fresh one to compare to).
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('a v7 database upgrades with its data and the new indexes', () async {
    final db = LocalMusicDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) {
          for (final sql in _v7Schema) {
            raw.execute(sql);
          }
        },
      ),
    );
    addTearDown(db.close);

    final track = await db.select(db.localTracks).getSingle();
    expect(track.title, 'Song');
    expect(track.playCount, 4);
    expect(await db.select(db.localPlaylists).get(), hasLength(1));
    expect(await db.select(db.playEvents).get(), hasLength(1));
    // v14: a favourite can bring its item with it.
    await db
        .into(db.localFavorites)
        .insert(
          LocalFavoritesCompanion.insert(
            itemId: 'f',
            serverId: 'plex',
            itemType: 'song',
            itemJson: const Value('{}'),
          ),
        );
    expect((await db.select(db.localFavorites).get()).last.itemJson, '{}');

    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.single, 20);

    final names = await _indexes(db);
    expect(
      names,
      containsAll([
        'idx_tracks_server_title_key',
        'idx_tracks_server_added',
        'idx_tracks_server_last_played',
        'idx_tracks_server_play_count',
        'idx_albums_server_name_key',
        'idx_albums_server_created',
        'idx_artists_server_name_key',
        'idx_track_genres_genre',
        'idx_tracks_server_album',
        'idx_tracks_server_artist',
        'idx_play_events_server_time',
      ]),
    );
    for (final retired in LocalMusicDatabase.retiredIndexes) {
      expect(names, isNot(contains(retired)));
    }

    // Same index set as a database created by the current code.
    final fresh = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    addTearDown(fresh.close);
    await fresh.select(fresh.localTracks).get();
    expect(names, await _indexes(fresh));
  });

  // v8 = the v7 schema with the indexes v8 retired dropped and its own added.
  final v8 = [
    for (final sql in _v7Schema)
      if (!const [
            'idx_tracks_play_count',
            'idx_play_events_server_artist',
            'idx_play_events_server_track',
          ].any(sql.contains) &&
          !sql.startsWith('PRAGMA'))
        sql,
    'CREATE INDEX idx_tracks_server_title ON local_tracks(server_id, title COLLATE NOCASE)',
    'CREATE INDEX idx_tracks_server_modified ON local_tracks(server_id, file_modified_at)',
    'CREATE INDEX idx_tracks_server_last_played ON local_tracks(server_id, last_played_at)',
    'CREATE INDEX idx_tracks_server_play_count ON local_tracks(server_id, play_count)',
    'CREATE INDEX idx_albums_server_name ON local_albums(server_id, name COLLATE NOCASE)',
    'CREATE INDEX idx_albums_server_created ON local_albums(server_id, date_created)',
    'CREATE INDEX idx_artists_server_name ON local_artists(server_id, name COLLATE NOCASE)',
    'CREATE INDEX idx_track_genres_server_genre ON local_track_genres(server_id, genre_id, track_id)',
    'PRAGMA user_version = 8',
  ];
  test('a v8 database upgrades: the downloads tables appear, the rest is '
      'untouched', () async {
    final db = LocalMusicDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) {
          for (final sql in v8) {
            raw.execute(sql);
          }
        },
      ),
    );
    addTearDown(db.close);

    expect((await db.select(db.localTracks).getSingle()).playCount, 4);
    expect(await db.select(db.playEvents).get(), hasLength(1));
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.single, 20);

    // The new tables work, keyed by server.
    for (final server in ['a', 'b']) {
      await db
          .into(db.downloads)
          .insert(
            DownloadsCompanion.insert(
              serverId: server,
              itemId: 'same-id',
              trackJson: '{}',
              format: 'mp3',
              ext: 'mp3',
              downloadedAt: DateTime(2026),
            ),
          );
    }
    expect(await db.select(db.downloads).get(), hasLength(2));
    await db
        .into(db.albumSnapshots)
        .insert(
          AlbumSnapshotsCompanion.insert(
            serverId: 'a',
            albumId: 'alb',
            kind: 'album',
            entityJson: '{}',
            savedAt: DateTime(2026),
          ),
        );
    await db
        .into(db.albumSnapshotTracks)
        .insert(
          AlbumSnapshotTracksCompanion.insert(
            serverId: 'a',
            albumId: 'alb',
            position: 0,
            trackId: 't',
            trackJson: '{}',
          ),
        );

    final names = await _indexes(db);
    expect(names, contains('idx_downloads_server_album'));
    final fresh = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    addTearDown(fresh.close);
    await fresh.select(fresh.downloads).get();
    expect(names, await _indexes(fresh));
  });

  test('a v9 database upgrades to v10: the lookups of an album, an artist '
      'and a genre get their new indexes, the data stays', () async {
    final db = LocalMusicDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) {
          for (final sql in [...v8, ..._v9Additions]) {
            raw.execute(sql);
          }
        },
      ),
    );
    addTearDown(db.close);

    expect((await db.select(db.localTracks).getSingle()).playCount, 4);
    expect(await db.select(db.localPlaylists).get(), hasLength(1));
    expect((await db.select(db.downloads).getSingle()).itemId, 't1');
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.single, 20);

    final names = await _indexes(db);
    for (final retired in LocalMusicDatabase.retiredIndexes) {
      expect(names, isNot(contains(retired)));
    }
    final fresh = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    addTearDown(fresh.close);
    await fresh.select(fresh.localTracks).get();
    expect(names, await _indexes(fresh));
  });

  test('names written before get their keys, accents and all', () async {
    final db = LocalMusicDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) {
          for (final sql in [
            ..._v7Schema,
            'INSERT INTO local_tracks (id, server_id, file_path, title, '
                "artist_name, album_name) VALUES ('t1', 'other', '/b', "
                "'Perch\u00e9', 'Zo\u00eb', NULL)",
            'INSERT INTO local_playlists (id, server_id, name) '
                "VALUES ('p2', 's', 'Citt\u00e0')",
          ]) {
            raw.execute(sql);
          }
        },
      ),
    );
    addTearDown(db.close);
    final tracks = await db.select(db.localTracks).get();
    expect(
      {for (final t in tracks) t.serverId: (t.titleKey, t.namesKey)},
      {'s': ('song', '\n'), 'other': ('perche', 'zoe\n')},
    );
    expect([
      for (final p in await db.select(db.localPlaylists).get()) p.nameKey,
    ], unorderedEquals(['mine', 'citta']));
  });

  test('a title-ordered page is served by the new index', () async {
    final db = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final plan = await db
        .customSelect(
          'EXPLAIN QUERY PLAN SELECT * FROM local_tracks WHERE server_id = ? '
          'ORDER BY title_key LIMIT 50',
          variables: [Variable.withString('s')],
        )
        .get();
    final detail = plan.map((r) => r.read<String>('detail')).join(' | ');
    expect(detail, contains('idx_tracks_server_title_key'));
    expect(detail, isNot(contains('TEMP B-TREE')));
  });

  test('a v10 database gets the tables of the Library', () async {
    final fresh = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    addTearDown(fresh.close);
    final schema = [
      for (final r
          in await fresh
              .customSelect(
                'SELECT sql FROM sqlite_master WHERE sql IS NOT NULL '
                "AND tbl_name NOT LIKE 'collection_%' "
                "AND tbl_name NOT IN ('downloads', 'album_snapshots', "
                "'album_snapshot_tracks', 'queued_downloads', 'unsent_plays') "
                "AND name NOT LIKE 'sqlite_%'",
              )
              .get())
        r.read<String>('sql'),
    ];
    final db = LocalMusicDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) {
          for (final sql in [...schema, ..._v9Additions]) {
            raw.execute(sql);
          }
          raw
            ..execute(
              'INSERT INTO local_playlists (id, server_id, name) '
              "VALUES ('p1', 's', 'Mine')",
            )
            ..execute('PRAGMA user_version = 10');
        },
      ),
    );
    addTearDown(db.close);
    expect(await db.select(db.localPlaylists).get(), hasLength(1));
    expect(await db.select(db.collectionPieces).get(), isEmpty);
    expect(await db.select(db.collectionItems).get(), isEmpty);
    expect(await _indexes(db), await _indexes(fresh));
  });

  test('a v11 database keeps its downloads, as asked for, and gets the queue '
      'and the plays not sent', () async {
    final fresh = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    addTearDown(fresh.close);
    final schema = [
      for (final r
          in await fresh
              .customSelect(
                'SELECT sql FROM sqlite_master WHERE sql IS NOT NULL '
                "AND tbl_name NOT IN ('downloads', 'album_snapshots', "
                "'album_snapshot_tracks', 'queued_downloads', 'unsent_plays') "
                "AND name NOT LIKE 'sqlite_%'",
              )
              .get())
        r.read<String>('sql'),
    ];
    final db = LocalMusicDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) {
          for (final sql in [...schema, ..._v9Additions]) {
            raw.execute(sql);
          }
          raw.execute('PRAGMA user_version = 11');
        },
      ),
    );
    addTearDown(db.close);

    final kept = await db.select(db.downloads).getSingle();
    expect(kept.itemId, 't1');
    expect(kept.automatic, isFalse);
    expect(await db.select(db.queuedDownloads).get(), isEmpty);
    expect(await db.select(db.unsentPlays).get(), isEmpty);
    expect(await _indexes(db), await _indexes(fresh));
  });

  test('a v14 database has every file read again, and its albums are as old '
      'as their first song', () async {
    final dir = Directory.systemTemp.createTempSync('flumael_v14_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/v14.sqlite');
    final before = LocalMusicDatabase.forTesting(NativeDatabase(file));
    for (final sql in [
      'DROP INDEX idx_tracks_server_added',
      for (final (table, column) in const [
        ('local_tracks', 'owner_name'),
        ('local_tracks', 'fingerprint'),
        ('local_playlists', 'source_path'),
        ('local_playlists', 'source_modified_at'),
      ])
        'ALTER TABLE $table DROP COLUMN $column',
      'CREATE INDEX idx_tracks_server_modified '
          'ON local_tracks(server_id, file_modified_at)',
      'INSERT INTO local_tracks (id, server_id, file_path, title, title_key, '
          'names_key, album_id, added_at, file_modified_at, play_count) '
          "VALUES ('t', 's', '/a.mp3', 'A', 'a', '', 'al', 100, 900, 4)",
      'INSERT INTO local_albums (id, server_id, name, date_created) '
          "VALUES ('al', 's', 'Sea', 900)",
      "INSERT INTO local_playlists (id, server_id, name) VALUES ('p', 's', 'P')",
      'PRAGMA user_version = 14',
    ]) {
      await before.customStatement(sql);
    }
    await before.close();

    final db = LocalMusicDatabase.forTesting(NativeDatabase(file));
    addTearDown(db.close);
    final song = await db.select(db.localTracks).getSingle();
    expect((song.readAgain, song.playCount), (true, 4));
    expect((song.ownerName, song.fingerprint), (null, null));
    final album = await db.select(db.localAlbums).getSingle();
    expect(album.dateCreated!.millisecondsSinceEpoch, 100000);
    expect((await db.select(db.localPlaylists).getSingle()).sourcePath, null);

    final fresh = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    addTearDown(fresh.close);
    expect(await _columns(db), await _columns(fresh));
    expect(await _indexes(db), await _indexes(fresh));
  });

  test('a v17 database knows of no song left out', () async {
    final dir = Directory.systemTemp.createTempSync('flumael_v17_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/v17.sqlite');
    final fresh = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    final columns = await _columns(fresh);
    await fresh.close();

    final before = LocalMusicDatabase.forTesting(NativeDatabase(file));
    await before
        .into(before.albumSnapshots)
        .insert(
          AlbumSnapshotsCompanion.insert(
            serverId: 's',
            albumId: 'mare',
            kind: 'playlist',
            entityJson: '{}',
            savedAt: DateTime(2026),
          ),
        );
    await before.customStatement(
      'ALTER TABLE album_snapshots DROP COLUMN left_out',
    );
    await before.customStatement('PRAGMA user_version = 17');
    await before.close();

    final after = LocalMusicDatabase.forTesting(NativeDatabase(file));
    expect((await after.select(after.albumSnapshots).getSingle()).leftOut, 0);
    expect(await _columns(after), columns);
    // Stopped before SQLite was told the version: it runs again.
    await after.customStatement('PRAGMA user_version = 17');
    await after.close();
    final again = LocalMusicDatabase.forTesting(NativeDatabase(file));
    expect(await _columns(again), columns);
    await again.close();
  });

  test(
    'a v19 database remembers what goes, and what a server missed',
    () async {
      final dir = Directory.systemTemp.createTempSync('flumael_v19_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/v19.sqlite');
      final fresh = LocalMusicDatabase.forTesting(NativeDatabase.memory());
      final columns = await _columns(fresh);
      await fresh.close();

      final before = LocalMusicDatabase.forTesting(NativeDatabase(file));
      await before
          .into(before.localTracks)
          .insert(
            LocalTracksCompanion.insert(
              id: 't',
              serverId: 's',
              filePath: '/a.mp3',
              title: 'A',
              playCount: const Value(4),
            ),
          );
      await before.customStatement('DROP TABLE removed_tracks');
      await before.customStatement('DROP TABLE unsent_hearts');
      await before.customStatement('PRAGMA user_version = 19');
      await before.close();

      // The second time stopped before SQLite was told the version.
      for (var i = 0; i < 2; i++) {
        final after = LocalMusicDatabase.forTesting(NativeDatabase(file));
        expect(await _columns(after), columns);
        expect(
          (await after.select(after.localTracks).getSingle()).playCount,
          4,
        );
        expect(await after.select(after.removedTracks).get(), isEmpty);
        expect(await after.select(after.unsentHearts).get(), isEmpty);
        await after.customStatement('PRAGMA user_version = 19');
        await after.close();
      }
    },
  );

  test(
    'a v18 database gets the names of what is heard, and what was found',
    () async {
      final dir = Directory.systemTemp.createTempSync('flumael_v18_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/v18.sqlite');
      final fresh = LocalMusicDatabase.forTesting(NativeDatabase.memory());
      final columns = await _columns(fresh);
      await fresh.close();

      final before = LocalMusicDatabase.forTesting(NativeDatabase(file));
      await before
          .into(before.playEvents)
          .insert(
            PlayEventsCompanion.insert(
              serverId: 's',
              trackId: 't',
              startedAt: DateTime(2026),
            ),
          );
      await before.customStatement('ALTER TABLE play_events DROP COLUMN title');
      await before.customStatement('DROP TABLE recent_found');
      await before.customStatement('DROP TABLE lyric_shifts');
      await before.customStatement('PRAGMA user_version = 18');
      await before.close();

      for (var again = 0; again < 2; again++) {
        final after = LocalMusicDatabase.forTesting(NativeDatabase(file));
        final heard = await after.select(after.playEvents).getSingle();
        expect((heard.trackId, heard.title), ('t', null));
        expect(await _columns(after), columns);
        // Stopped before SQLite was told the version: it runs again.
        await after.customStatement('PRAGMA user_version = 18');
        await after.close();
      }
    },
  );

  test('a v16 database gets the pins, none written yet', () async {
    final dir = Directory.systemTemp.createTempSync('flumael_v16_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/v16.sqlite');
    // Twice, the second with the table already there: a step may run again.
    for (final sql in ['DROP TABLE pins', 'SELECT 1']) {
      final before = LocalMusicDatabase.forTesting(NativeDatabase(file));
      await before.customStatement(sql);
      await before.customStatement('PRAGMA user_version = 16');
      await before.close();
      final db = LocalMusicDatabase.forTesting(NativeDatabase(file));
      expect(await db.select(db.pins).get(), isEmpty);
      final fresh = LocalMusicDatabase.forTesting(NativeDatabase.memory());
      expect(await _columns(db), await _columns(fresh));
      await fresh.close();
      await db.close();
    }
  });

  test('a v15 database keeps its downloads as they were, and no playlist '
      'of it follows its changes', () async {
    final dir = Directory.systemTemp.createTempSync('flumael_v15_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/v15.sqlite');
    final before = LocalMusicDatabase.forTesting(NativeDatabase(file));
    for (final sql in [
      'ALTER TABLE downloads DROP COLUMN for_playlist',
      'ALTER TABLE album_snapshots DROP COLUMN follows',
      'INSERT INTO downloads (server_id, item_id, track_json, format, ext, '
          "downloaded_at) VALUES ('s', 't', '{}', 'mp3', 'mp3', 1)",
      'INSERT INTO album_snapshots (server_id, album_id, kind, entity_json, '
          "saved_at) VALUES ('s', 'p', 'playlist', '{}', 1)",
      'PRAGMA user_version = 15',
    ]) {
      await before.customStatement(sql);
    }
    await before.close();

    final db = LocalMusicDatabase.forTesting(NativeDatabase(file));
    addTearDown(db.close);
    expect((await db.select(db.downloads).getSingle()).forPlaylist, isFalse);
    expect((await db.select(db.albumSnapshots).getSingle()).follows, isFalse);
    final fresh = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    addTearDown(fresh.close);
    expect(await _columns(db), await _columns(fresh));
  });

  test(
    'an upgrade from v11 stopped at any point goes on the next time',
    () async {
      final dir = await Directory.systemTemp.createTemp('flumael_migration');
      addTearDown(() => dir.delete(recursive: true));
      final fresh = LocalMusicDatabase.forTesting(NativeDatabase.memory());
      addTearDown(fresh.close);
      final schema = [
        for (final r
            in await fresh
                .customSelect(
                  'SELECT sql FROM sqlite_master WHERE sql IS NOT NULL '
                  "AND tbl_name NOT IN ('downloads', 'album_snapshots', "
                  "'album_snapshot_tracks', 'queued_downloads', 'unsent_plays', "
                  "'moved_items') AND name NOT LIKE 'sqlite_%' "
                  "AND name NOT LIKE 'idx_%_key'",
                )
                .get())
          r.read<String>('sql'),
      ];
      const v13 = {
        'local_tracks': ['title_key', 'names_key', 'read_again'],
        'local_albums': ['name_key', 'artist_key'],
        'local_artists': ['name_key'],
        'local_genres': ['name_key'],
        'local_playlists': ['name_key'],
        'collection_items': ['name_key'],
      };
      final columns = await _columns(fresh);
      final indexes = await _indexes(fresh);

      // One more each time, until an upgrade gets to the end.
      var stopAt = 0;
      for (var ended = false; !ended; stopAt++) {
        final file = File('${dir.path}/$stopAt.sqlite');
        final stopped = LocalMusicDatabase.forTesting(
          NativeDatabase(
            file,
            setup: (raw) {
              for (final sql in [...schema, ..._v9Additions]) {
                raw.execute(sql);
              }
              for (final MapEntry(key: table, value: names) in v13.entries) {
                for (final name in names) {
                  raw.execute('ALTER TABLE $table DROP COLUMN $name');
                }
              }
              raw
                ..execute(
                  'INSERT INTO local_tracks (id, server_id, file_path, title, '
                  "play_count) VALUES ('t1', 's', '/a.mp3', 'Élan', 4)",
                )
                ..execute('PRAGMA user_version = 11');
            },
          ).interceptWith(_StopsAt(stopAt)),
        );
        try {
          await stopped.customSelect('SELECT 1').get();
          ended = true;
        } on _Stopped {
          // Closed by the system, there.
        }
        await stopped.close();

        final again = LocalMusicDatabase.forTesting(NativeDatabase(file));
        final kept = await again.select(again.downloads).getSingle();
        expect(kept.itemId, 't1', reason: 'stopped at $stopAt');
        expect(kept.automatic, isFalse);
        final song = await again.select(again.localTracks).getSingle();
        expect(song.titleKey, 'elan', reason: 'stopped at $stopAt');
        expect(song.playCount, 4);
        expect(await _columns(again), columns, reason: 'stopped at $stopAt');
        expect(await _indexes(again), indexes, reason: 'stopped at $stopAt');
        await again.close();
      }
      expect(stopAt, greaterThan(20), reason: 'the upgrade was seen');
    },
  );
}

Future<Map<String, Set<String>>> _columns(LocalMusicDatabase db) async => {
  for (final table in db.allTables)
    table.actualTableName: {
      for (final r
          in await db
              .customSelect('PRAGMA table_info(${table.actualTableName})')
              .get())
        r.read<String>('name'),
    },
};

class _Stopped implements Exception {}

/// Lets [_left] writes of an upgrade through, and no more.
class _StopsAt extends QueryInterceptor {
  _StopsAt(this._left);

  int _left;

  void _write() {
    if (_left-- <= 0) throw _Stopped();
  }

  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) =>
      executor.ensureOpen(_Upgrading(user, this));

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    _write();
    await super.runCustom(executor, statement, args);
  }

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    _write();
    await super.commitTransaction(inner);
  }
}

class _Upgrading implements QueryExecutorUser {
  _Upgrading(this._user, this._stop);

  final QueryExecutorUser _user;
  final _StopsAt _stop;

  @override
  int get schemaVersion => _user.schemaVersion;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) =>
      _user.beforeOpen(executor.interceptWith(_stop), details);
}
