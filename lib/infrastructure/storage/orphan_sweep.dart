import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/remote_artwork_sources.dart';
import 'package:flumael/infrastructure/storage/artwork_limit_provider.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Matches the UUID shape of our server ids (`Uuid().v4()`) and of a room's
/// artwork namespace (`Uuid().v5`) — the defence-in-depth filter of
/// [sweepOrphanServerDirs]: plugin dirs ("WebKit", "Cache.db-shm") never
/// match it, so even a wrong keep set cannot wipe them.
final RegExp _uuidLikePattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);

/// Deletes the per-server directories under the persistent and cache roots
/// whose name is UUID-shaped and neither a [registered] server nor in
/// [alsoKeep] (the artwork namespace of a room still joined). Returns how
/// many went.
///
/// Does nothing while [registered] is empty: that is a server list not
/// loaded yet far more often than a user with no servers, and treating it
/// as "keep nothing" would wipe every download.
///
/// What it reaps: a room's covers once the room is left (each room caches
/// under its own namespace), and the
/// leftovers of a removal whose purge failed half-way.
Future<int> sweepOrphanServerDirs({
  required Set<String> registered,
  Set<String> alsoKeep = const {},
}) async {
  if (registered.isEmpty) return 0;
  final keep = {...registered, ...alsoKeep};
  var cleaned = 0;
  final roots = <Directory>[];
  for (final root in [
    ServerStoragePaths.persistentRoot,
    ServerStoragePaths.cacheRoot,
  ]) {
    try {
      roots.add(await root());
    } catch (_) {
      // A platform without that root has nothing there to sweep.
    }
  }

  for (final root in roots) {
    if (!await root.exists()) continue;
    try {
      await for (final entity in root.list(followLinks: false)) {
        if (entity is! Directory) continue;
        final name = entity.path.split(Platform.pathSeparator).last;
        if (keep.contains(name) || !_uuidLikePattern.hasMatch(name)) continue;
        try {
          await entity.delete(recursive: true);
          // The shard memo would otherwise skip the mkdir next time.
          ServerStoragePaths.invalidateKnownDirsForServer(name);
          cleaned++;
        } catch (e, s) {
          ErrorReporter.report(
            e,
            s,
            source: 'cache',
            context: 'removing orphan dir ${entity.path}',
          );
        }
      }
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'cache',
        context: 'orphan sweep of ${root.path}',
      );
    }
  }
  return cleaned;
}

const _unfinishedKey = 'unfinished_removals';

/// Remembers that server [id] was removed and some of its files were not: the
/// system held them. The sweep cannot tell by itself when no server is left,
/// since that is also what a list not read yet looks like.
Future<void> noteUnfinishedRemoval(String id) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setStringList(_unfinishedKey, [
    ...{...?prefs.getStringList(_unfinishedKey), id},
  ]);
}

/// Deletes what is left of those servers, unless one is [registered].
Future<void> finishRemovals(Set<String> registered) async {
  final prefs = await SharedPreferences.getInstance();
  final ids = prefs.getStringList(_unfinishedKey);
  if (ids == null) return;
  final left = <String>[];
  for (final id in ids) {
    if (registered.contains(id) || !_uuidLikePattern.hasMatch(id)) continue;
    try {
      await ServerStoragePaths.deleteServer(id);
    } catch (_) {
      // Still held: the next launch.
      left.add(id);
    }
  }
  left.isEmpty
      ? await prefs.remove(_unfinishedKey)
      : await prefs.setStringList(_unfinishedKey, left);
}

/// How long after launch the first orphan sweep waits: out of the way of
/// the first screens' own disk work.
const orphanSweepStartupDelay = Duration(seconds: 30);

/// How long after leaving a room its covers are reaped.
const orphanSweepRoomDelay = Duration(seconds: 5);

/// Runs [sweepOrphanServerDirs] when it can matter:
///
/// - once, [orphanSweepStartupDelay] after the server list has loaded —
///   leftovers of earlier sessions. Then the downloads are compared with their
///   index, and those saved by the app brought within their limit;
/// - [orphanSweepRoomDelay] after a room's artwork namespace stops being
///   used (the guest left). The sweep reads the namespaces in use when it
///   runs, so a room joined again meanwhile keeps its covers.
///
/// Watched by the shell (`AppNavigation`).
final orphanServerDirSweepProvider = Provider<void>((ref) {
  // The artwork limit runs on the same occasions (and keeps the shell from
  // having to know about it).
  ref.watch(artworkCacheLimitProvider);
  Timer? timer;
  var startupDone = false;
  var pendingLaunch = false;
  ref.onDispose(() => timer?.cancel());

  Set<String> registered() =>
      ref
          .read(musicServiceControllerProvider)
          .value
          ?.servers
          .map((s) => s.id)
          .toSet() ??
      const {};

  Future<void> sweep({required bool launch}) async {
    try {
      final servers = registered();
      if (launch) await finishRemovals(servers);
      await sweepOrphanServerDirs(
        registered: servers,
        alsoKeep: ref.read(remoteArtworkSourcesProvider).keys.toSet(),
      );
      if (!launch || !ref.mounted) return;
      final downloads = ref.read(downloadServiceProvider.notifier);
      await downloads.reconcile(servers);
      await downloads.enforceAutoSave();
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'cache', context: 'the upkeep');
    }
  }

  void schedule(Duration delay, {bool launch = false}) {
    // Never under `flutter test`: widget tests that pump the shell would
    // trip over a pending timer, and the sweep is tested on its own.
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    // The one of the launch does more: a room left meanwhile does not take its
    // place.
    if (pendingLaunch) return;
    pendingLaunch = launch;
    timer?.cancel();
    timer = Timer(delay, () {
      pendingLaunch = false;
      unawaited(sweep(launch: launch));
    });
  }

  ref.listen(musicServiceControllerProvider, (_, next) {
    if (startupDone) return;
    final servers = next.value?.servers;
    // With no servers there may still be the rest of one removed.
    if (servers == null) return;
    startupDone = true;
    schedule(orphanSweepStartupDelay, launch: true);
  }, fireImmediately: true);

  ref.listen(remoteArtworkSourcesProvider, (prev, next) {
    final left = (prev?.keys ?? const <String>[]).where(
      (k) => !next.containsKey(k),
    );
    if (left.isNotEmpty) schedule(orphanSweepRoomDelay);
  });
});
