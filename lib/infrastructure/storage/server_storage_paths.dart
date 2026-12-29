import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flumael/infrastructure/storage/ios_backup_exclusion.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path_provider/path_provider.dart';

/// Centralised resolver for per-server storage paths.
///
/// Layout on disk:
/// ```
///   <persistentRoot>/<serverId>/<itemId[:2]>/<itemId>.<ext>   ← songs
///   <persistentRoot>/<serverId>/offline_covers/<id[:2]>/<albumId>.jpg
///                                                             ← their covers
///   <cacheRoot>/<serverId>/<itemId[:2]>/<itemId>.jpg          ← artwork
/// ```
///
/// The two-char sub-directory shards keep any single directory under a few
/// hundred entries even with libraries of 50k+ items, avoiding the NTFS /
/// iOS slowdown that hits flat directories with 10k+ files.
///
/// **Songs** live in [persistentRoot] (Application Support). The OS never
/// evicts these — the user explicitly downloaded them for offline playback.
/// On iOS and macOS their folders, and each song's file
/// ([markSongExcludedFromBackup]), are marked `isExcludedFromBackupKey`, so it stays on-device but doesn't
/// bloat the user's iCloud backup quota.
///
/// **Artwork** lives in [cacheRoot] (Library/Caches on iOS, equivalent
/// elsewhere). The OS may delete files here under storage pressure — that's
/// fine, the app re-fetches them on next access.
class ServerStoragePaths {
  /// Cache of directory paths we've already created (or verified to exist)
  /// this process. Avoids repeated stat+mkdir syscalls on hot paths
  /// (batch downloads, artwork fetches) where the same shard is hit
  /// hundreds of times. Invalidated per-server by [deleteServer].
  static final Set<String> _knownDirs = {};

  /// Sub-directory shard derived from the first 2 chars of [itemId].
  /// Returns `'_'` for items shorter than 2 chars (rare but safe).
  static String _shard(String itemId) {
    if (itemId.length < 2) return '_';
    return itemId.substring(0, 2);
  }

  /// Ensure-exists with in-memory cache. First call per [path] does the
  /// async stat+mkdir; subsequent calls are O(1) Set lookups, so a
  /// 100-track batch download pays the syscalls once per shard instead
  /// of once per track.
  static Future<Directory> _ensureDir(String path) async {
    if (_knownDirs.contains(path)) return Directory(path);
    final dir = Directory(path);
    if (!await dir.exists()) await dir.create(recursive: true);
    _knownDirs.add(path);
    return dir;
  }

  /// [_ensureDir] for a folder of what can be fetched again: its files stay out
  /// of the backup. Marked once a session, which also takes in the folders an
  /// earlier version made.
  static Future<Directory> _ensureUnsavedDir(String path) async {
    if (_knownDirs.contains(path)) return Directory(path);
    final dir = await _ensureDir(path);
    await IosBackupExclusion.exclude(path);
    return dir;
  }

  /// What an id may look like as it is on disk.
  static final RegExp _plainId = RegExp(r'^[A-Za-z0-9_~-][A-Za-z0-9._~-]*$');

  /// Names Windows keeps for devices, whatever the extension.
  static final RegExp _deviceName = RegExp(
    r'^(con|prn|aux|nul|com[0-9]|lpt[0-9])$',
    caseSensitive: false,
  );

  /// The name [id] has on disk: itself, or a hash of it when it is not a
  /// plain name. Ids come from servers, room hosts and peers, so none of
  /// them may decide where a file lands: `../../.bashrc` is an id like any
  /// other here. A hash and not a refusal, because the callers (a grid
  /// fetching covers) have no use for an error, and the same id must keep
  /// finding the same file.
  static String _fileId(String id) {
    if (id.length <= 128 &&
        _plainId.hasMatch(id) &&
        !_deviceName.hasMatch(id)) {
      return id;
    }
    return 'h_${sha256.convert(utf8.encode(id))}';
  }

  /// An extension as it goes on disk: a leading dot is dropped, so callers
  /// can pass `'mp3'` or `'.mp3'`, and anything but a plain word (it can
  /// come from a server's file path) becomes `bin`.
  static String _normExt(String extension) {
    final ext = extension.startsWith('.') ? extension.substring(1) : extension;
    return RegExp(r'^[A-Za-z0-9]{1,16}$').hasMatch(ext) ? ext : 'bin';
  }

  // ─── Roots ────────────────────────────────────────────────────────────────

  /// Root directory for persistent data (songs). Survives OS pressure and
  /// app updates. Maps to:
  /// - iOS / macOS: `~/Library/Application Support/<bundle>/`
  /// - Android:     `/data/data/<package>/files/`
  /// - Windows:     `%APPDATA%/<vendor>/<app>/` — `%APPDATA%` already
  ///   resolves to the Roaming path on Windows.
  /// - Linux:       `~/.local/share/<app>/`
  ///
  /// Resolved once per process: asking `path_provider` on every artwork read
  /// and write would be a platform-channel round trip on mobile, for a path
  /// that never changes while the app runs.
  static Future<Directory> persistentRoot() =>
      _persistentRoot ??= _memo(getApplicationSupportDirectory, () {
        _persistentRoot = null;
      });

  /// Root directory for evictable cache (artwork). May be cleared by the OS
  /// in low-storage scenarios — never store unrecoverable data here.
  /// Resolved once per process, like [persistentRoot].
  static Future<Directory> cacheRoot() =>
      _cacheRoot ??= _memo(getApplicationCacheDirectory, () {
        _cacheRoot = null;
      });

  static Future<Directory>? _persistentRoot;
  static Future<Directory>? _cacheRoot;

  /// A failed lookup is not remembered: the next call asks again.
  static Future<Directory> _memo(
    Future<Directory> Function() resolve,
    void Function() forget,
  ) => resolve().catchError((Object e, StackTrace s) {
    forget();
    return Future<Directory>.error(e, s);
  });

  /// Forgets the resolved roots. For tests that install a new
  /// `path_provider` (a fresh temp tree) per case.
  @visibleForTesting
  static void resetRootsForTesting() {
    _persistentRoot = null;
    _cacheRoot = null;
    _knownDirs.clear();
  }

  // ─── Per-server top-level directories ─────────────────────────────────────

  /// Directory containing all offline songs for [serverId]. Created if missing.
  static Future<Directory> songsDir(String serverId) async {
    final root = await persistentRoot();
    return _ensureDir('${root.path}/$serverId');
  }

  /// Directory containing all artwork for [serverId]. Created if missing.
  static Future<Directory> artworkDir(String serverId) async {
    final root = await cacheRoot();
    return _ensureDir('${root.path}/$serverId');
  }

  // ─── Per-item file paths ──────────────────────────────────────────────────

  /// Resolved path for an offline song file. Sub-directory created on demand.
  /// Does NOT touch the file itself — caller writes the bytes, then calls
  /// [markSongExcludedFromBackup] on the returned path (iOS and macOS only)
  /// to keep iCloud backups lean.
  static Future<String> songPath(
    String serverId,
    String itemId,
    String extension,
  ) async {
    final id = _fileId(itemId);
    final base = await songsDir(serverId);
    final shard = await _ensureUnsavedDir('${base.path}/${_shard(id)}');
    return '${shard.path}/$id.${_normExt(extension)}';
  }

  /// [songPath] under [root], the persistent one, and nothing is created: for
  /// who only looks.
  static String songPathUnder(
    String root,
    String serverId,
    String itemId,
    String extension,
  ) {
    final id = _fileId(itemId);
    return '$root/$serverId/${_shard(id)}/$id.${_normExt(extension)}';
  }

  /// Whether a folder called [name], in a server's songs dir, holds songs.
  static bool isSongShard(String name) => name == '_' || name.length == 2;

  /// Whether a file called [name] in the folder [shard] is named as
  /// [songPath] names one.
  static bool isSongName(String shard, String name) {
    final dot = name.lastIndexOf('.');
    if (dot <= 0) return false;
    final id = name.substring(0, dot);
    final ext = name.substring(dot + 1);
    return _plainId.hasMatch(id) && _shard(id) == shard && _normExt(ext) == ext;
  }

  /// Resolved path for an artwork JPEG file. Sub-directory created on demand.
  static Future<String> artworkPath(String serverId, String itemId) async {
    final id = _fileId(itemId);
    final base = await artworkDir(serverId);
    final shard = await _ensureDir('${base.path}/${_shard(id)}');
    return '${shard.path}/$id.jpg';
  }

  /// Sub-directory of a server's artwork dir with the covers kept large. Longer
  /// than a shard's name, so it is never one.
  static const String _largeDirName = 'large';

  /// Resolved path for the large copy of a cover, beside the one every size is
  /// drawn from ([artworkPath]).
  static Future<String> largeArtworkPath(String serverId, String itemId) async {
    final id = _fileId(itemId);
    final base = await artworkDir(serverId);
    final shard = await _ensureDir('${base.path}/$_largeDirName/${_shard(id)}');
    return '${shard.path}/$id.jpg';
  }

  /// Whether the file at [path], in a server's artwork dir, is a large copy.
  static bool isLargeArtwork(String path) {
    final parts = path.split(RegExp(r'[/\\]'));
    return parts.length > 2 && parts[parts.length - 3] == _largeDirName;
  }

  /// Sub-directory of a server's songs dir holding [offlineCoverPath] files.
  /// Named rather than two characters long so it can never collide with a
  /// song shard.
  static const String offlineCoversDirName = 'offline_covers';

  /// Resolved path for the cover of a downloaded album, keyed by album id
  /// (or track id for a track without one). Unlike [artworkPath] this lives
  /// in [persistentRoot]: it is what the OS media session and the Downloads
  /// screen show with no server to re-fetch from, so it must not be
  /// evictable. One file per album, not per track.
  static Future<String> offlineCoverPath(
    String serverId,
    String albumKey,
  ) async {
    final id = _fileId(albumKey);
    final base = await songsDir(serverId);
    final covers = await _ensureUnsavedDir(
      '${base.path}/$offlineCoversDirName',
    );
    final shard = await _ensureDir('${covers.path}/${_shard(id)}');
    return '${shard.path}/$id.jpg';
  }

  /// The [offlineCoverPath] of [albumKey] when that file exists, else null.
  /// Creates nothing: it is asked on every artwork cache miss, for servers
  /// (and room namespaces) that may have no songs directory at all.
  static Future<String?> existingOfflineCoverPath(
    String serverId,
    String albumKey,
  ) async {
    final id = _fileId(albumKey);
    final root = await persistentRoot();
    final path =
        '${root.path}/$serverId/$offlineCoversDirName/${_shard(id)}/$id.jpg';
    return await File(path).exists() ? path : null;
  }

  /// Resolved path for a composite (4-quadrant) artwork JPEG. Composites
  /// live in a dedicated sibling directory, no sharding — there are
  /// rarely more than a few hundred composites per server (one per
  /// playlist / genre that lacks a real cover) so a flat directory is
  /// fine. Per-server isolation gives free cleanup on [deleteServer].
  static Future<String> compositePath(
    String serverId,
    String compositeId,
  ) async {
    final base = await cacheRoot();
    final dir = await _ensureDir('${base.path}/$serverId/composites');
    return '${dir.path}/${_fileId(compositeId)}.jpg';
  }

  // ─── Cleanup ──────────────────────────────────────────────────────────────

  /// Drops every cached shard path for [serverId] from the in-memory
  /// "known dirs" set, WITHOUT touching the filesystem.
  ///
  /// Call this AFTER any out-of-band wipe of `<root>/<serverId>` that
  /// didn't go through [deleteServer] — typically
  /// `CacheController.clearImages*` which deletes the whole server
  /// dir then expects the next `getOrFetch` to write a fresh file at
  /// `<cache>/<serverId>/<shard>/<id>.jpg`. Without this, [_ensureDir]
  /// sees the shard path in [_knownDirs], skips the `mkdir`, and the
  /// subsequent `writeAsBytes` fails with `PathNotFoundException`
  /// because the parent directory is gone — `_writeBytes` catches it
  /// silently and returns null, leaving the user with a permanent
  /// placeholder until process restart.
  static void invalidateKnownDirsForServer(String serverId) {
    _knownDirs.removeWhere(
      (p) =>
          p.contains('/$serverId/') ||
          p.endsWith('/$serverId') ||
          p.contains('\\$serverId\\') ||
          p.endsWith('\\$serverId'),
    );
  }

  /// Delete every artifact owned by [serverId] from BOTH roots.
  /// Idempotent; safe to call when no data exists.
  ///
  /// Use when the user removes a server from the app. Pair this with
  /// `DELETE FROM <table> WHERE server_id = X` on the Drift side.
  ///
  /// Goes on past what cannot be deleted (a file open in the player, where the
  /// system locks it), then throws the first failure.
  static Future<void> deleteServer(String serverId) async {
    (Object, StackTrace)? first;
    for (final root in [persistentRoot, cacheRoot]) {
      try {
        final failures = await deleteTree(
          Directory('${(await root()).path}/$serverId'),
        );
        if (failures.isNotEmpty) throw failures.first;
      } catch (e, s) {
        first ??= (e, s);
      }
    }
    invalidateKnownDirsForServer(serverId);
    if (first != null) Error.throwWithStackTrace(first.$1, first.$2);
  }

  /// Deletes [dir] with all that is in it, going on past what cannot be.
  /// Answers with those failures.
  static Future<List<FileSystemException>> deleteTree(Directory dir) async {
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
      return const [];
    } on FileSystemException {
      // Something in it is held: the rest, one by one.
    }
    final failures = <FileSystemException>[];
    try {
      await for (final entry in dir.list(followLinks: false)) {
        if (entry is Directory) {
          failures.addAll(await deleteTree(entry));
          continue;
        }
        try {
          await entry.delete();
        } on PathNotFoundException {
          // Gone meanwhile, as wanted.
        } on FileSystemException catch (e) {
          failures.add(e);
        }
      }
      if (failures.isEmpty) await dir.delete();
    } on PathNotFoundException {
      // Gone meanwhile, as wanted.
    } on FileSystemException catch (e) {
      failures.add(e);
    }
    return failures;
  }

  /// Delete the artwork cache subtree for [serverId] and invalidate the
  /// matching `_knownDirs` entries in one shot. Returns true on
  /// successful delete (or if the dir didn't exist), false on I/O
  /// failure — caller may want to log.
  ///
  /// Prefer this over manual `serverDir.delete()` + manual
  /// [invalidateKnownDirsForServer]: without the second step covers stay
  /// placeholders after a clear, and it is easy to forget.
  static Future<bool> wipeArtworkForServer(String serverId) async {
    try {
      final root = await cacheRoot();
      final dir = Directory('${root.path}/$serverId');
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
      invalidateKnownDirsForServer(serverId);
      return true;
    } catch (_) {
      // Best-effort: invalidate the dir cache anyway so a partial
      // delete doesn't leave us with a stale `_knownDirs` entry that
      // would skip mkdir on the next write.
      invalidateKnownDirsForServer(serverId);
      return false;
    }
  }

  /// Delete the entire artwork-cache root subtree (every server) and
  /// invalidate the in-memory dir cache. Used by global "Clear images"
  /// in storage settings.
  ///
  /// [serverIds] must be the set of currently-registered server ids
  /// the caller wants to clear — third-party plugins may also write
  /// to the cache root, so the caller filters which subdirs to wipe
  /// (typically via `MusicServiceController.servers`).
  static Future<void> wipeArtworkForServers(Iterable<String> serverIds) async {
    final root = await cacheRoot();
    for (final id in serverIds) {
      final dir = Directory('${root.path}/$id');
      if (await dir.exists()) {
        try {
          await dir.delete(recursive: true);
        } catch (_) {
          // swallow; the invalidate below still happens.
        }
      }
      invalidateKnownDirsForServer(id);
    }
  }

  /// Empties both roots: every server, the database, the log. Goes on past what
  /// cannot be deleted, and answers with it.
  static Future<List<Object>> deleteAll() async {
    final failures = <Object>[];
    for (final root in [await persistentRoot(), await cacheRoot()]) {
      if (!await root.exists()) continue;
      // A link is deleted, never what it leads to.
      await for (final entry in root.list(followLinks: false)) {
        try {
          await entry.delete(recursive: true);
        } on PathNotFoundException {
          // Gone meanwhile, as wanted.
        } on FileSystemException catch (e) {
          failures.add(e);
        }
      }
    }
    _knownDirs.clear();
    return failures;
  }

  // ─── Backup exclusion ─────────────────────────────────────────────────────

  /// Marks a freshly-written song file as excluded from the backup.
  /// Does nothing but on iOS and macOS.
  ///
  /// Call this after every successful write to a path returned by [songPath].
  /// Failures are silently ignored — the file still works for offline
  /// playback even if the marker can't be set; only the iCloud quota
  /// optimisation is lost.
  static Future<void> markSongExcludedFromBackup(String filePath) async {
    await IosBackupExclusion.exclude(filePath);
  }
}
