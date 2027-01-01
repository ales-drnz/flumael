import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/services/error_reporter.dart';

/// Owns `<persistentRoot>/<serverId>/for_you_feed.json`.
///
/// The feed costs server round trips to build, so the Home screen must not
/// wait on it. It reads the last snapshot — instantly, and offline — and a
/// fresh build replaces it in the background when one is warranted.
///
/// The same contract as `AlbumSnapshotStore`, including the asymmetry that
/// looks like an oversight and isn't:
///
/// - **Reads tolerate no active server.** Startup runs before one is
///   connected, and an empty feed is the right answer there.
/// - **Writes refuse it.** A snapshot is per-server; writing with no server
///   has no correct destination, and no-oping would leave the in-memory
///   copy claiming something the disk doesn't have.
///
/// [save] rolls the cache back when the write fails, for the same reason.
class ForYouFeedStore {
  /// The file's name, in the server's own directory.
  static const String fileName = 'for_you_feed.json';

  /// Resolves the active server id, or null when none is connected. A
  /// callback rather than a stored value because the active server changes
  /// underneath the store; reading per-call is what keeps the cache and the
  /// file it came from in agreement.
  final String? Function() _resolveServerId;

  ForYouFeed? _cache;

  /// The one read of the file: Home and the build both ask at launch, and
  /// neither may take the other's unfinished read for "there is none".
  Future<ForYouFeed?>? _reading;

  ForYouFeedStore(this._resolveServerId);

  static final _saved = StreamController<ForYouFeed>.broadcast();

  /// The feeds as they are saved, whoever made them: the home screen's widget
  /// shows them too.
  static Stream<ForYouFeed> get saved => _saved.stream;

  Future<File?> get _file async {
    final serverId = _resolveServerId();
    if (serverId == null) return null;
    final dir = await ServerStoragePaths.songsDir(serverId);
    return File('${dir.path}/$fileName');
  }

  /// The last persisted feed, or null when there isn't one.
  ///
  /// Returns null rather than throwing on a torn or stale-schema file: the
  /// snapshot is a cache, and "rebuild it" is always a valid recovery.
  Future<ForYouFeed?> load() async {
    final reading = _reading ??= _read();
    final read = await reading;
    // Saved or reset meanwhile: what is in memory is newer.
    if (identical(reading, _reading)) _cache ??= read;
    return _cache;
  }

  Future<ForYouFeed?> _read() async {
    final file = await _file;
    if (file == null || !await file.exists()) return null;
    try {
      final content = await file.readAsString();
      if (content.isEmpty) return null;
      final feed = ForYouFeed.fromJson(jsonDecode(content));
      // A snapshot from another server is not just stale, it's wrong.
      return feed?.serverId == _resolveServerId() ? feed : null;
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'for-you',
        context: 'reading $fileName',
      );
      return null;
    }
  }

  /// Goes to the server the feed is of, which may no longer be the active one:
  /// a build takes a while. What is in memory is the active server's alone.
  Future<void> save(ForYouFeed feed) async {
    if (_resolveServerId() == null) {
      throw StateError('ForYouFeedStore written with no active server');
    }
    final dir = await ServerStoragePaths.songsDir(feed.serverId);
    final file = File('${dir.path}/$fileName');
    if (feed.serverId != _resolveServerId()) {
      try {
        await _write(file.path, feed.toJson());
      } catch (e, s) {
        ErrorReporter.report(
          e,
          s,
          source: 'for-you',
          context: 'writing $fileName',
        );
      }
      return;
    }
    final previous = _cache;
    _cache = feed;
    _reading = Future.value(feed);
    try {
      await _write(file.path, feed.toJson());
      _saved.add(feed);
    } catch (e, s) {
      // Roll back, so the cache can never claim something the disk
      // doesn't have.
      _cache = previous;
      _reading = Future.value(previous);
      ErrorReporter.report(
        e,
        s,
        source: 'for-you',
        context: 'writing $fileName',
      );
    }
  }

  /// The app may be closed halfway: the file is the old feed or the new one.
  static Future<void> _write(String path, Object json) async {
    final beside = File('$path.${_written++}.tmp');
    await beside.writeAsString(jsonEncode(json), flush: true);
    await beside.rename(path);
  }

  static int _written = 0;

  /// Drops the in-memory copy. Call on server change and after a disk
  /// wipe — the next read reloads from whichever server is now active.
  void reset() {
    _cache = null;
    _reading = null;
  }

  /// Deletes the active server's snapshot, on disk and in memory.
  Future<void> clear() async {
    final file = await _file;
    reset();
    if (file != null && await file.exists()) {
      try {
        await file.delete();
      } catch (e, s) {
        ErrorReporter.report(
          e,
          s,
          source: 'for-you',
          context: 'deleting $fileName',
        );
      }
    }
  }
}
