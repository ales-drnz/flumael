import 'dart:async';

import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/infrastructure/domain/m3u.dart';
import 'package:flumael/infrastructure/servers/shared/audio_extensions.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/folder_images.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/folder_names.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_db_writer.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_run.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/metadata_extractor.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

const _audioExtensions = audioExtensionsWithDot;

/// What the indexer asks of a share.
@visibleForTesting
abstract interface class IndexedShare {
  Future<List<Smb2DirEntry>> list(String path, Smb2CancelToken cancel);

  /// Runs [body] with the size of the file at [path] and a way to read it.
  Future<T> open<T>(
    String path,
    Future<T> Function(int size, ShareRead read) body, {
    int? knownSize,
    required Smb2CancelToken cancel,
  });

  Future<void> close();
}

/// Reads [length] bytes at [offset].
typedef ShareRead = Future<Uint8List> Function(int offset, int length);

class _PoolShare implements IndexedShare {
  _PoolShare(this._pool);

  final Smb2Pool _pool;

  @override
  Future<List<Smb2DirEntry>> list(String path, Smb2CancelToken cancel) =>
      _pool.listDirectory(path, cancelToken: cancel);

  @override
  Future<T> open<T>(
    String path,
    Future<T> Function(int size, ShareRead read) body, {
    int? knownSize,
    required Smb2CancelToken cancel,
  }) => _pool.withFile(
    path,
    (file) => body(
      file.size,
      (offset, length) => file.read(offset: offset, length: length),
    ),
    knownSize: knownSize,
    cancelToken: cancel,
  );

  @override
  Future<void> close() => _pool.disconnect();
}

class SambaIndexingService implements IndexingService {
  final LocalMusicDatabase _db;
  final String _serverId;
  final String _host;
  final String _share;
  final String _rootPath;
  final String _username;
  final String _password;
  final IndexingProgressThrottle _onProgress;
  final IndexingDoneCallback _onDone;
  final IndexingFoundCallback? _onFound;
  final Future<IndexedShare> Function()? _connectWith;
  final bool? _firstTime;

  /// Cancels the run in progress, the request it is waiting for included.
  Smb2CancelToken _cancel = Smb2CancelToken();
  bool get _cancelled => _cancel.isCancelled;
  bool _running = false;

  /// The folders that could not be listed during the walk: their files were
  /// not seen, so the run must not delete their tracks as missing.
  final Set<String> _unlisted = {};
  Object? _walkError;

  FolderImages _images = FolderImages();
  final Map<String, int> _fileSizes = {};
  final Map<String, DateTime> _fileModDates = {};

  SambaIndexingService({
    required LocalMusicDatabase db,
    required String serverId,
    required String host,
    required String share,
    String rootPath = '',
    required String username,
    required String password,
    required IndexingProgressCallback onProgress,
    required IndexingDoneCallback onDone,
    IndexingFoundCallback? onFound,
    bool? firstTime,
    @visibleForTesting Future<IndexedShare> Function()? connect,
  }) : _db = db,
       _serverId = serverId,
       _host = host,
       _share = share,
       _rootPath = rootPath,
       _username = username,
       _password = password,
       _onProgress = IndexingProgressThrottle(onProgress),
       _onDone = onDone,
       _onFound = onFound,
       _connectWith = connect,
       _firstTime = firstTime;

  @override
  bool get isRunning => _running;

  /// Test if the server is reachable (uses a temporary pool).
  static Future<bool> testConnection({
    required String host,
    required String share,
    required String username,
    required String password,
  }) async {
    Smb2Pool? pool;
    try {
      pool = await Smb2Pool.connect(
        host: host,
        share: share,
        user: username,
        password: password,
        workers: 1,
        timeout: const Duration(seconds: 10),
      );
      await pool.listDirectory('');
      await pool.disconnect();
      return true;
    } catch (_) {
      // Not a failure of the app: `false` is the answer, and the caller
      // says the share could not be reached.
      try {
        await pool?.disconnect();
      } catch (_) {
        // Best effort: the pool is being thrown away.
      }
      return false;
    }
  }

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
    _cancel = Smb2CancelToken();
    _unlisted.clear();
    _walkError = null;
    _dropped.clear();
    _inARow = 0;
    _images = FolderImages();
    _fileSizes.clear();
    _fileModDates.clear();

    final run = IndexingRun(
      db: _db,
      serverId: _serverId,
      reReadAll: override,
      source: 'smb-indexing',
      firstTime: _firstTime,
    );
    var complete = false;

    IndexedShare? share;
    try {
      await run.start();
      share = await _connect();

      final paths = <String>[];
      await _walk(share, _rootPath, paths, run, quiet: quiet);

      // Only new and changed files are read; every path seen is remembered
      // so the files no longer on the share can be removed afterwards.
      final toRead = [
        for (final path in paths)
          if (run.needsRead(
            path,
            modifiedAt: _fileModDates[path],
            size: _fileSizes[path],
          ))
            path,
      ];
      run.failed = _unlisted.contains(_rootPath);

      if (!_cancelled && !run.failed) {
        run.walked(unlisted: _unlisted);
        if (quiet && run.hasNews) _onFound?.call();
        await _readAll(run, share, toRead);
        if (!_cancelled && !_gaveUp) {
          final from = share;
          await run.readPlaylists(
            (path) => from.open(
              path,
              (size, read) => read(0, size.clamp(0, M3u.maxBytes + 1)),
              cancel: _cancel,
            ),
          );
        }
      }

      if (_gaveUp) run.failed = true;
      complete = !_cancelled && !run.failed;
      await share.close();
    } catch (e, s) {
      if (!complete) run.failed = true;
      // A cancelled run ends here too, and that is no failure. Nor is a share
      // that is away, when nobody asked for it.
      if (!_cancelled && !(quiet && _isAway(e))) {
        ErrorReporter.report(e, s, source: 'smb-indexing', context: 'indexing');
      }
      try {
        await share?.close();
      } catch (_) {
        // Best effort: the pool may already be gone with the connection.
      }
    }

    // Writes and counts what was read even after a cancel or a failure;
    // deletes the tracks of missing files only after a complete walk.
    final outcome = await run.finish(
      complete: complete,
      follow: !_cancelled && !run.failed,
      imagesOf: _imagesOf,
    );
    _running = false;
    // A cancel already told the notifier (DbMusicService.cancelIndexing);
    // reporting "done" would stamp a partial run as the last full one.
    if (!_cancelled) {
      _onDone(outcome);
    }
  }

  Future<IndexedShare> _connect() async =>
      await _connectWith?.call() ??
      _PoolShare(
        await Smb2Pool.connect(
          host: _host,
          share: _share,
          user: _username,
          password: _password,
          cancelToken: _cancel,
        ),
      );

  static bool _isAway(Object error) =>
      error is Smb2Exception && error.isNetworkFailure;

  TrackImages _imagesOf(String path) =>
      _images.forFolder(_parentOf(path), parentOf: _parentOf);

  /// Reads each file's tags via the pool.
  ///
  /// Sliding window of 4 keeps all pool workers saturated — a new file
  /// starts as soon as any worker finishes, no waiting for the slowest.
  ///
  /// It ends early when the share is away ([_gaveUp]).
  Future<void> _readAll(
    IndexingRun run,
    IndexedShare share,
    List<String> paths,
  ) async {
    _onProgress(scanned: 0, total: paths.length, force: true);
    int completed = 0;
    int active = 0;
    Completer<void> gate = Completer<void>();

    for (final path in paths) {
      while (active >= 4) {
        gate = Completer<void>();
        await gate.future;
      }
      if (_cancelled || _gaveUp) break;
      active++;
      unawaited(
        _processFile(run, share, path)
            .then((read) {
              if (read != null) _take(run, read);
              completed++;
              _onProgress(
                scanned: completed,
                total: paths.length,
                currentFile: path,
              );
            })
            .whenComplete(() {
              active--;
              if (!gate.isCompleted) gate.complete();
            }),
      );
      await run.flushIfFull();
    }
    // Drain remaining in-flight work.
    while (active > 0) {
      gate = Completer<void>();
      await gate.future;
    }
    if (!_cancelled && !_gaveUp) _dropped.forEach(run.add);
  }

  /// Files the network did not give, known by name alone: written at the end,
  /// if the share is still there.
  final List<IndexedTrack> _dropped = [];
  int _inARow = 0;

  /// Two for each worker: one line that drops takes four files along.
  static const _mostDropped = 8;

  bool get _gaveUp => _inARow >= _mostDropped;

  void _take(IndexingRun run, ({IndexedTrack track, bool dropped}) read) {
    if (_gaveUp) return;
    if (read.dropped) {
      _inARow++;
      _dropped.add(read.track);
    } else {
      _inARow = 0;
      run.add(read.track);
    }
  }

  @override
  void cancel() {
    _cancel.cancel();
  }

  // ─── Discovery ────────────────────────────────────────────────────────────

  /// A link to a folder over it, which a share shows as any other folder, goes
  /// round for ever.
  static const _maxDepth = 24;

  Future<void> _walk(
    IndexedShare share,
    String relativePath,
    List<String> results,
    IndexingRun run, {
    required bool quiet,
  }) async {
    if (_cancelled || relativePath.split('/').length > _maxDepth) return;

    try {
      final entries = [...await share.list(relativePath, _cancel)];

      entries.sort((a, b) {
        if (a.isDirectory && !b.isDirectory) return -1;
        if (!a.isDirectory && b.isDirectory) return 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

      final subdirs = <String>[];

      for (final entry in entries) {
        if (_cancelled) return;
        if (entry.name.startsWith('.') ||
            entry.isDirectory && isSystemFolder(entry.name)) {
          continue;
        }

        final childPath = relativePath.isEmpty
            ? entry.name
            : '$relativePath/${entry.name}';

        if (entry.isDirectory) {
          subdirs.add(childPath);
        } else {
          final ext = p.extension(entry.name).toLowerCase();
          if (_audioExtensions.contains(ext)) {
            results.add(childPath);
            if (entry.size > 0) _fileSizes[childPath] = entry.size;
            _fileModDates[childPath] = entry.stat.modified;
            _onProgress(
              scanned: 0,
              total: results.length,
              currentFile: relativePath,
            );
          }
          _images.offer(relativePath, entry.name, childPath);
          run.playlists.offer(
            childPath,
            modifiedAt: entry.stat.modified,
            size: entry.size,
          );
        }
      }

      // Walk subdirectories in parallel batches of 4 (matching pool workers).
      for (var i = 0; i < subdirs.length; i += 4) {
        if (_cancelled) return;
        final batch = subdirs.sublist(i, (i + 4).clamp(0, subdirs.length));
        await Future.wait(
          batch.map((dir) => _walk(share, dir, results, run, quiet: quiet)),
        );
      }
    } catch (e) {
      if (_cancelled) return;
      // The rest of the walk goes on: only what is in here is not known.
      _unlisted.add(relativePath);
      if (_walkError == null) {
        _walkError = e;
        if (quiet && _isAway(e)) return;
        ErrorReporter.report(
          e,
          null,
          source: 'smb-indexing',
          context: 'listing $relativePath',
        );
      }
    }
  }

  /// The folders [path] is in, from the library's down.
  List<String> _foldersOf(String path) {
    final folders = path.split('/')..removeLast();
    return _rootPath.isEmpty
        ? folders
        : folders.sublist(_rootPath.split('/').length);
  }

  static String _parentOf(String path) =>
      path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : '';

  /// Whether the network `dropped` it, too.
  Future<({IndexedTrack track, bool dropped})?> _processFile(
    IndexingRun run,
    IndexedShare share,
    String relativePath,
  ) async {
    if (_cancelled) return null;

    try {
      var meta = const AudioMetadata();
      String? fingerprint;
      var unread = false;
      var dropped = false;
      try {
        final found = await share.open(
          relativePath,
          (size, read) async => MetadataExtractor.identify(
            // Enough to locate atom and tag headers; the moov bulk read and
            // the ID3v2 tag read fetch the rest in a single ranged call.
            await read(0, size.clamp(0, MetadataExtractor.headBytes)),
            size,
            relativePath,
            read: read,
          ),
          knownSize: _fileSizes[relativePath],
          cancel: _cancel,
        );
        meta = found.meta;
        fingerprint = found.fingerprint;
      } catch (e, s) {
        // Unreadable tags: the file still indexes by its name and folders. A
        // file the share did not give is asked for again by the next run.
        unread = e is Smb2Exception;
        dropped = _isAway(e);
        // Gone since the walk: said by the next one.
        if (e is Smb2Exception && e.isNotFound) return null;
        if (!_cancelled) run.errors.add(e, s, relativePath);
      }
      // Its tags may have been cut short: indexed without them, the file
      // would not be read again until it changes.
      if (_cancelled) return null;

      final track = IndexedTrack.of(
        serverId: _serverId,
        filePath: relativePath,
        folders: _foldersOf(relativePath),
        meta: meta,
        fingerprint: fingerprint,
        images: _imagesOf(relativePath),
        fileSize: _fileSizes[relativePath],
        fileModifiedAt: _fileModDates[relativePath],
        unread: unread,
      );
      return (track: track, dropped: dropped);
    } catch (e, s) {
      run.errors.add(e, s, relativePath);
      return null;
    }
  }
}
