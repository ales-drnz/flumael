// The local-folder indexer against a real folder on disk and an in-memory
// database: "Update library" reads only what changed and removes what was
// deleted, "Rebuild from scratch" re-reads everything and keeps the user's data
// (playlists, favourites, play counts), and nothing is deleted when the walk
// could not see the library.

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/servers/local/local_indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/folder_images.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_db_writer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _server = 'srv';

void main() {
  late LocalMusicDatabase db;
  late Directory root;

  setUp(() async {
    db = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    root = await Directory.systemTemp.createTemp('flumael_index_');
  });

  tearDown(() async {
    await db.close();
    if (await root.exists()) await root.delete(recursive: true);
  });

  File file(String relative) => File(p.join(root.path, relative));

  Future<void> write(String relative, {int size = 64, DateTime? at}) async {
    final f = file(relative);
    await f.parent.create(recursive: true);
    // Not audio: tag reading fails and the file indexes by its name and
    // folders, which is all these tests need. No two are alike.
    final name = relative.codeUnits;
    await f.writeAsBytes([
      for (var i = 0; i < size; i++) name[i % name.length],
    ]);
    if (at != null) await f.setLastModified(at);
  }

  String idOf(String relative) =>
      IndexingDbWriter.makeId(_server + file(relative).path);

  Future<void> index({bool force = true, bool override = false}) async {
    final done = Completer<void>();
    final service = LocalIndexingService(
      db: db,
      serverId: _server,
      rootPath: root.path,
      onProgress: ({required scanned, required total, currentFile}) {},
      onDone: (_) {
        if (!done.isCompleted) done.complete();
      },
    );
    await service.startIndexing(force: force, override: override);
    await done.future.timeout(const Duration(seconds: 20));
  }

  Future<List<LocalTrack>> tracks() => (db.select(
    db.localTracks,
  )..where((t) => t.serverId.equals(_server))).get();

  Future<List<String>> albumNames() async => [
    for (final a
        in await (db.select(db.localAlbums)
              ..where((a) => a.serverId.equals(_server))
              ..orderBy([(a) => OrderingTerm.asc(a.name)]))
            .get())
      a.name,
  ];

  Future<void> tamperTitle(String relative) =>
      (db.update(db.localTracks)..where((t) => t.id.equals(idOf(relative))))
          .write(const LocalTracksCompanion(title: Value('TAMPERED')));

  final old = DateTime(2024, 1, 1, 12);

  test('the first run indexes every file, with albums and counts', () async {
    await write('Artist/One/01 - First.mp3', at: old);
    await write('Artist/One/02 - Second.mp3', at: old);
    await write('Other/Two/01 - Third.mp3', at: old);

    await index(force: false);

    final all = await tracks();
    expect(all, hasLength(3));
    expect({for (final t in all) t.title}, {'First', 'Second', 'Third'});
    expect(await albumNames(), ['One', 'Two']);
    final one = await (db.select(
      db.localAlbums,
    )..where((a) => a.name.equals('One'))).getSingle();
    expect(one.trackCount, 2);
  });

  test(
    'an update reads new and changed files only, and drops deleted ones',
    () async {
      await write('Artist/One/01 - First.mp3', at: old);
      await write('Artist/One/02 - Second.mp3', at: old);
      await write('Other/Two/01 - Third.mp3', at: old);
      await index(force: false);

      // Marks that show whether a row was re-read.
      await tamperTitle('Artist/One/01 - First.mp3');
      await tamperTitle('Artist/One/02 - Second.mp3');

      // Changed: new size and time. Deleted: the only track of "Two".
      // New: a file in a new album.
      await write('Artist/One/02 - Second.mp3', size: 128, at: DateTime(2025));
      await file('Other/Two/01 - Third.mp3').delete();
      await write('Artist/Three/01 - Fourth.mp3', at: old);

      await index();

      final byId = {for (final t in await tracks()) t.id: t};
      expect(byId.keys.toSet(), {
        idOf('Artist/One/01 - First.mp3'),
        idOf('Artist/One/02 - Second.mp3'),
        idOf('Artist/Three/01 - Fourth.mp3'),
      });
      // Unchanged: not read again.
      expect(byId[idOf('Artist/One/01 - First.mp3')]!.title, 'TAMPERED');
      // Changed: read again.
      final second = byId[idOf('Artist/One/02 - Second.mp3')]!;
      expect(second.title, 'Second');
      expect(second.fileSize, 128);
      // The album and artist left without tracks are gone.
      expect(await albumNames(), ['One', 'Three']);
      expect(
        [for (final a in await db.select(db.localArtists).get()) a.name],
        ['Artist'],
      );
    },
  );

  test('a rebuild re-reads everything and keeps playlists, favourites '
      'and play counts', () async {
    await write('Artist/One/01 - First.mp3', at: old);
    await write('Artist/One/02 - Second.mp3', at: old);
    await index(force: false);

    final first = idOf('Artist/One/01 - First.mp3');
    await tamperTitle('Artist/One/01 - First.mp3');
    await (db.update(db.localTracks)..where((t) => t.id.equals(first))).write(
      LocalTracksCompanion(
        playCount: const Value(7),
        lastPlayedAt: Value(DateTime(2025, 5, 5)),
      ),
    );
    await db
        .into(db.localPlaylists)
        .insert(
          LocalPlaylistsCompanion.insert(
            id: 'p',
            serverId: _server,
            name: 'P',
            nameKey: Value(nameKey('P')),
          ),
        );
    await db
        .into(db.localPlaylistTracks)
        .insert(
          LocalPlaylistTracksCompanion.insert(
            playlistId: 'p',
            trackId: first,
            serverId: _server,
          ),
        );
    await db
        .into(db.localFavorites)
        .insert(
          LocalFavoritesCompanion.insert(
            itemId: first,
            serverId: _server,
            itemType: 'song',
          ),
        );

    await index(override: true);

    final row = await (db.select(
      db.localTracks,
    )..where((t) => t.id.equals(first))).getSingle();
    expect(row.title, 'First', reason: 'every file is read again');
    expect(row.playCount, 7);
    expect(row.lastPlayedAt, DateTime(2025, 5, 5));
    expect(await db.select(db.localPlaylists).get(), hasLength(1));
    expect(await db.select(db.localPlaylistTracks).get(), hasLength(1));
    expect(await db.select(db.localFavorites).get(), hasLength(1));
  });

  test('a library folder that is gone deletes nothing', () async {
    await write('Artist/One/01 - First.mp3', at: old);
    await index(force: false);
    await root.delete(recursive: true);

    await index();

    expect(await tracks(), hasLength(1));
  });

  test('of a folder, the same image whatever order it is listed in', () {
    FolderImages images(List<String> names) {
      final all = FolderImages();
      for (final name in names) {
        all.offer('/a', name, '/a/$name');
      }
      return all;
    }

    const names = ['zz.png', 'Folder.JPG', 'back.jpg', 'cover.jpg', 'x.txt'];
    String? of(List<String> names) =>
        images(names).forFolder('/a', parentOf: p.posix.dirname).folder;
    expect(of(names), '/a/cover.jpg');
    expect(of(names.reversed.toList()), '/a/cover.jpg');
    expect(of(['b.jpg', 'a.png']), '/a/a.png');
    expect(of(['x.txt']), isNull);
    // What is not the front never stands for the album.
    expect(
      of(['back.jpg', 'Disc 1.png', 'booklet-02.jpg', 'artist.jpg']),
      isNull,
    );
    expect(of(['Backstreet.jpg']), '/a/Backstreet.jpg');
  });

  test('a batch writes album and artist rows once, and many tracks', () async {
    for (var i = 0; i < 30; i++) {
      await write('Artist/One/${i.toString().padLeft(2, '0')} - T$i.mp3');
    }
    await index(force: false);
    expect(await tracks(), hasLength(30));
    expect(await db.select(db.localAlbums).get(), hasLength(1));
    final album = await db.select(db.localAlbums).getSingle();
    expect(album.trackCount, 30);
  });

  group('IndexedFileState', () {
    test('compares whole seconds and any size change', () {
      final s = IndexedFileState(
        id: 'i',
        path: '/a.mp3',
        title: 'A',
        modifiedAt: DateTime.fromMillisecondsSinceEpoch(1000000000),
        size: 10,
      );
      expect(
        s.differsFrom(
          modifiedAt: DateTime.fromMillisecondsSinceEpoch(1000000999),
          size: 10,
        ),
        isFalse,
      );
      // Older counts too (a file restored from a backup).
      expect(
        s.differsFrom(
          modifiedAt: DateTime.fromMillisecondsSinceEpoch(999000000),
          size: 10,
        ),
        isTrue,
      );
      expect(
        s.differsFrom(
          modifiedAt: DateTime.fromMillisecondsSinceEpoch(1000000000),
          size: 11,
        ),
        isTrue,
      );
    });
  });

  test('a file that cannot be opened keeps what was read of it, and is read '
      'when it can be', () async {
    const path = 'Ann/Sea/01.mp3';
    final f = file(path);
    await f.parent.create(recursive: true);
    await File('test/fixtures/audio/id3v24.mp3').copy(f.path);
    void mode(String mode) => Process.runSync('chmod', [mode, f.path]);
    Future<bool> read({bool quiet = false, bool override = false}) async {
      var found = false;
      await LocalIndexingService(
        db: db,
        serverId: _server,
        rootPath: root.path,
        onProgress: ({required scanned, required total, currentFile}) {},
        onDone: (_) {},
        onFound: () => found = true,
      ).startIndexing(force: true, quiet: quiet, override: override);
      return found;
    }

    await read();
    final known = (await tracks()).single;
    expect(known.durationMs, isNotNull);

    mode('000');
    addTearDown(() => mode('644'));
    await read(override: true);
    final kept = (await tracks()).single;
    expect(kept.durationMs, known.durationMs);
    expect(kept.artistName, known.artistName);
    expect(kept.fileModifiedAt, isNull, reason: 'to be read again');
    expect(await read(quiet: true), isFalse, reason: 'it is no news');

    mode('644');
    await read(quiet: true);
    expect((await tracks()).single.fileModifiedAt, known.fileModifiedAt);
  }, skip: Platform.isWindows ? 'needs a file that will not open' : false);
}
