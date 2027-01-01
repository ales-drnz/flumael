// A share whose network drops while its files are read: what was not read is not
// a file without tags, and the next run reads it.

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/infrastructure/servers/samba/samba_indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_db_writer.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/memory_database.dart';
import '../helpers/tagged_mp3.dart';

const _server = 'share';
const _dropped = Smb2Exception('gone', type: Smb2ErrorType.connection);

class _Share implements IndexedShare {
  /// Path → bytes, of a share of folders and files.
  final files = <String, Uint8List>{};
  final modified = <String, DateTime>{};
  final opened = <String>[];

  /// Paths whose reads fail, and after how many bytes.
  final drops = <String, int>{};
  Object error = _dropped;

  /// The name of a folder that is a link to the one it is in.
  String? loop;

  /// Folders that cannot be listed.
  final refused = <String>{};

  @override
  Future<List<Smb2DirEntry>> list(String at, Smb2CancelToken cancel) async {
    final path = _real(at);
    if (refused.contains(path)) {
      throw const Smb2Exception('no', type: Smb2ErrorType.accessDenied);
    }
    final prefix = path.isEmpty ? '' : '$path/';
    final names = <String, bool>{
      for (final f in files.keys)
        if (f.startsWith(prefix))
          f.substring(prefix.length).split('/').first: f
              .substring(prefix.length)
              .contains('/'),
    };
    if (loop case final name? when path.isNotEmpty) names[name] = true;
    return [
      for (final MapEntry(key: name, value: folder) in names.entries)
        Smb2DirEntry(
          name: name,
          stat: Smb2Stat(
            type: folder ? Smb2FileType.directory : Smb2FileType.file,
            size: folder ? 0 : files['$prefix$name']!.length,
            modified: modified['$prefix$name'] ?? DateTime.utc(2024),
            created: DateTime.utc(2024),
            accessed: DateTime.utc(2024),
            changed: DateTime.utc(2024),
          ),
        ),
    ];
  }

  String _real(String path) =>
      path.split('/').where((part) => part != loop).join('/');

  @override
  Future<T> open<T>(
    String at,
    Future<T> Function(int size, ShareRead read) body, {
    int? knownSize,
    required Smb2CancelToken cancel,
  }) {
    final path = _real(at);
    opened.add(path);
    final bytes = files[path]!;
    return body(bytes.length, (offset, length) async {
      if (drops[path] case final after? when offset + length > after) {
        throw error;
      }
      return bytes.sublist(offset, min(offset + length, bytes.length));
    });
  }

  @override
  Future<void> close() async {}
}

void main() {
  late LocalMusicDatabase db;
  late _Share share;
  final song = File('test/fixtures/audio/moov_at_end.m4a').readAsBytesSync();
  final tagged = File('test/fixtures/audio/id3v24.mp3').readAsBytesSync();

  setUp(() {
    db = memoryDatabase();
    share = _Share();
  });

  Future<IndexingOutcome?> index({
    bool rebuild = false,
    bool quiet = false,
    void Function()? onFound,
    Future<IndexedShare> Function()? connect,
  }) async {
    IndexingOutcome? outcome;
    share.opened.clear();
    await SambaIndexingService(
      db: db,
      serverId: _server,
      host: 'nas',
      share: 'music',
      username: '',
      password: '',
      onProgress: ({required scanned, required total, currentFile}) {},
      onDone: (o) => outcome = o,
      onFound: onFound,
      connect: connect ?? () async => share,
    ).startIndexing(force: true, override: rebuild, quiet: quiet);
    return outcome;
  }

  Future<LocalTrack> track(String path) =>
      (db.select(
            db.localTracks,
          )..where((t) => t.id.equals(IndexingDbWriter.makeId(_server + path))))
          .getSingle();

  for (final (what, path, bytes, after) in [
    ('at the first read', 'Ann/Sea/01-undertow.mp3', tagged, 0),
    ('half way through the tags', 'Ann/Sea/01-undertow.m4a', song, 100),
  ]) {
    test('dropped $what, a file is read by the next run', () async {
      share.files[path] = bytes;
      share.drops[path] = after;
      await index();
      expect((await track(path)).durationMs, isNull);

      share.drops.clear();
      await index();
      expect(share.opened, [path]);
      expect((await track(path)).durationMs, isNotNull);

      // And then left alone.
      await index();
      expect(share.opened, isEmpty);
    });
  }

  test('what was known of a file survives a run that cannot read it', () async {
    const path = 'Ann/Sea/01.mp3';
    share.files[path] = tagged;
    await index();
    final known = await track(path);
    expect(known.durationMs, isNotNull);

    share.drops[path] = 0;
    await index(rebuild: true);
    expect((await track(path)).title, known.title);
    expect((await track(path)).artistName, known.artistName);

    share.drops.clear();
    await index();
    expect(share.opened, [path]);
    expect((await track(path)).fileModifiedAt, known.fileModifiedAt);
  });

  test('nor is it lost to a refusal, which is asked again with nobody '
      'told', () async {
    const path = 'Ann/Sea/01.m4a';
    // Its tags stand past the head of the file, which is read first.
    final ftyp = ByteData.sublistView(song).getUint32(0);
    final free = Uint8List(20000)
      ..buffer.asByteData().setUint32(0, 20000)
      ..setAll(4, 'free'.codeUnits);
    share.files[path] = Uint8List.fromList([
      ...song.take(ftyp),
      ...free,
      ...song.skip(ftyp),
    ]);
    await index();
    final known = await track(path);
    expect(known.durationMs, isNotNull);

    share.error = const Smb2Exception('no', type: Smb2ErrorType.accessDenied);
    for (final after in [0, 16384]) {
      share.drops[path] = after;
      await index(rebuild: true);
      expect((await track(path)).durationMs, known.durationMs);
    }
    var found = false;
    final outcome = await index(quiet: true, onFound: () => found = true);
    expect(share.opened, [path]);
    expect(found, isFalse);
    expect(outcome!.changed, isFalse);

    share.drops.clear();
    await index();
    expect((await track(path)).fileModifiedAt, known.fileModifiedAt);
  });

  test('a folder that leads back to itself comes to an end', () async {
    share
      ..files['Ann/01.mp3'] = tagged
      ..loop = 'back';
    final outcome = await index();
    expect(outcome, isNotNull);
    expect(share.opened.length, lessThan(30));
  });

  test('tags that cannot be understood are not asked for again', () async {
    share.files['Ann/Sea/01.mp3'] = Uint8List.fromList(List.filled(64, 7));
    await index();
    await index();
    expect(share.opened, isEmpty);
  });

  test(
    'a quiet run of an unchanged share opens no file and is not seen',
    () async {
      share.files['Ann/Sea/01.mp3'] = tagged;
      await index();
      var found = false;
      var outcome = await index(quiet: true, onFound: () => found = true);
      expect(share.opened, isEmpty);
      expect(found, isFalse);
      expect(outcome!.changed, isFalse);

      share.files['Ann/Sky/01.mp3'] = tagged;
      outcome = await index(quiet: true, onFound: () => found = true);
      expect(share.opened, ['Ann/Sky/01.mp3']);
      expect(found, isTrue);
      expect(outcome!.read, 1);
    },
  );

  test('an image added to a folder is found without opening a song', () async {
    share.files['Ann/Sea/01.mp3'] = tagged;
    await index();
    final song = await track('Ann/Sea/01.mp3');
    expect(song.folderImagePath, isNull);

    share.files['Ann/Sea/cover.jpg'] = Uint8List(10);
    final outcome = await index(quiet: true);
    expect(share.opened, isEmpty);
    expect(outcome!.covers, {song.albumId, song.artistId});
    expect(
      (await track('Ann/Sea/01.mp3')).folderImagePath,
      'Ann/Sea/cover.jpg',
    );

    // Taken away again.
    share.files.remove('Ann/Sea/cover.jpg');
    expect((await index(quiet: true))!.covers, isNotEmpty);
    expect((await track('Ann/Sea/01.mp3')).folderImagePath, isNull);
  });

  test('a share that is away changes nothing, and says so', () async {
    share.files['Ann/Sea/01.mp3'] = tagged;
    await index();
    final outcome = await index(
      quiet: true,
      connect: () async => throw _dropped,
    );
    expect(outcome!.failed, isTrue);
    expect(await db.select(db.localTracks).get(), hasLength(1));
  });

  test('a share that goes away while it is read is left at once', () async {
    share.files['a/known.mp3'] = tagged;
    await index();
    final known = await track('a/known.mp3');
    for (var i = 10; i < 60; i++) {
      share.files['b/$i.mp3'] = Uint8List.fromList(
        taggedMp3(title: 'Song $i', body: i),
      );
      if (i >= 30) share.drops['b/$i.mp3'] = 0;
    }
    final outcome = await index();
    expect(outcome!.failed, isTrue);
    expect(share.opened.length, lessThan(35));
    final rows = await db.select(db.localTracks).get();
    expect(rows, contains(known));
    expect(rows, hasLength(21), reason: 'what was read, and no bare names');
    expect(rows.where((t) => t.title.startsWith('Song')), hasLength(20));

    share.drops.clear();
    expect((await index())!.failed, isFalse);
    expect(await db.select(db.localTracks).get(), hasLength(51));
  });

  test(
    'a song put in another folder is known by one read of its head',
    () async {
      share.files['Ann/Sea/01.mp3'] = tagged;
      await index();
      final id = (await db.select(db.localTracks).getSingle()).id;

      share.files
        ..clear()
        ..['Ann/Sky/CD1/01.mp3'] = tagged
        ..[r'$RECYCLE.BIN/x.mp3'] = song;
      final outcome = await index();
      expect(share.opened, ['Ann/Sky/CD1/01.mp3']);
      expect(outcome!.removed, 0);
      final moved = await db.select(db.localTracks).getSingle();
      expect((moved.id, moved.filePath), (id, 'Ann/Sky/CD1/01.mp3'));
    },
  );

  test('a folder that is refused keeps its songs, and the rest is '
      'cleaned', () async {
    share.files
      ..['Ann/Sea/01.mp3'] = tagged
      ..['Bob/Sun/01.m4a'] = song;
    await index();
    share.files.remove('Bob/Sun/01.m4a');
    share.files['Bob/Sky/01.mp3'] = Uint8List.fromList(List.filled(64, 7));
    share.refused.add('Ann/Sea');
    final outcome = await index();
    expect(outcome!.removed, 1);
    expect(
      (await db.select(db.localTracks).get()).map((t) => t.filePath),
      unorderedEquals(['Ann/Sea/01.mp3', 'Bob/Sky/01.mp3']),
    );
  });
}
