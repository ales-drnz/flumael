import 'dart:io';

import 'package:flumael/shared/services/error_reporter.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Where `local_music.sqlite` lives, and the one-time move that put it there.
///
/// `drift_flutter` defaults to `getApplicationDocumentsDirectory()` — on
/// Linux the user's visible `~/Documents`, on Windows the Documents folder
/// OneDrive syncs, on iOS the folder the Files app shows. The database is
/// app state, not a user document, so it opens in
/// `getApplicationSupportDirectory()` (beside `<persistentRoot>/<serverId>/`).
///
/// The move runs before the database is opened (it is the
/// `DriftNativeOptions.databasePath` callback), and it never risks the old
/// file: on any failure the old file is opened where it is, untouched, and
/// the move is tried again on the next launch.
abstract final class DatabaseLocation {
  /// The file name `drift_flutter` derives from the database name.
  static const fileName = 'local_music.sqlite';

  /// SQLite's companions of a database file. The WAL holds committed
  /// transactions that may not be in the main file yet: moving the main file
  /// without it loses them.
  static const siblingSuffixes = ['-wal', '-shm', '-journal'];

  /// The path to open, after moving the database out of the legacy location
  /// if needed. The two directories are injectable for tests.
  static Future<String> resolve({
    Future<Directory> Function()? support,
    Future<Directory> Function()? legacy,
  }) async {
    final to = await (support ?? getApplicationSupportDirectory)();
    Directory? from;
    try {
      from = await (legacy ?? getApplicationDocumentsDirectory)();
    } catch (_) {
      // No documents directory on this platform: nothing can be there.
      from = null;
    }
    return relocate(from: from, to: to);
  }

  /// Moves `fileName` (and its `-wal`/`-shm`/`-journal` siblings) from
  /// [from] to [to] when [to] has no database yet, and returns the path to
  /// open.
  ///
  /// - New file present: it wins; an old one is left exactly where it is.
  /// - Only the old one: siblings move first, the main file last — a crash in
  ///   between leaves the main file at the old place, and the next launch
  ///   moves it to join its WAL. A rename that fails (another filesystem)
  ///   falls back to copy + delete, the copy staged under a temporary name.
  /// - Any failure: the siblings already moved go back, the error is
  ///   reported, and the **old** path is returned, so the user's library
  ///   opens as it was instead of an empty new database taking its place.
  static Future<String> relocate({
    required Directory? from,
    required Directory to,
  }) async {
    final newPath = p.join(to.path, fileName);
    if (from == null ||
        p.equals(p.normalize(from.path), p.normalize(to.path))) {
      return newPath;
    }
    final oldPath = p.join(from.path, fileName);
    if (await File(newPath).exists()) return newPath;
    if (!await File(oldPath).exists()) return newPath;

    final moved = <(String, String)>[];
    try {
      await to.create(recursive: true);
      for (final suffix in siblingSuffixes) {
        final source = '$oldPath$suffix';
        if (!await File(source).exists()) continue;
        await _move(source, '$newPath$suffix');
        moved.add((source, '$newPath$suffix'));
      }
      await _move(oldPath, newPath);
      return newPath;
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'database',
        context: 'moving $fileName from ${from.path} to ${to.path}',
      );
      for (final (source, target) in moved.reversed) {
        try {
          await _move(target, source);
        } catch (e, s) {
          ErrorReporter.report(
            e,
            s,
            source: 'database',
            context: 'putting $target back to $source',
          );
        }
      }
      // A main file half-copied under the final name would win the next
      // launch's "new file present" check over the real one.
      try {
        if (await File(oldPath).exists() && await File(newPath).exists()) {
          await File(newPath).delete();
        }
      } catch (_) {
        // Best effort; the old file is untouched either way.
      }
      return oldPath;
    }
  }

  static Future<void> _move(String source, String target) async {
    try {
      await File(source).rename(target);
      return;
    } on FileSystemException {
      // Across filesystems (EXDEV) or a platform that refuses the rename:
      // copy under a staging name, rename that into place, then delete.
    }
    final staging = '$target.moving';
    try {
      await File(source).copy(staging);
      await File(staging).rename(target);
    } catch (_) {
      try {
        if (await File(staging).exists()) await File(staging).delete();
      } catch (_) {
        // Best effort: a stray staging file is never opened.
      }
      rethrow;
    }
    await File(source).delete();
  }
}
