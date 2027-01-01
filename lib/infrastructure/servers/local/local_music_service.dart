import 'dart:io';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/servers/local/folder_bookmarks.dart';
import 'package:flumael/infrastructure/servers/local/local_indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_extractor.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/db_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_options.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/lyrics_sidecar.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/metadata_extractor.dart';
import 'package:flumael/infrastructure/storage/audio_access.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// MusicService implementation backed by a local folder (device storage).
/// Every server instance is fully isolated via [serverId].
class LocalMusicService extends DbMusicService {
  final String _serverName;
  final String _rootPath;

  LocalMusicService({
    required super.db,
    required super.serverId,
    required String serverName,
    required String rootPath,
    required super.indexingNotifier,
    super.indexingOptions,
  }) : _serverName = serverName,
       _rootPath = rootPath;

  @override
  Future<OriginalTrackFile> originalFile(String itemId) async =>
      LocalTrackFile(await trackFilePath(itemId));

  // ─── Factory ──────────────────────────────────────────────────────────────

  static Future<LocalMusicService> create({
    required LocalMusicDatabase db,
    required String serverId,
    required String serverName,
    required String rootPath,
    required LocalIndexingNotifier indexingNotifier,
    IndexingOptions indexingOptions = const IndexingOptions(),
  }) async {
    // On iOS and macOS the bookmark opens the folder, at every launch: one that
    // seems to be there cannot be read without it.
    final effectivePath =
        await FolderBookmarks.resolveBookmark(serverId) ?? rootPath;

    return LocalMusicService(
      db: db,
      serverId: serverId,
      serverName: serverName,
      rootPath: effectivePath,
      indexingNotifier: indexingNotifier,
      indexingOptions: indexingOptions,
    );
  }

  // ─── Indexing ─────────────────────────────────────────────────────────────

  /// Without the permission to read them, Android shows folders with no
  /// files in them: walking those would empty the library. It is asked for
  /// where the folder is chosen, never here.
  @override
  Future<void> startIndexing({
    bool force = false,
    bool override = false,
  }) async {
    if (!await AudioAccess.granted()) return;
    await super.startIndexing(force: force, override: override);
  }

  @override
  Future<void> lookForChanges() async {
    if (!await AudioAccess.granted()) return;
    await super.lookForChanges();
  }

  @override
  LocalIndexingService createIndexingService() => LocalIndexingService(
    db: db,
    serverId: serverId,
    rootPath: _rootPath,
    firstTime: firstTime,
    onProgress: onIndexingProgress,
    onFound: onIndexingFound,
    onDone: onIndexingDone,
  );

  /// Its files are on this device already.
  @override
  ServiceCapabilities get capabilities => DbMusicService.deviceCapabilities;

  // ─── Identity ─────────────────────────────────────────────────────────────

  @override
  String get name => _serverName;

  @override
  bool get isAuthenticated => Directory(_rootPath).existsSync();

  @override
  Future<void> connect({
    required String name,
    required String url,
    required String username,
    required String password,
  }) async {
    if (!Directory(url).existsSync()) {
      throw Exception('Path not found or not accessible: $url');
    }
    await startIndexing();
  }

  /// The bookmark stays: it goes with the server (`purgeServerData`).
  @override
  Future<void> logout() async => cancelIndexing();

  // ─── I/O: metadata extraction ─────────────────────────────────────────────

  @override
  Future<AudioMetadata> extractMetadata(LocalTrack track) =>
      MetadataExtractor.fromLocalFile(track.filePath);

  // ─── I/O: artwork ─────────────────────────────────────────────────────────

  @override
  Future<Uint8List?> readImage(String path) async {
    try {
      return await File(path).readAsBytes();
    } on FileSystemException {
      // Gone since the walk, or not to be read: there is another cover.
      return null;
    }
  }

  @override
  Future<Uint8List?> readEmbeddedArtwork(LocalTrack track) async {
    try {
      return await ArtworkExtractor.fromLocalFile(track.filePath);
    } on PathNotFoundException catch (_) {
      // File was deleted between indexing and now — confirmed-no-art for
      // this id (the row will be removed on the next reindex anyway).
      return null;
    } on FileSystemException catch (e) {
      // I/O error / permission denied / file-in-transit (sync, smb mount
      // glitch). Transient — don't poison the negative cache.
      throw ArtworkTransientException('local artwork extract I/O failure', e);
    } catch (e, s) {
      // Unknown failure mode (corrupted tag, decoder bug). Treat as
      // confirmed-no-art so we don't keep retrying a broken file every
      // render — reindex will pick up changes.
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'artwork',
        key: 'local-extract',
        context: 'extracting the cover of ${track.filePath}',
      );
      return null;
    }
  }

  // ─── I/O: URLs ────────────────────────────────────────────────────────────

  @override
  Future<String> getStreamUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
    String? playSessionId,
    String? streamKey,
  }) async {
    final track = await getTrackOrThrow(itemId);
    return Uri.file(track.filePath).toString();
  }

  @override
  Future<(String, String)> getDownloadUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
  }) async {
    final track = await getTrackOrThrow(itemId);
    return (track.filePath, track.container ?? track.codec ?? '');
  }

  /// The `.lrc` beside each track (see `lyrics_sidecar.dart`), with the
  /// session's memo of tracks that have none.
  late final LyricsSidecarLookup _sidecars = LyricsSidecarLookup(
    read: _readSidecar,
    candidates: _sidecarCandidates,
  );

  /// A sidecar's bytes: null when the file is not there, empty when it is
  /// too large to be lyrics.
  static Future<Uint8List?> _readSidecar(String path, int maxBytes) async {
    final file = File(path);
    try {
      if (await file.length() > maxBytes) return Uint8List(0);
      return await file.readAsBytes();
    } on PathNotFoundException {
      return null;
    }
  }

  /// `<basename>.lrc` when it is there (one `stat`); else the directory is
  /// listed once for the name in any case (`.LRC`, `.Lrc`) — cheap on a
  /// local disk, and a miss is remembered for the session.
  static Future<List<String>> _sidecarCandidates(String audioPath) async {
    final exact = '${lyricsSidecarStem(audioPath)}.lrc';
    if (await File(exact).exists()) return [exact];
    final want = p.basename(exact).toLowerCase();
    try {
      final found = <String>[];
      await for (final entry in File(audioPath).parent.list()) {
        if (entry is! Directory &&
            p.basename(entry.path).toLowerCase() == want) {
          found.add(entry.path);
        }
      }
      return found..sort();
    } on FileSystemException {
      return lyricsSidecarPaths(audioPath);
    }
  }

  @override
  Future<String?> getLyrics(String itemId) async {
    final track = await findTrack(itemId);
    if (track == null) return null;
    final filePath = track.filePath;

    return resolveLyrics(
      sidecar: () async {
        try {
          return await _sidecars.find(filePath);
        } on FileSystemException catch (e, s) {
          // There and unreadable (permissions): the tags still answer.
          ErrorReporter.reportOnce(
            e,
            s,
            source: 'metadata',
            key: 'lyrics-sidecar',
            context: 'reading the .lrc beside $filePath',
          );
          return null;
        }
      },
      // Lightweight — skips all non-lyrics metadata. A file gone since
      // indexing has no lyrics; the player reports that it cannot play it.
      embedded: () async {
        try {
          return await MetadataExtractor.lyricsFromLocalFile(filePath);
        } on FileSystemException {
          return null;
        }
      },
    );
  }
}
