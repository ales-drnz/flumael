// "Tilmo & Carfendal" is one name now: what a library read before calls
// "Tilmo" gets another id, and favourites, history, the Library and the
// downloads go with it.

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value, Variable;
import 'package:drift/native.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/pins/pin_store.dart';
import 'package:flumael/infrastructure/servers/local/local_indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_db_writer.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_run.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/artist_resolver.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/metadata_extractor.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/memory_path_provider.dart';

const _s = 's';

/// Of a file, and of a name as it was up to version 14.
String _id(String of) => IndexingDbWriter.makeId(_s + of);
String _artist(String name) => IndexingDbWriter.artistIdOf(_s, name);
String _album(String artist, String name) =>
    IndexingDbWriter.albumIdOf(_s, artist, name);

/// An MP3 of nothing but its tag.
List<int> _tagged({required String artist, required String album, String? of}) {
  List<int> frame(String id, String text) => [
    ...ascii.encode(id),
    0, 0, 0, text.length + 1, 0, 0, 0, //
    ...latin1.encode(text),
  ];
  final frames = [
    ...frame('TPE1', artist),
    ...frame('TALB', album),
    if (of != null) ...frame('TPE2', of),
  ];
  return [
    ...ascii.encode('ID3'), 3, 0, 0, //
    0, 0, frames.length >> 7, frames.length & 0x7f,
    ...frames,
    ...List.filled(256, 0),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('two artists are parted by feat. alone', () {
    expect(
      [
        'Tilmo & Carfendal', 'Slate, Fern & Ember', 'Walking with Herons', //
        'Ann feat. Bob',
        'Ann ft Bob',
        'Ann (Featuring Bob & Cy)',
        'Quiet Feat',
        'Ann; Bob', 'X', 'feat. Bob',
      ].map(ArtistResolver.primaryOf),
      [
        'Tilmo & Carfendal', 'Slate, Fern & Ember', 'Walking with Herons', //
        'Ann', 'Ann', 'Ann', 'Quiet Feat', 'Ann; Bob', 'X', 'feat. Bob',
      ],
    );
  });

  group('a library read before', () {
    late Directory folder;
    late File file;
    late LocalMusicDatabase db;
    late IndexingOutcome outcome;

    LocalMusicDatabase open() =>
        LocalMusicDatabase.forTesting(NativeDatabase(file));

    Future<void> song(String path, List<int> bytes) => (File(
      '${folder.path}/$path',
    )..parent.createSync(recursive: true)).writeAsBytes(bytes);
    String track(String path) => _id('${folder.path}/$path');

    Future<void> index() => LocalIndexingService(
      db: db,
      serverId: _s,
      rootPath: folder.path,
      onProgress:
          ({
            required int scanned,
            required int total,
            String? currentFile,
            bool force = false,
          }) {},
      onDone: (o) => outcome = o,
    ).startIndexing(force: true);

    const ledgers = 'TC/Ledgers/1.mp3';
    const guest = 'Dalmo/Visits/2.mp3';
    const fire = 'SFE/Thresher/1.mp3';

    Future<List<String>> favourites() async => [
      for (final f in await db.select(db.localFavorites).get()) f.itemId,
    ];

    /// Everything as version 12 left it.
    setUp(() async {
      installMemoryPathProvider(prefix: 'flumael_moved_test_');
      folder = Directory.systemTemp.createTempSync('flumael_moved_');
      addTearDown(() => folder.deleteSync(recursive: true));
      file = File('${folder.path}/index.db');
      await song(
        ledgers,
        _tagged(artist: 'Tilmo & Carfendal', album: 'Ledgers'),
      );
      await song(
        'Dalmo/Visits/1.mp3',
        _tagged(artist: 'Dalmo', album: 'Visits', of: 'Dalmo'),
      );
      await song(
        guest,
        _tagged(artist: 'Dalmo & Rienza', album: 'Visits', of: 'Dalmo'),
      );
      await song(
        fire,
        _tagged(artist: 'Slate, Fern & Ember', album: 'Thresher'),
      );
      await song(
        'Slate/Slate 2/1.mp3',
        _tagged(artist: 'Slate', album: 'Slate 2'),
      );
      db = open();
      await index();

      Future<void> as(String path, String artist, String album) async {
        await (db.update(
          db.localTracks,
        )..where((t) => t.id.equals(track(path)))).write(
          LocalTracksCompanion(
            artistId: Value(_id(artist)),
            albumId: Value(_id('$artist$album')),
          ),
        );
        await db
            .into(db.localArtists)
            .insertOnConflictUpdate(
              LocalArtistsCompanion.insert(
                id: _id(artist),
                serverId: _s,
                name: artist,
              ),
            );
        await db
            .into(db.localAlbums)
            .insertOnConflictUpdate(
              LocalAlbumsCompanion.insert(
                id: _id('$artist$album'),
                serverId: _s,
                name: album,
                artistId: Value(_id(artist)),
                artistName: Value(artist),
              ),
            );
      }

      await as(ledgers, 'Tilmo', 'Ledgers');
      await as(fire, 'Slate', 'Thresher');
      await as('Dalmo/Visits/1.mp3', 'Dalmo', 'Visits');
      await as(guest, 'Dalmo', 'Visits');
      await as('Slate/Slate 2/1.mp3', 'Slate', 'Slate 2');
      await IndexingDbWriter.removeOrphans(db, _s);

      for (final (id, type) in [
        (_id('Tilmo'), 'artist'),
        (_id('TilmoLedgers'), 'album'),
        (_id('Slate'), 'artist'),
      ]) {
        await db
            .into(db.localFavorites)
            .insert(
              LocalFavoritesCompanion.insert(
                itemId: id,
                serverId: _s,
                itemType: type,
              ),
            );
      }
      for (final (id, artist, album) in [
        (track(ledgers), 'Tilmo', 'Ledgers'),
        (track(fire), 'Slate', 'Thresher'),
        ('gone', 'Tilmo', 'Ledgers'),
      ]) {
        await db
            .into(db.playEvents)
            .insert(
              PlayEventsCompanion.insert(
                serverId: _s,
                trackId: id,
                artistId: Value(_id(artist)),
                albumId: Value(_id('$artist$album')),
                startedAt: DateTime(2026),
              ),
            );
      }
      final song1 = MediaEntity(
        id: track(ledgers),
        name: 'America',
        type: MediaItemType.song,
        artist: 'Tilmo & Carfendal',
        artistId: _id('Tilmo'),
        albumId: _id('TilmoLedgers'),
      );
      final album = MediaEntity(
        id: _id('TilmoLedgers'),
        name: 'Ledgers',
        type: MediaItemType.album,
        artist: 'Tilmo',
        artistId: _id('Tilmo'),
      );
      final artist = MediaEntity(
        id: _id('Tilmo'),
        name: 'Tilmo',
        type: MediaItemType.artist,
      );
      await db
          .into(db.recentFound)
          .insert(
            RecentFoundCompanion.insert(
              serverId: _s,
              itemId: album.id,
              kind: 'album',
              foundAt: 1,
              itemJson: jsonEncode(album.toJson()),
            ),
          );
      await PinStore(db, _s).edit(
        (_) => [
          const MediaEntity(
            id: 'plays',
            name: 'Plays',
            type: MediaItemType.playlist,
          ),
          album,
        ],
      );
      for (final piece in [artist, album]) {
        await db
            .into(db.collectionPieces)
            .insert(
              CollectionPiecesCompanion.insert(
                serverId: _s,
                itemId: piece.id,
                kind: piece.type.name,
                mark: 'added',
                itemJson: jsonEncode(piece.toJson()),
                addedAt: DateTime(2026),
                filledAt: Value(DateTime(2026)),
              ),
            );
      }
      await db
          .into(db.downloads)
          .insert(
            DownloadsCompanion.insert(
              serverId: _s,
              itemId: song1.id,
              trackJson: jsonEncode(song1.toJson()),
              albumId: Value(song1.albumId),
              format: 'mp3',
              ext: 'mp3',
              downloadedAt: DateTime(2026),
            ),
          );
      await db
          .into(db.downloads)
          .insert(
            DownloadsCompanion.insert(
              serverId: _s,
              itemId: 'bad',
              trackJson: '{not json',
              format: 'mp3',
              ext: 'mp3',
              downloadedAt: DateTime(2026),
            ),
          );
      await db
          .into(db.albumSnapshots)
          .insert(
            AlbumSnapshotsCompanion.insert(
              serverId: _s,
              albumId: album.id,
              kind: 'album',
              entityJson: jsonEncode(album.toJson()),
              savedAt: DateTime(2026),
            ),
          );
      await db
          .into(db.albumSnapshotTracks)
          .insert(
            AlbumSnapshotTracksCompanion.insert(
              serverId: _s,
              albumId: album.id,
              position: 0,
              trackId: song1.id,
              trackJson: jsonEncode(song1.toJson()),
            ),
          );
      await File(
        await ServerStoragePaths.offlineCoverPath(_s, album.id),
      ).writeAsBytes([1, 2, 3]);

      // Back to the shape of version 12.
      for (final (table, columns) in const [
        (
          'local_tracks',
          [
            'title_key', 'names_key', 'read_again', //
            'owner_name', 'fingerprint',
          ],
        ),
        ('local_albums', ['name_key', 'artist_key']),
        ('local_artists', ['name_key']),
        ('local_genres', ['name_key']),
        ('local_playlists', ['name_key', 'source_path', 'source_modified_at']),
        ('collection_items', ['name_key']),
      ]) {
        for (final index in const [
          'idx_tracks_server_title_key',
          'idx_albums_server_name_key',
          'idx_artists_server_name_key',
          'idx_collection_items_name_key',
        ]) {
          await db.customStatement('DROP INDEX IF EXISTS $index');
        }
        for (final column in columns) {
          await db.customStatement('ALTER TABLE $table DROP COLUMN $column');
        }
      }
      await db.customStatement('DROP TABLE moved_items');
      await db.customStatement('PRAGMA user_version = 12');
      await db.close();
      db = open();
      addTearDown(() => db.close());
    });

    Future<void> checkMoved() async {
      final tilmo = _artist('Tilmo & Carfendal');
      final album = _album('Tilmo & Carfendal', 'Ledgers');
      expect(
        await favourites(),
        unorderedEquals([tilmo, album, _artist('Slate')]),
      );

      final events = {
        for (final e in await db.select(db.playEvents).get()) e.trackId: e,
      };
      expect(events[track(ledgers)]!.artistId, tilmo);
      expect(events[track(ledgers)]!.albumId, album);
      expect(events['gone']!.artistId, tilmo);
      expect(events['gone']!.albumId, album);
      // Slate is still there; the song that was not theirs has moved.
      expect(events[track(fire)]!.artistId, _artist('Slate, Fern & Ember'));

      final pieces = await db.select(db.collectionPieces).get();
      expect(pieces.map((p) => p.itemId), unorderedEquals([tilmo, album]));
      final piece = MediaEntity.fromJson(
        jsonDecode(pieces.firstWhere((p) => p.itemId == tilmo).itemJson)
            as Map<String, dynamic>,
      );
      expect((piece.id, piece.name), (tilmo, 'Tilmo & Carfendal'));
      expect(pieces.map((p) => p.filledAt), everyElement(isNull));

      final downloads = {
        for (final d in await db.select(db.downloads).get()) d.itemId: d,
      };
      expect(downloads['bad']!.trackJson, '{not json');
      final kept = downloads[track(ledgers)]!;
      expect(kept.albumId, album);
      final json = jsonDecode(kept.trackJson) as Map;
      expect((json['artistId'], json['albumId']), (tilmo, album));
      final snapshot = await db.select(db.albumSnapshots).getSingle();
      expect(snapshot.albumId, album);
      expect(
        jsonDecode(snapshot.entityJson),
        allOf(containsPair('id', album), containsPair('artistId', tilmo)),
      );
      expect(
        (await db.select(db.albumSnapshotTracks).getSingle()).albumId,
        album,
      );
      expect(
        await ServerStoragePaths.existingOfflineCoverPath(_s, album),
        isNotNull,
      );
      expect(
        await ServerStoragePaths.existingOfflineCoverPath(
          _s,
          _id('TilmoLedgers'),
        ),
        isNull,
      );
      final pins = await PinStore(db, _s).load();
      expect(pins.map((p) => p.id).toList(), ['plays', album]);
      expect(pins.last.artistId, tilmo);
      final found = await db.select(db.recentFound).getSingle();
      expect(found.itemId, album);
      expect(found.itemJson, contains(tilmo));
      expect(await db.select(db.movedItems).get(), isEmpty);
    }

    test('is read again once, and nothing is lost', () async {
      final again = await db
          .customSelect(
            'SELECT id FROM local_tracks WHERE read_again = 1 '
            'AND server_id = ?',
            variables: [const Variable(_s)],
          )
          .map((r) => r.read<String>('id'))
          .get();
      expect(again, hasLength(5));
      final keys = await db.select(db.localTracks).get();
      expect(keys.map((t) => t.titleKey), everyElement(isNotEmpty));

      await index();
      expect(outcome.moved, isTrue);
      expect(outcome.read, 5);
      await checkMoved();
      // Whose album it is was said by the file.
      final rows = await db.select(db.localTracks).get();
      expect(
        rows.firstWhere((t) => t.id == track(guest)).artistId,
        _artist('Dalmo'),
      );

      await index();
      expect(outcome.read, 0, reason: 'once is enough');
      expect(outcome.moved, isFalse);
    });

    test('nor where a folder can never be listed', () async {
      // One that moves is in a folder that will not be opened.
      final locked = Directory('${folder.path}/SFE');
      final other = Directory('${folder.path}/lost+found')..createSync();
      void mode(String mode, Directory of) =>
          Process.runSync('chmod', [mode, of.path]);
      mode('000', locked);
      mode('000', other);
      addTearDown(() {
        mode('755', locked);
        mode('755', other);
      });

      await index();
      final tilmo = _artist('Tilmo & Carfendal');
      final album = _album('Tilmo & Carfendal', 'Ledgers');
      expect(outcome.moved, isTrue);
      expect(await favourites(), unorderedEquals([tilmo, album, _id('Slate')]));
      final pieces = await db.select(db.collectionPieces).get();
      expect(pieces.map((p) => p.itemId), unorderedEquals([tilmo, album]));
      final kept = await (db.select(
        db.downloads,
      )..where((d) => d.itemId.equals(track(ledgers)))).getSingle();
      expect(kept.albumId, album);
      final events = {
        for (final e in await db.select(db.playEvents).get()) e.trackId: e,
      };
      expect(events['gone']!.artistId, tilmo);
      expect(events[track(fire)]!.artistId, _id('Slate'));
      // What was not seen is not taken for gone.
      expect(await db.select(db.localTracks).get(), hasLength(5));
      final artists = await db.select(db.localArtists).get();
      expect(artists.map((a) => a.name), isNot(contains('Tilmo')));

      await index();
      expect(outcome.moved, isFalse, reason: 'once is enough');

      // It opens after all.
      mode('755', locked);
      await index();
      expect(outcome.moved, isTrue);
      mode('755', other);
      await index();
      await checkMoved();
    }, skip: Platform.isWindows ? 'needs a folder that will not open' : false);

    test('nor when it is interrupted half way', () async {
      const meta = AudioMetadata(artist: 'Tilmo & Carfendal', album: 'Ledgers');
      final run = IndexingRun(
        db: db,
        serverId: _s,
        reReadAll: false,
        source: 'test',
      );
      await run.start();
      final path = '${folder.path}/$ledgers';
      final stat = File(path).statSync();
      expect(
        run.needsRead(path, modifiedAt: stat.modified, size: stat.size),
        isTrue,
      );
      run.walked();
      run.add(
        IndexedTrack.of(
          serverId: _s,
          filePath: path,
          folders: const ['TC', 'Ledgers'],
          meta: meta,
          fileModifiedAt: stat.modified,
          fileSize: stat.size,
        ),
      );
      // Cut short, and the app closed with it.
      await run.writer.flush();
      expect(await db.select(db.movedItems).get(), hasLength(2));
      expect(await favourites(), contains(_id('Tilmo')));
      await db.close();
      db = open();

      await index();
      expect(outcome.read, 4);
      await checkMoved();
    });

    test('the upgrade itself can be done twice', () async {
      await db.customStatement('PRAGMA user_version = 12');
      await db.close();
      db = open();
      expect(await db.select(db.localTracks).get(), hasLength(5));
      await index();
      await checkMoved();
    });
  });
}
