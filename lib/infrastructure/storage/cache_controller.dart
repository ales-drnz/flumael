import 'dart:io';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/legacy_downloads_import.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_path_provider.dart';
import 'package:flumael/infrastructure/storage/cache_settings_provider.dart';
import 'package:flumael/infrastructure/storage/device_space.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/infrastructure/storage/storage_usage.dart';
import 'package:flumael/shared/providers/image_cache_generation.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'cache_controller.g.dart';

/// Drops every cover held in memory: see
/// [CacheController._invalidateArtworkConsumers]. Through the container,
/// whoever [ref] belongs to.
void _dropArtwork(Ref ref) {
  ref.read(imageCacheGenerationProvider.notifier).bump();
  ref.container.invalidate(artworkBytesProvider);
  ref.container.invalidate(largeArtworkBytesProvider);
  ref.container.invalidate(artworkPathProvider);
  PaintingBinding.instance.imageCache.clear();
  PaintingBinding.instance.imageCache.clearLiveImages();
}

/// Has the covers of [itemIds] made again: their source is another one now
/// (an image added to an album's folder).
Future<void> renewCovers(
  Ref ref,
  String serverId,
  Iterable<String> itemIds,
) async {
  try {
    for (final id in itemIds) {
      await ArtworkCacheService.forgetCover(serverId, id);
      // The one kept with a download would stand in for it for good.
      if (await ServerStoragePaths.existingOfflineCoverPath(serverId, id) !=
              null &&
          ref.mounted &&
          ref.read(ownServerIdProvider) == serverId) {
        await ArtworkCacheService.getOrFetch(
          service: ref.read(ownMusicServiceProvider),
          serverId: serverId,
          itemId: id,
        );
      }
    }
  } catch (e, s) {
    ErrorReporter.report(e, s, source: 'artwork', context: 'renewing covers');
  }
  if (ref.mounted) _dropArtwork(ref);
}

/// What the settings do to the files kept here: measure them again, and delete
/// them. What they take is [storageUsageProvider].
@Riverpod(keepAlive: true)
class CacheController extends _$CacheController {
  @override
  void build() {}

  /// The ids of the servers there are. Nothing else under the roots is theirs:
  /// plugins and the system have folders there too, and those of a server that
  /// was removed are `orphanServerDirSweepProvider`'s.
  Set<String> _servers() => {
    ...?ref
        .read(musicServiceControllerProvider)
        .value
        ?.servers
        .map((s) => s.id),
  };

  /// Compares the downloads with their index, and measures all again.
  Future<void> refresh() async {
    await ref.read(downloadServiceProvider.notifier).reconcile(_servers());
    if (!ref.mounted) return;
    ref
      ..invalidate(deviceSpaceProvider)
      ..invalidate(coversUsageProvider)
      ..invalidate(downloadUsageProvider);
    await Future.wait([
      ref.read(storageUsageProvider.future),
      ref.read(coversUsageProvider.future),
    ]);
  }

  /// The bytes that would be deleted if [AutoSaveGb] became [gb]: what the
  /// question before it says.
  Future<int> autoSaveOver(int gb) =>
      ref.read(downloadServiceProvider.notifier).autoSaveOver(gb);

  // ─── Clear (aggregate + per-server) ───────────────────────────────────────

  /// Invalidates every layer that could still hold a reference to an
  /// artwork file we've just deleted from disk.
  ///
  /// **Order matters**: bump the generation FIRST so that even if any
  /// of the steps below take a microtask to propagate, the family's
  /// `ref.watch(imageCacheGenerationProvider)` (inside `artworkPath`)
  /// already observes the new value and triggers re-resolution. Then
  /// invalidate Riverpod and wipe Flutter's image cache for belt-and-
  /// suspenders.
  ///
  /// 1. **Generation bump** — `artworkPathProvider` watches this
  ///    counter explicitly, so a bump forces re-evaluation of every
  ///    live family entry. Re-evaluation re-reads the disk (now
  ///    empty), calls `getOrFetch` to re-fetch + write the JPEG, and
  ///    resolves to the (same) sharded path. `artworkBytesProvider`
  ///    follows with a new buffer, which is the image cache's key, so the
  ///    stale decoded bitmap is not served.
  ///
  /// 2. **`artworkPathProvider` invalidate** — redundant with (1)
  ///    under normal operation but cheap, and protects against future
  ///    refactors that might silently sever the `imageCacheGeneration`
  ///    watch.
  ///
  /// 3. **`imageCache.clear()` + `clearLiveImages()`** — drops
  ///    Flutter's in-memory bitmap LRU and evicts bitmaps still
  ///    pinned to mounted widgets.
  ///
  /// 4. **`coverColorProvider`** watches `artworkBytesProvider`, so it
  ///    follows by itself.
  ///
  /// 5. **`MusicService` is untouched** — the next `getOrFetch` will
  ///    re-fetch and write a fresh file at the same sharded path.
  void _invalidateArtworkConsumers() => _dropArtwork(ref);

  Future<void> clearImages() async {
    try {
      // Wipe every registered server's artwork dir via the wrapper API,
      // which deletes and invalidates the known dirs in one shot. Without
      // the second step the next write skips the mkdir and fails, and the
      // cover stays a placeholder.
      await ServerStoragePaths.wipeArtworkForServers(_servers());
    } catch (_) {
      // A platform without that root has no covers.
    }

    // Drop the in-memory + persistent negative cache so the next
    // render re-attempts every item — the cache files we just deleted
    // include entries that may have been the sole reason they were
    // memoised in `_noArtwork`.
    ArtworkCacheService.forgetMissing();
    _invalidateArtworkConsumers();
    ref.invalidate(coversUsageProvider);
  }

  /// Per-server image cache wipe, for the image cache page.
  Future<void> clearImagesForServer(String serverId) async {
    // Single wrapper does delete + invalidateKnownDirs together — no
    // way to forget the second step. See `clearImages` rationale.
    final ok = await ServerStoragePaths.wipeArtworkForServer(serverId);
    if (!ok) {
      debugPrint(
        'CacheController: wipeArtworkForServer($serverId) reported failure',
      );
    }
    // Drop only this server's negative-cache entries — other servers'
    // memory is unrelated and shouldn't be invalidated here.
    ArtworkCacheService.forgetMissing(serverId: serverId);
    // Provider-family invalidate is necessarily whole-family (Riverpod
    // doesn't expose "invalidate where arg matches predicate"). Cost
    // is cheap: re-evaluation cache-hits surviving servers' files.
    _invalidateArtworkConsumers();
    ref.invalidate(coversUsageProvider);
  }

  /// Deletes every download of every server.
  Future<void> clearOffline() async {
    // First what is still arriving, or it would land after the wipe.
    await ref.read(downloadServiceProvider.notifier).stopAll();
    for (final id in _servers()) {
      await _wipe(id);
    }
  }

  /// Deletes the downloads of one server, whichever is in use.
  Future<void> clearOfflineForServer(String serverId) async {
    await ref
        .read(downloadServiceProvider.notifier)
        .stopAll(serverId: serverId);
    await _wipe(serverId);
  }

  /// Deletes the folders of [serverId]'s songs and of their covers, whatever is
  /// in them, and any legacy JSON sidecar (`LegacyDownloadsImport.fileNames`),
  /// which would bring the songs back. The other files of the server stay. A
  /// song whose file is held by the system stays in the index too.
  Future<void> _wipe(String serverId) async {
    final failures = <FileSystemException>[];
    try {
      final dir = Directory(
        '${(await ServerStoragePaths.persistentRoot()).path}/$serverId',
      );
      if (await dir.exists()) {
        await for (final entry in dir.list(followLinks: false)) {
          final name = entry.path.split(Platform.pathSeparator).last;
          if (entry is Directory
              ? ServerStoragePaths.isSongShard(name) ||
                    name == ServerStoragePaths.offlineCoversDirName
              : LegacyDownloadsImport.fileNames.contains(name)) {
            failures.addAll(
              entry is Directory
                  ? await ServerStoragePaths.deleteTree(entry)
                  : await _delete(entry),
            );
          }
        }
      }
    } on FileSystemException catch (e) {
      failures.add(e);
    }
    // The folders may be memoised as existing.
    ServerStoragePaths.invalidateKnownDirsForServer(serverId);
    if (failures.isNotEmpty) {
      // One report for the whole wipe, not one per file.
      ErrorReporter.report(
        failures.first,
        null,
        source: 'cache',
        context: 'wiping the downloads: ${failures.length} files not deleted',
      );
    }
    final downloads = ref.read(downloadServiceProvider.notifier);
    final keep = await downloads.songsAt(serverId, {
      for (final f in failures) ?f.path,
    });
    await downloads.clearMetadataForServer(serverId, keep: keep);
  }

  static Future<List<FileSystemException>> _delete(
    FileSystemEntity file,
  ) async {
    try {
      await file.delete();
      return const [];
    } on FileSystemException catch (e) {
      return [e];
    }
  }
}
