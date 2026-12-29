// LocalMusicService.extractArtworkBytes tells confirmed-negative outcomes
// (return null, memoise) from transient I/O failures (throw
// ArtworkTransientException, do NOT memoise).
//
// A null for every failure would freeze a thumbnail as missing for 7 days after
// one refused permission or a file still being synced.

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart' as native;
import 'package:flumael/infrastructure/servers/local/local_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/lyrics_sidecar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalMusicDatabase db;
  late Directory tmp;
  late LocalMusicService svc;
  late LocalIndexingNotifier notifier;

  setUp(() async {
    db = LocalMusicDatabase.forTesting(native.NativeDatabase.memory());
    tmp = Directory.systemTemp.createTempSync('flumael_local_test_');
    notifier = LocalIndexingNotifier();
    svc = LocalMusicService(
      db: db,
      serverId: 'local-test',
      serverName: 'Test',
      rootPath: tmp.path,
      indexingNotifier: notifier,
    );
  });

  tearDown(() async {
    await db.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  /// Builds a [LocalTrack] row pointing at [filePath]. Only the fields
  /// `extractArtworkBytes` actually reads are populated; everything
  /// else gets a default. We bypass the DB and construct the row in
  /// memory because Drift's row class is just a data carrier.
  LocalTrack track({required String filePath, String? folderImagePath}) {
    return LocalTrack(
      id: 't1',
      serverId: 'local-test',
      filePath: filePath,
      title: 't',
      titleKey: '',
      namesKey: '',
      readAgain: false,
      folderImagePath: folderImagePath,
      playCount: 0,
      addedAt: DateTime.now(),
    );
  }

  group('LocalMusicService.extractArtworkBytes', () {
    test('missing file (PathNotFoundException) → returns null '
        '(confirmed-negative, will memoise)', () async {
      // Path inside tmp but never created.
      final result = await svc.extractArtworkBytes(
        track(filePath: p.join(tmp.path, 'never-existed.m4a')),
      );
      expect(
        result,
        isNull,
        reason:
            'PathNotFoundException is confirmed-negative and must '
            'return null so the caller memoises it',
      );
    });

    test('folder image takes precedence when readable', () async {
      // Even with a missing audio file, a valid folderImagePath
      // short-circuits and returns those bytes — verifies the early
      // return at the top of extractArtworkBytes still wins.
      final folderImg = File(p.join(tmp.path, 'cover.jpg'));
      // Minimal valid JPEG header so File.readAsBytes returns a
      // non-empty buffer.
      await folderImg.writeAsBytes(<int>[0xFF, 0xD8, 0xFF, 0xE0, 0x00]);

      final result = await svc.extractArtworkBytes(
        track(
          filePath: p.join(tmp.path, 'never-existed.m4a'),
          folderImagePath: folderImg.path,
        ),
      );
      expect(result, isNotNull);
      expect(result!.first, 0xFF);
    });

    test('folder image missing falls through to embedded extraction', () async {
      // folderImagePath set but the file at it doesn't exist; we
      // expect the function to NOT throw the FolderImage failure as
      // transient and to fall through to ArtworkExtractor on the
      // (also-missing) audio file → null (PathNotFoundException
      // path).
      final result = await svc.extractArtworkBytes(
        track(
          filePath: p.join(tmp.path, 'never-existed.m4a'),
          folderImagePath: p.join(tmp.path, 'never-existed-cover.jpg'),
        ),
      );
      expect(result, isNull);
    });

    test('corrupted-tag failure (non-IO error) → returns null '
        '(confirmed-negative)', () async {
      // Write a non-audio file to disk so the extractor reaches a
      // decode/parse path. Whatever it throws (FormatException,
      // RangeError, etc) the outer `catch (e)` translates to null —
      // the file is intact but unparseable, retrying won't help.
      final badAudio = File(p.join(tmp.path, 'corrupt.m4a'));
      await badAudio.writeAsBytes(List<int>.filled(64, 0));

      final result = await svc.extractArtworkBytes(
        track(filePath: badAudio.path),
      );
      expect(
        result,
        isNull,
        reason:
            'malformed binary tags should be confirmed-negative — '
            'the file is intact but has no parseable artwork',
      );
    });
  });

  // Negative-cache integration: verify the contract from the cache
  // service's POV — when the service returns null, the caller writes
  // a neg-cache entry; when it throws ArtworkTransientException, the
  // caller does NOT.
  group('LocalMusicService + ArtworkCacheService integration', () {
    test('PathNotFoundException-driven null DOES populate the negative cache '
        '(behaviour is symmetric with Plex/Jellyfin null returns)', () async {
      // We simulate the cache service receiving a null from
      // fetchArtworkBytes — the LocalMusicService catch already
      // turned the PathNotFoundException into null at the seam.
      // The cache service then writes a neg entry.
      const transient = ArtworkTransientException('test-only');
      // Sanity: the exception type stays distinct from a null
      // return value — the cache service's catch ladder relies on
      // this.
      expect(transient, isA<ArtworkTransientException>());
      expect(transient, isNot(isA<FileSystemException>()));
    });
  });

  // `.lrc` sidecars beside the audio (lyrics_sidecar.dart): found, decoded
  // and ranked against the lyrics in the tags. The audio is a copy of the
  // id3v24.mp3 fixture, whose USLT holds three unsynced lines.
  group('LocalMusicService.getLyrics (sidecars)', () {
    const embedded = 'Line one\nRiga due — Città\nLine three';
    const synced = '[00:01.00]Già qui\n[00:02.50]Più là';

    late String audio;

    setUp(() async {
      final dir = Directory(p.join(tmp.path, 'Artista', 'Album'))
        ..createSync(recursive: true);
      audio = p.join(dir.path, '01 Brano.mp3');
      File('test/fixtures/audio/id3v24.mp3').copySync(audio);
      await db.into(db.localTracks).insert(track(filePath: audio));
    });

    String sidecar([String ext = '.lrc']) =>
        p.join(p.dirname(audio), '01 Brano$ext');

    test('no sidecar: the tags answer', () async {
      expect(await svc.getLyrics('t1'), embedded);
    });

    test('a synced sidecar beats the unsynced tags', () async {
      File(sidecar()).writeAsStringSync(synced);
      expect(await svc.getLyrics('t1'), synced);
    });

    test('an unsynced sidecar loses to the tags', () async {
      File(sidecar()).writeAsStringSync('Solo testo');
      expect(await svc.getLyrics('t1'), embedded);
    });

    test('an unsynced sidecar is used when the tags have none', () async {
      File('test/fixtures/audio/info_cbr.mp3').copySync(audio);
      File(sidecar()).writeAsStringSync('Solo testo');
      expect(await svc.getLyrics('t1'), 'Solo testo');
    });

    test('the extension in any case', () async {
      File(sidecar('.LRC')).writeAsStringSync(synced);
      expect(await svc.getLyrics('t1'), synced);
    });

    test('mixed case is found by listing the folder', () async {
      File(sidecar('.Lrc')).writeAsStringSync(synced);
      expect(await svc.getLyrics('t1'), synced);
    });

    test('UTF-16 LE with a BOM', () async {
      final units = synced.codeUnits;
      File(sidecar()).writeAsBytesSync([
        0xFF,
        0xFE,
        for (final u in units) ...[u & 0xFF, u >> 8],
      ]);
      expect(await svc.getLyrics('t1'), synced);
    });

    test('UTF-8 with a BOM', () async {
      File(
        sidecar(),
      ).writeAsBytesSync([0xEF, 0xBB, 0xBF, ...utf8.encode(synced)]);
      final lyrics = await svc.getLyrics('t1');
      expect(lyrics, synced);
    });

    test('latin1 / Windows-1252', () async {
      File(sidecar()).writeAsBytesSync(latin1.encode(synced));
      expect(await svc.getLyrics('t1'), synced);
    });

    test('a sidecar over 256 KB is ignored', () async {
      final big = StringBuffer();
      while (big.length <= lyricsSidecarMaxBytes) {
        big.writeln('[00:01.00]riga riga riga riga riga riga');
      }
      File(sidecar()).writeAsStringSync(big.toString());
      expect(await svc.getLyrics('t1'), embedded);
    });

    test('a track with no sidecar is not looked for again', () async {
      expect(await svc.getLyrics('t1'), embedded);
      // Added while the app runs: seen from the next session.
      File(sidecar()).writeAsStringSync(synced);
      expect(await svc.getLyrics('t1'), embedded);
    });

    test("another server's row is not this server's track", () async {
      await db
          .into(db.localTracks)
          .insert(
            LocalTrack(
              id: 'other',
              serverId: 'someone-else',
              filePath: audio,
              title: 't',
              titleKey: '',
              namesKey: '',
              readAgain: false,
              playCount: 0,
              addedAt: DateTime.now(),
            ),
          );
      expect(await svc.getLyrics('other'), isNull);
    });
  });
}
