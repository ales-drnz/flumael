import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_queue.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_retries.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/composite_artwork_blender.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/remote_artwork_sources.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/providers/image_cache_generation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'artwork_path_provider.g.dart';

/// Whether what a provider makes is looked at now. A cover scrolled away, or on
/// a page that is covered, is not, though its provider stays for a while. Make
/// it before the first `await`.
class ArtworkWatch {
  ArtworkWatch(this._ref) {
    _ref
      ..onCancel(() => _looked = false)
      ..onResume(() {
        _looked = true;
        _awake();
      })
      ..onDispose(() {
        _looked = false;
        _awake();
      });
  }

  final Ref _ref;
  bool _looked = true;
  Completer<void>? _back;

  /// What to do when it is looked at again.
  void Function()? onBack;

  bool isLooked() => _looked;

  void _awake() {
    _back?.complete();
    _back = null;
    if (_looked) onBack?.call();
  }

  /// Runs [request], and once more each time it was let go because nobody
  /// looked and somebody does again. Null when the provider ended meanwhile.
  Future<T?> run<T>(Future<T> Function() request) async {
    while (_ref.mounted) {
      try {
        return await request();
      } on ArtworkNotWanted {
        if (!_looked && _ref.mounted) await (_back ??= Completer()).future;
      }
    }
    return null;
  }
}

/// Resolves the on-disk path of the artwork JPEG for [artworkRef].
///
/// Two shapes:
///
/// **Single** (`ArtworkRef`):
/// 1. Cache hit → returns the path immediately.
/// 2. Cache miss + active server matches → [ArtworkCacheService.getOrFetch]
///    runs the unified fetch (HTTP for Plex/Jellyfin, binary tag
///    extraction for SMB/Local) and saves the compressed JPEG.
/// 3. Cache miss + active server doesn't match → returns null
///    (cache-only mode for items belonging to disconnected servers).
///
/// **Composite** (`CompositeArtworkRef`):
/// 1. Composite cache hit → returns the blended path.
/// 2. Otherwise resolves each source via NESTED `artworkPathProvider`
///    watches (recursive — sources are themselves single ArtworkRefs
///    which go through the single-item logic above), then hands the
///    resulting file paths to [CompositeArtworkBlender] which blends
///    them into a 2x2 grid at `<cache>/<serverId>/composites/`.
///
/// Riverpod's family caches one [Future] per distinct [ArtworkRef], so
/// N widgets requesting the same artwork share a single resolution.
/// Nested resolution for composites means source bytes are shared
/// across the regular tile rendering AND the composite — no double
/// fetch when an album appears both in a list AND as a composite tile.
@riverpod
Future<String?> artworkPath(Ref ref, ArtworkRef artworkRef) async {
  final watch = ArtworkWatch(ref);
  ref.watch(imageCacheGenerationProvider);
  return switch (artworkRef) {
    CompositeArtworkRef() => _resolveComposite(ref, artworkRef),
    SingleArtworkRef() => _resolveSingle(ref, artworkRef, watch),
  };
}

Future<String?> _resolveSingle(
  Ref ref,
  SingleArtworkRef artworkRef,
  ArtworkWatch watch,
) async {
  final cached = await ArtworkCacheService.cachedEntry(
    serverId: artworkRef.serverId,
    itemId: artworkRef.itemId,
    version: artworkRef.version,
  );
  if (cached != null && !cached.outdated) return cached.path;

  // An outdated file — the server's cover changed since it was fetched
  // (`SingleArtworkRef.version`) — goes straight to the fetch below, which
  // replaces it at the same path; it is still what is shown when there is
  // nothing to fetch from.
  final outdated = cached?.path;
  if (outdated == null) {
    // A downloaded album's cover is kept beside its audio, outside the
    // evictable cache: it is what an offline queue, the lock screen and the
    // Downloads pages show with no server to fetch from.
    final offline = await ServerStoragePaths.existingOfflineCoverPath(
      artworkRef.serverId,
      artworkRef.itemId,
    );
    if (offline != null) return offline;

    if (await ArtworkCacheService.isKnownMissing(
      serverId: artworkRef.serverId,
      itemId: artworkRef.itemId,
      version: artworkRef.version,
    )) {
      return null;
    }
  }
  if (!ref.mounted) return null;

  final activeServerId = ref.watch(currentServerIdProvider);
  final MusicService service;
  if (activeServerId != artworkRef.serverId) {
    // A listening room's covers come from its host (see
    // remoteArtworkSourcesProvider); any other server's are only served
    // from disk.
    final remote = ref.watch(remoteArtworkSourcesProvider)[artworkRef.serverId];
    if (remote == null) return outdated;
    service = remote;
  } else {
    service = ref.read(musicServiceProvider);
  }
  Future<CoverAnswer> ask() => ArtworkCacheService.ask(
    service: service,
    serverId: artworkRef.serverId,
    itemId: artworkRef.itemId,
    albumId: artworkRef.albumId,
    version: artworkRef.version,
    wanted: watch.isLooked,
  );
  final retries = ref.read(artworkRetriesProvider);
  final answer = await watch.run(ask);
  if (answer == null || !ref.mounted) return answer?.path;
  final path = answer.path;
  if (!answer.passing) {
    if (path != null) retries.answered(artworkRef.serverId);
    if (outdated != null && path != null) _refreshUnversioned(ref, artworkRef);
    return path;
  }

  // It did not come for now: what there is stays, and it is asked for again
  // behind it.
  final retry = ArtworkRetry(
    serverId: artworkRef.serverId,
    wanted: watch.isLooked,
    again: () async {
      try {
        final now = await ask();
        if (now.passing) return false;
        if (ref.mounted && (now.path != null || path != null)) {
          if (outdated != null) _refreshUnversioned(ref, artworkRef);
          ref.invalidateSelf();
        }
        return true;
      } on ArtworkNotWanted {
        return false;
      }
    },
  );
  retries.add(retry);
  watch.onBack = retry.wake;
  ref.onDispose(retry.close);
  return path;
}

/// After [artworkRef]'s outdated file was replaced, rebuilds the entry for
/// the same cover with no version — what composites and the For You
/// strips ask for (`ArtworkRef(serverId, itemId)`). It holds
/// the old bytes and, with no version, would never look again. Entries with
/// another version follow their own ref. Deferred: an entry cannot
/// invalidate a sibling while it is being built.
void _refreshUnversioned(Ref ref, SingleArtworkRef artworkRef) {
  final unversioned = ArtworkRef(
    serverId: artworkRef.serverId,
    itemId: artworkRef.itemId,
  );
  if (unversioned == artworkRef) return;
  Future(() {
    if (ref.mounted) ref.invalidate(artworkPathProvider(unversioned));
  });
}

Future<String?> _resolveComposite(
  Ref ref,
  CompositeArtworkRef composite,
) async {
  // Fast path: composite already blended.
  final cached = await CompositeArtworkBlender.cachedPath(
    serverId: composite.serverId,
    compositeId: composite.compositeId,
  );
  if (cached != null) return cached;

  // Found to have nothing to blend a moment ago (see
  // `CompositeArtworkBlender.isKnownMissing`).
  if (CompositeArtworkBlender.isKnownMissing(
    serverId: composite.serverId,
    compositeId: composite.compositeId,
  )) {
    return null;
  }

  // Resolve each source through the unified pipeline. `ref.watch` so
  // that if any source becomes available later, the composite
  // automatically re-renders. Each source goes through the same family
  // — multiple composites sharing the same source pay the resolution
  // only once.
  final sourcePathFutures = composite.sourceItemIds.take(4).map((id) {
    return ref.watch(
      artworkPathProvider(
        ArtworkRef(serverId: composite.serverId, itemId: id),
      ).future,
    );
  });
  final sourceIds = composite.sourceItemIds.take(4).toList();
  final sourcePaths = await Future.wait(sourcePathFutures);
  final validPaths = sourcePaths.whereType<String>().toList();
  if (validPaths.isEmpty) {
    // Remembered only when every source is a confirmed "no cover". A
    // source that came back null for a transient reason (a timeout, a
    // server not in use) is not in the negative cache, and the next render
    // must try again.
    var confirmed = true;
    for (final id in sourceIds) {
      if (!await ArtworkCacheService.isKnownMissing(
        serverId: composite.serverId,
        itemId: id,
      )) {
        confirmed = false;
        break;
      }
    }
    if (confirmed) {
      CompositeArtworkBlender.recordMissing(
        serverId: composite.serverId,
        compositeId: composite.compositeId,
      );
    }
    return null;
  }

  return CompositeArtworkBlender.generateAndSave(
    serverId: composite.serverId,
    compositeId: composite.compositeId,
    sourcePaths: validPaths,
  );
}
