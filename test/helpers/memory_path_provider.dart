// One definition of the `path_provider` stub the filesystem-touching suites
// need.
//
// It answers every root, `getTemporaryPath` and `getApplicationDocumentsPath`
// included: one left out fails with a `MissingPluginException` that reads like
// a bug in the code under test.
//
// The rule these suites depend on: `<persistentRoot>` and `<cacheRoot>` must
// be **distinct** directories, because half the invariants in the storage
// layer are "songs survive an artwork wipe" and vice versa. Mapping both onto
// one temp dir would make those tests pass for the wrong reason.

import 'dart:io';

import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

/// Maps every `path_provider` root onto a named subdirectory of [root],
/// creating it on demand.
class MemoryPathProvider extends PathProviderPlatform {
  MemoryPathProvider(this.root);

  /// The temp directory every resolved root lives under. Delete this and the
  /// whole fake filesystem goes with it.
  final Directory root;

  /// `getApplicationSupportDirectory()` — `ServerStoragePaths.persistentRoot`.
  /// Offline songs and the per-server JSON sidecars.
  @override
  Future<String?> getApplicationSupportPath() async => _ensure('support');

  /// `getApplicationCacheDirectory()` — `ServerStoragePaths.cacheRoot`.
  /// Artwork, composites; evictable.
  @override
  Future<String?> getApplicationCachePath() async => _ensure('cache');

  @override
  Future<String?> getApplicationDocumentsPath() async => _ensure('documents');

  @override
  Future<String?> getTemporaryPath() async => _ensure('tmp');

  String _ensure(String name) {
    final dir = Directory(p.join(root.path, name));
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir.path;
  }
}

/// Creates a fresh temp root, installs a [MemoryPathProvider] over it, and
/// returns the root so the caller can hand it to [removeMemoryPathProvider].
///
/// Call from `setUp`; every test gets its own tree, so nothing leaks between
/// cases except the process-wide statics the suites reset themselves
/// (`ArtworkCacheService.debugResetNegCacheForTests`,
/// `ServerStoragePaths.invalidateKnownDirsForServer`).
Directory installMemoryPathProvider({String prefix = 'flumael_test_'}) {
  final root = Directory.systemTemp.createTempSync(prefix);
  PathProviderPlatform.instance = MemoryPathProvider(root);
  // The roots are resolved once per process; this is a new tree.
  ServerStoragePaths.resetRootsForTesting();
  return root;
}

/// Tears down what [installMemoryPathProvider] created. Swallows I/O errors —
/// a temp dir the OS is still holding open must not turn into a test failure
/// that has nothing to do with the assertion.
void removeMemoryPathProvider(Directory root) {
  try {
    if (root.existsSync()) root.deleteSync(recursive: true);
  } catch (_) {}
}
