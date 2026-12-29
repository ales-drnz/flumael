import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/storage/file_use.dart' as file_use;
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/services/error_reporter.dart';

/// The artwork cache's size limit, by **use**, not by age.
///
/// Two halves:
///
/// - **Access is recorded in the file's mtime.** A cache hit
///   ([touchIfStale]) moves a cover's mtime to now when it is older than
///   `fileUseInterval` — at most one `utimes` per file per day, from a stat
///   the hit made anyway. The limit then evicts what has not been *shown*
///   for longest. By write time the covers fetched on the first day — the
///   user's most-played albums — would be the first to go.
/// - **[enforce] is one walk with one `stat` per file** (size and mtime
///   together).
///
/// When it runs is `artworkCacheLimitProvider`'s business: after launch,
/// then every [writesPerEnforce] new covers, so a session of browsing cannot
/// grow the cache without bound.
class ArtworkCacheLimit {
  ArtworkCacheLimit._();

  static const lowWater = 0.9;

  /// How much of the limit the large copies may take: each weighs as much as
  /// seven covers, and only stands where one is drawn large.
  static const largeShare = 0.25;

  /// New covers between two background passes.
  static const writesPerEnforce = 200;

  static final _writes = StreamController<void>.broadcast();

  /// One event per cover (single or composite) written to the cache.
  static Stream<void> get writes => _writes.stream;

  /// Called by the writers after a cover lands on disk.
  static void noteWrite() {
    if (_writes.hasListener) _writes.add(null);
  }

  /// Records a use of the cached cover at [path] (see `file_use.dart`).
  static void touchIfStale(String path, DateTime modified, {DateTime? now}) =>
      file_use.touchIfStale(path, modified, now: now);

  /// Image extensions counted as artwork. Composites are JPEG too.
  static const imageExtensions = {'jpg', 'jpeg', 'png', 'webp'};

  /// Brings the artwork under `<cacheRoot>/<id>` for every id in
  /// [serverDirs] to at most [limitMb] — to [lowWater] of it once over —
  /// deleting the least recently used covers first. A zero or negative
  /// limit means no limit. Returns what is left.
  static Future<ArtworkCacheUsage> enforce({
    required Iterable<Directory> serverDirs,
    required int limitMb,
  }) async {
    final files = <_CachedFile>[];
    var total = 0;
    for (final dir in serverDirs) {
      try {
        if (!await dir.exists()) continue;
        await for (final entity in dir.list(
          recursive: true,
          followLinks: false,
        )) {
          if (entity is! File) continue;
          if (!_isImage(entity.path)) {
            await _sweep(entity);
            continue;
          }
          try {
            final st = await entity.stat();
            if (st.type != FileSystemEntityType.file) continue;
            files.add(_CachedFile(entity.path, st.size, st.modified));
            total += st.size;
          } catch (_) {
            // Removed between the listing and the stat.
          }
        }
      } catch (e, s) {
        ErrorReporter.report(
          e,
          s,
          source: 'cache',
          context: 'artwork limit walk of ${dir.path}',
        );
      }
    }

    const mb = 1024 * 1024;
    var deleted = 0;
    var large = 0;
    for (final f in files) {
      if (f.large) large += f.size;
    }
    files.sort((a, b) => a.modified.compareTo(b.modified));

    Future<void> delete(List<_CachedFile> from, bool Function() enough) async {
      for (final f in from) {
        if (enough()) break;
        if (f.gone) continue;
        try {
          await File(f.path).delete();
          f.gone = true;
          total -= f.size;
          if (f.large) {
            large -= f.size;
          } else {
            deleted++;
          }
        } catch (_) {
          // Already gone, or locked: skip it, the next one counts.
        }
      }
    }

    final largest = limitMb * mb * largeShare;
    if (limitMb > 0 && large > largest) {
      await delete([
        for (final f in files)
          if (f.large) f,
      ], () => large <= largest * lowWater);
    }
    if (limitMb > 0 && total > limitMb * mb) {
      final target = (limitMb * mb * lowWater).floor();
      await delete(files, () => total <= target);
    }
    return ArtworkCacheUsage(
      bytes: total,
      count: files.where((f) => !f.large).length - deleted,
      deleted: deleted,
    );
  }

  /// Deletes a cover left half written by a session that ended: one being
  /// written now is moments old.
  static Future<void> _sweep(File file) async {
    if (!_halfWritten.hasMatch(file.path)) return;
    try {
      final age = DateTime.now().difference(await file.lastModified());
      if (age > const Duration(hours: 1)) await file.delete();
    } catch (_) {} // best effort: a cleanup
  }

  static final _halfWritten = RegExp(r'\.jpg\.[0-9a-z]+\.tmp$');

  static bool _isImage(String path) {
    final slash = path.lastIndexOf(Platform.pathSeparator);
    final dot = path.lastIndexOf('.');
    if (dot <= slash + 1) return false;
    return imageExtensions.contains(path.substring(dot + 1).toLowerCase());
  }
}

/// What an [ArtworkCacheLimit.enforce] pass left on disk.
class ArtworkCacheUsage {
  const ArtworkCacheUsage({
    required this.bytes,
    required this.count,
    required this.deleted,
  });

  final int bytes;

  /// The covers, their large copies not counted.
  final int count;

  /// Covers the pass removed.
  final int deleted;

  double get sizeMb => bytes / (1024 * 1024);
}

class _CachedFile {
  _CachedFile(this.path, this.size, this.modified);
  final String path;
  final int size;
  final DateTime modified;
  late final bool large = ServerStoragePaths.isLargeArtwork(path);
  bool gone = false;
}
