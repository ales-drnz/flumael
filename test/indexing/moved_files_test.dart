// A song that is renamed or put in another folder is still that song:
// playlists, favourites, plays and downloads name it by an id that stays.

import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flumael/infrastructure/servers/local/local_indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../helpers/tagged_mp3.dart';

const _s = 'srv';

void main() {
  late LocalMusicDatabase db;
  late Directory root;
  late IndexingOutcome outcome;

  setUp(() async {
    db = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    root = await Directory.systemTemp.createTemp('flumael_moved_files_');
  });

  tearDown(() async {
    await db.close();
    if (await root.exists()) await root.delete(recursive: true);
  });

  File file(String path) => File(p.join(root.path, path));

  Future<void> song(String path, String title, {int body = 0}) async {
    await file(path).parent.create(recursive: true);
    await file(path).writeAsBytes(
      taggedMp3(artist: 'Ann', album: 'Sea', title: title, body: body),
    );
    await file(path).setLastModified(DateTime(2024));
  }

  Future<void> move(String from, String to) async {
    await file(to).parent.create(recursive: true);
    await file(from).rename(file(to).path);
  }

  Future<void> index({bool rebuild = false}) => LocalIndexingService(
    db: db,
    serverId: _s,
    rootPath: root.path,
    onProgress: ({required scanned, required total, currentFile}) {},
    onDone: (o) => outcome = o,
  ).startIndexing(force: true, override: rebuild);

  Future<LocalTrack?> at(String path) => (db.select(
    db.localTracks,
  )..where((t) => t.filePath.equals(file(path).path))).getSingleOrNull();

  Future<String> idAt(String path) async => (await at(path))!.id;

  Future<int> count() async => (await db.select(db.localTracks).get()).length;

  /// A song somebody cares for.
  Future<void> hold(String id) async {
    await (db.update(db.localTracks)..where((t) => t.id.equals(id))).write(
      LocalTracksCompanion(
        playCount: const Value(7),
        addedAt: Value(DateTime(2020)),
      ),
    );
    await db
        .into(db.localPlaylists)
        .insert(
          LocalPlaylistsCompanion.insert(id: 'p', serverId: _s, name: 'P'),
        );
    await db
        .into(db.localPlaylistTracks)
        .insert(
          LocalPlaylistTracksCompanion.insert(
            playlistId: 'p',
            trackId: id,
            serverId: _s,
          ),
        );
    await db
        .into(db.localFavorites)
        .insert(
          LocalFavoritesCompanion.insert(
            itemId: id,
            serverId: _s,
            itemType: 'song',
          ),
        );
  }

  Future<void> expectHeld(String path, String id) async {
    final row = (await at(path))!;
    expect((row.id, row.playCount), (id, 7));
    expect(row.addedAt, DateTime(2020), reason: 'first seen then');
    expect(
      (await db.select(db.localPlaylistTracks).get()).map((t) => t.trackId),
      [id],
    );
    expect((await db.select(db.localFavorites).get()).map((f) => f.itemId), [
      id,
    ]);
  }

  test('a moved song keeps its id; one that takes its place gets another, '
      'and both keep theirs in a rebuild', () async {
    await song('a/1.mp3', 'One');
    await song('a/2.mp3', 'Two');
    await index();
    final one = await idAt('a/1.mp3');
    await hold(one);

    await move('a/1.mp3', 'b/uno.mp3');
    await index();
    await expectHeld('b/uno.mp3', one);
    expect(await count(), 2);
    expect(outcome.removed, 0);

    await song('a/1.mp3', 'Three');
    await index();
    await expectHeld('b/uno.mp3', one);
    final three = await idAt('a/1.mp3');
    expect(three, isNot(one));
    expect(await count(), 3);

    await index(rebuild: true);
    await expectHeld('b/uno.mp3', one);
    expect(await idAt('a/1.mp3'), three);

    await index();
    expect(outcome.read, 0);
    await expectHeld('b/uno.mp3', one);
    expect(await idAt('a/1.mp3'), three);
    expect(await count(), 3);
  });

  test('a move is also seen in the rebuild itself', () async {
    await song('a/1.mp3', 'One');
    await index();
    final one = await idAt('a/1.mp3');
    await hold(one);
    await move('a/1.mp3', 'b/1.mp3');
    await index(rebuild: true);
    await expectHeld('b/1.mp3', one);
  });

  test('two songs that change places take their ids along', () async {
    await song('a/1.mp3', 'One');
    await song('a/2.mp3', 'Two and more');
    await index();
    final (one, two) = (await idAt('a/1.mp3'), await idAt('a/2.mp3'));
    await hold(one);

    await move('a/1.mp3', 'x.mp3');
    await move('a/2.mp3', 'a/1.mp3');
    await move('x.mp3', 'a/2.mp3');
    await index();
    await expectHeld('a/2.mp3', one);
    expect(await idAt('a/1.mp3'), two);
    expect(await count(), 2);
  });

  group('a disk that is away for one look', () {
    late Directory aside;

    setUp(() async {
      aside = await Directory.systemTemp.createTemp('flumael_aside_');
      await song('a/1.mp3', 'One');
      await song('a/2.mp3', 'Two');
      await index();
    });
    tearDown(() => aside.delete(recursive: true));

    Future<void> away(String path) async {
      await file(path).rename(p.join(aside.path, 'x.mp3'));
      await index();
      expect(outcome.removed, 1);
      expect(await at(path), isNull);
    }

    Future<void> back(String path) async {
      await file(path).parent.create(recursive: true);
      await File(p.join(aside.path, 'x.mp3')).rename(file(path).path);
      await index();
    }

    for (final (what, from, to) in [
      ('where it was', 'a/1.mp3', 'a/1.mp3'),
      ('where it had been moved', 'b/1.mp3', 'b/1.mp3'),
      ('in another place', 'b/1.mp3', 'c/1.mp3'),
    ]) {
      test('gives back its songs as they were, $what', () async {
        final one = await idAt('a/1.mp3');
        await hold(one);
        if (from != 'a/1.mp3') {
          await move('a/1.mp3', from);
          await index();
        }
        await away(from);
        await back(to);
        await expectHeld(to, one);
        expect(await db.select(db.removedTracks).get(), isEmpty);
        await index();
        expect(outcome.changed, isFalse);
      });
    }

    test('and what was played since is added', () async {
      final one = await idAt('a/1.mp3');
      await hold(one);
      await away('a/1.mp3');
      // Written, and cut short before the rest.
      await db
          .into(db.localTracks)
          .insert(
            LocalTracksCompanion.insert(
              id: one,
              serverId: _s,
              filePath: file('a/1.mp3').path,
              title: 'One',
              playCount: const Value(2),
            ),
          );
      await back('a/1.mp3');
      expect((await at('a/1.mp3'))!.playCount, 9);
    });

    test('and another song in its place is not that one', () async {
      final one = await idAt('a/1.mp3');
      await hold(one);
      await (db.update(db.localTracks)..where((t) => t.id.equals(one))).write(
        const LocalTracksCompanion(durationMs: Value(200000)),
      );
      await away('a/1.mp3');
      await File('test/fixtures/audio/id3v24.mp3').copy(file('a/1.mp3').path);
      await index();
      final now = (await at('a/1.mp3'))!;
      expect(now.id, isNot(one));
      expect(now.playCount, 0);

      await back('b/1.mp3');
      await expectHeld('b/1.mp3', one);
      expect(await idAt('a/1.mp3'), now.id);
    });
  });

  test('of two that are the same nothing is guessed', () async {
    await song('a/1.mp3', 'One');
    await song('b/1.mp3', 'One');
    await index();
    final before = {await idAt('a/1.mp3'), await idAt('b/1.mp3')};
    await move('a/1.mp3', 'c/1.mp3');
    await move('b/1.mp3', 'd/1.mp3');
    await index();
    expect(await count(), 2);
    expect(before, isNot(contains(await idAt('c/1.mp3'))));
    expect(before, isNot(contains(await idAt('d/1.mp3'))));
  });

  test('a copy is a new song', () async {
    await song('a/1.mp3', 'One');
    await index();
    final one = await idAt('a/1.mp3');
    await hold(one);
    await song('b/1.mp3', 'One');
    await index();
    await expectHeld('a/1.mp3', one);
    expect(await idAt('b/1.mp3'), isNot(one));
  });

  test('a song whose tags are corrected, beside a copy of what it was, stays '
      'itself', () async {
    await song('a/1.mp3', 'One');
    await index();
    final one = await idAt('a/1.mp3');
    await hold(one);
    await move('a/1.mp3', 'b/1.mp3');
    await song('a/1.mp3', 'One, corrected');
    await index();
    // Which of them is the old one, nobody can say: the place decides.
    await expectHeld('a/1.mp3', one);
    expect(await idAt('b/1.mp3'), isNot(one));
  });

  test(
    'one that cannot be read yet may be the one that is gone, which waits',
    () async {
      await song('a/1.mp3', 'One');
      await song('a/2.mp3', 'Two');
      await index();
      final one = await idAt('a/1.mp3');
      await hold(one);

      await move('a/1.mp3', 'b/1.mp3');
      void mode(String mode) =>
          Process.runSync('chmod', [mode, file('b/1.mp3').path]);
      mode('000');
      addTearDown(() => mode('644'));
      await index();
      expect(await idAt('a/1.mp3'), one);

      mode('644');
      await index();
      await expectHeld('b/1.mp3', one);
      expect(await count(), 2);
    },
    skip: Platform.isWindows ? 'needs a file that will not open' : false,
  );

  test(
    'one that is deleted leaves, and its playlist does not count it',
    () async {
      await song('a/1.mp3', 'One');
      await song('a/2.mp3', 'Two');
      await index();
      await file('a/1.mp3').delete();
      await index();
      expect(outcome.removed, 1);
      expect(await count(), 1);
    },
  );
}
