import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_limit.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/remote_artwork_sources.dart';
import 'package:flumael/infrastructure/storage/cache_settings_provider.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How long after the server list loads the first artwork-limit pass waits.
/// Mutable for tests only.
@visibleForTesting
Duration artworkLimitStartupDelay = const Duration(seconds: 60);

/// How long after the [ArtworkCacheLimit.writesPerEnforce]th new cover the
/// next pass runs (a burst of writes is one pass). Mutable for tests only.
@visibleForTesting
Duration artworkLimitWriteDelay = const Duration(seconds: 5);

/// Whether [artworkCacheLimitProvider] schedules anything. Off under
/// `flutter test` (widget tests that pump the shell would trip over its
/// timers); a test of the provider itself turns it on.
@visibleForTesting
bool artworkLimitScheduling = !Platform.environment.containsKey('FLUTTER_TEST');

/// Called when a pass of [artworkCacheLimitProvider] has finished, so a
/// test waits for it instead of for a guessed delay. Tests only.
@visibleForTesting
void Function()? artworkLimitPassed;

/// Keeps the artwork cache under its limit ([coversLimitMbProvider]) while the
/// app is used:
///
/// - once, [artworkLimitStartupDelay] after the server list has loaded;
/// - then every [ArtworkCacheLimit.writesPerEnforce] covers written, after
///   [artworkLimitWriteDelay].
///
/// Browsing alone fills the cache. Counts every registered server's covers and
/// those of a room this device is in. Watched through
/// `orphanServerDirSweepProvider`.
final artworkCacheLimitProvider = Provider<void>((ref) {
  Timer? timer;
  var started = false;
  var writes = 0;
  var running = false;
  ref.onDispose(() => timer?.cancel());
  if (!artworkLimitScheduling) return;

  Future<void> run() async {
    if (running) return;
    final limit = ref.read(coversLimitMbProvider);
    final ids = {
      ...?ref
          .read(musicServiceControllerProvider)
          .value
          ?.servers
          .map((s) => s.id),
      ...ref.read(remoteArtworkSourcesProvider).keys,
    };
    if (ids.isEmpty) return;
    running = true;
    try {
      final root = await ServerStoragePaths.cacheRoot();
      await ArtworkCacheLimit.enforce(
        serverDirs: [for (final id in ids) Directory('${root.path}/$id')],
        limitMb: limit,
      );
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'cache', context: 'artwork limit');
    } finally {
      running = false;
      artworkLimitPassed?.call();
    }
  }

  void schedule(Duration delay) {
    timer?.cancel();
    timer = Timer(delay, () => unawaited(run()));
  }

  ref.listen(musicServiceControllerProvider, (_, next) {
    if (started) return;
    final servers = next.value?.servers;
    if (servers == null || servers.isEmpty) return;
    started = true;
    schedule(artworkLimitStartupDelay);
  }, fireImmediately: true);

  final sub = ArtworkCacheLimit.writes.listen((_) {
    if (++writes < ArtworkCacheLimit.writesPerEnforce) return;
    writes = 0;
    schedule(artworkLimitWriteDelay);
  });
  ref.onDispose(sub.cancel);
});
