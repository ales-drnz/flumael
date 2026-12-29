import 'dart:async';
import 'dart:io';

/// A file's mtime as "last used": what the size limits evict by.
///
/// The artwork cache and the songs the app saved both evict least-recently-used
/// first, and both keep that order in the file's own mtime — no index to
/// keep in step with the files, nothing to migrate. A use moves the mtime
/// to now only when it is older than [fileUseInterval], so a cover shown a
/// hundred times a day costs one `utimes`.
const fileUseInterval = Duration(days: 1);

/// Records a use of [path], whose mtime the caller has just read as
/// [modified]. Best-effort and not awaited: a failed touch costs only
/// eviction order.
void touchIfStale(String path, DateTime modified, {DateTime? now}) {
  final at = now ?? DateTime.now();
  if (at.difference(modified) < fileUseInterval) return;
  unawaited(
    File(path).setLastModified(at).catchError((Object _) {
      // Gone meanwhile (a clear, an eviction): nothing to record.
    }),
  );
}

/// Records that the download at [path] is played: every time, so that of the
/// songs of one day the first heard is still the first to go.
Future<void> recordPlay(String path, {DateTime? now}) async {
  try {
    await File(path).setLastModified(now ?? DateTime.now());
  } catch (_) {
    // Best effort, as above.
  }
}
