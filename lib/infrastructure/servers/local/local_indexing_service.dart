import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flumael/infrastructure/domain/m3u.dart';
import 'package:flumael/infrastructure/servers/local/local_indexing_isolate.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/folder_images.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_db_writer.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_run.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/metadata_extractor.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:path/path.dart' as p;

/// A file the discovery isolate found, with what it read off `stat`.
class _Found {
  final String path;
  final DateTime? modified;
  final int? size;

  const _Found(this.path, this.modified, this.size);
}

class LocalIndexingService implements IndexingService {
  final LocalMusicDatabase _db;
  final String _serverId;
  final String _rootPath;
  final IndexingProgressThrottle _onProgress;
  final IndexingDoneCallback _onDone;
  final IndexingFoundCallback? _onFound;
  final bool? _firstTime;

  Isolate? _isolate;
  ReceivePort? _receivePort;
  bool _cancelled = false;
  bool _running = false;

  /// The images the walk found.
  FolderImages _images = FolderImages();

  LocalIndexingService({
    required LocalMusicDatabase db,
    required String serverId,
    required String rootPath,
    required IndexingProgressCallback onProgress,
    required IndexingDoneCallback onDone,
    IndexingFoundCallback? onFound,
    bool? firstTime,
  }) : _db = db,
       _serverId = serverId,
       _rootPath = rootPath,
       _onProgress = IndexingProgressThrottle(onProgress),
       _onDone = onDone,
       _onFound = onFound,
       _firstTime = firstTime;

  @override
  bool get isRunning => _running;

  /// Starts indexing. If [force] is false, skips when tracks already exist
  /// in the DB. Otherwise reads new and changed files and removes the
  /// tracks of deleted ones; [override] re-reads every file. See
  /// [IndexingRun] for what is kept.
  @override
  Future<void> startIndexing({
    bool force = false,
    bool override = false,
    bool quiet = false,
  }) async {
    if (_running) return;

    if (!force) {
      final existing =
          await (_db.select(_db.localTracks)
                ..where((t) => t.serverId.equals(_serverId))
                ..limit(1))
              .getSingleOrNull();
      if (existing != null) return;
    }

    _running = true;
    _cancelled = false;
    _images = FolderImages();

    final run = IndexingRun(
      db: _db,
      serverId: _serverId,
      reReadAll: override,
      source: 'local-indexing',
      firstTime: _firstTime,
    );
    final IndexingOutcome outcome;
    try {
      outcome = await _index(run, quiet: quiet);
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'local-indexing', context: 'indexing');
      _running = false;
      if (!_cancelled) _onDone(const IndexingOutcome(failed: true));
      return;
    }
    _running = false;
    if (!_cancelled) _onDone(outcome);
  }

  Future<IndexingOutcome> _index(IndexingRun run, {required bool quiet}) async {
    await run.start();
    if (_cancelled) return const IndexingOutcome();
    final walk = await _walk(run, quiet: quiet);
    if (walk == null) return const IndexingOutcome(failed: true);
    if (quiet && run.hasNews) _onFound?.call();
    if (!_cancelled) run.walked(unlisted: walk.unlisted);
    await _readAll(run, walk.toRead);
    if (!_cancelled) {
      await run.readPlaylists((path) => File(path).readAsBytes());
    }
    // A cancelled run still writes and counts what it read; it only skips
    // the deletions (its picture of the library is partial).
    return run.finish(
      complete: !_cancelled,
      follow: !_cancelled,
      imagesOf: _imagesOf,
    );
  }

  /// Lists the library in an isolate; null when it could not be, or when the
  /// run was cancelled, which closes the port.
  Future<({List<_Found> toRead, Set<String> unlisted})?> _walk(
    IndexingRun run, {
    required bool quiet,
  }) async {
    final port = ReceivePort();
    _receivePort = port;
    try {
      _isolate = await Isolate.spawn(
        localDiscoveryEntry,
        LocalDiscoveryInput(_rootPath, port.sendPort),
        onExit: port.sendPort,
        debugName: 'LocalDiscovery[$_serverId]',
      );
      // Cancelled while it started: nobody else would stop it.
      if (_cancelled) return null;

      final toRead = <_Found>[];
      var found = 0;
      await for (final message in port) {
        // It ended without a word.
        if (message == null) return null;
        final msg = message as Map<String, dynamic>;
        switch (msg['type'] as String) {
          case 'files':
            found += _takeFiles(run, msg, toRead);
            _onProgress(scanned: 0, total: found);
          case 'done':
            _images = FolderImages.of(
              albums: Map<String, String>.from(msg['albums'] as Map),
              artists: Map<String, String>.from(msg['artists'] as Map),
            );
            return (
              toRead: toRead,
              unlisted: Set<String>.from(msg['unlisted'] as List),
            );
          case 'error':
            // A drive that is not there is news only to who asked.
            if (!quiet) {
              ErrorReporter.report(
                msg['message'] as String,
                null,
                source: 'local-indexing',
                context: 'walking $_rootPath',
              );
            }
            return null;
        }
      }
      return null;
    } finally {
      _isolate?.kill(priority: Isolate.immediate);
      _isolate = null;
      port.close();
      _receivePort = null;
    }
  }

  /// How many of them are songs.
  int _takeFiles(
    IndexingRun run,
    Map<String, dynamic> message,
    List<_Found> toRead,
  ) {
    var songs = 0;
    final found = List<String>.from(message['paths'] as List);
    final modified = List<int>.from(message['modified'] as List);
    final sizes = List<int>.from(message['sizes'] as List);
    for (var i = 0; i < found.length; i++) {
      final file = _Found(
        found[i],
        modified[i] < 0
            ? null
            : DateTime.fromMillisecondsSinceEpoch(modified[i]),
        sizes[i] < 0 ? null : sizes[i],
      );
      if (M3u.extensions.contains(p.extension(file.path).toLowerCase())) {
        run.playlists.offer(
          file.path,
          modifiedAt: file.modified,
          size: file.size,
        );
        continue;
      }
      songs++;
      if (run.needsRead(
        file.path,
        modifiedAt: file.modified,
        size: file.size,
      )) {
        toRead.add(file);
      }
    }
    return songs;
  }

  Future<void> _readAll(IndexingRun run, List<_Found> files) async {
    final total = files.length;
    var processed = 0;
    _onProgress(scanned: 0, total: total, force: true);
    // 10 files read concurrently; the writes go out in batches.
    for (var i = 0; i < files.length; i += 10) {
      if (_cancelled) break;
      final batch = files.sublist(i, (i + 10).clamp(0, files.length));
      final read = await Future.wait(batch.map((f) => _readFile(run, f)));
      for (final track in read) {
        if (track != null) run.add(track);
      }
      try {
        await run.writer.flushIfFull();
      } catch (e, s) {
        run.errors.add(e, s, 'writing a batch');
      }
      processed += batch.length;
      _onProgress(
        scanned: processed,
        total: total,
        currentFile: p.basename(batch.last.path),
      );
    }
  }

  TrackImages _imagesOf(String filePath) =>
      _images.forFolder(p.dirname(filePath), parentOf: p.dirname);

  /// The folders [filePath] is in, from the library's down.
  List<String> _foldersOf(String filePath) => [
    for (final folder in p.split(
      p.relative(p.dirname(filePath), from: _rootPath),
    ))
      if (folder != '.') folder,
  ];

  Future<IndexedTrack?> _readFile(IndexingRun run, _Found file) async {
    if (_cancelled) return null;
    final filePath = file.path;
    try {
      var meta = const AudioMetadata();
      String? fingerprint;
      var unread = false;
      try {
        final read = await MetadataExtractor.identifyLocal(filePath);
        meta = read.meta;
        fingerprint = read.fingerprint;
      } on PathNotFoundException {
        // Gone since the walk, or the whole drive is: said by the next one.
        return null;
      } catch (e, s) {
        // Tags that make no sense: the file still indexes by name. One the
        // system did not let be read is asked for again by the next run.
        run.errors.add(e, s, filePath);
        unread = e is FileSystemException;
      }
      return IndexedTrack.of(
        serverId: _serverId,
        filePath: filePath,
        folders: _foldersOf(filePath),
        meta: meta,
        fingerprint: fingerprint,
        images: _imagesOf(filePath),
        fileSize: file.size,
        fileModifiedAt: file.modified,
        unread: unread,
      );
    } catch (e, s) {
      run.errors.add(e, s, filePath);
      return null;
    }
  }

  @override
  void cancel() {
    _cancelled = true;
    _receivePort?.close();
  }
}
