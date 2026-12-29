import 'dart:io';

import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_path_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/shared/providers/keep_alive_for.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'artwork_bytes_provider.g.dart';

/// How long an artwork's bytes stay in memory after nothing watches them.
/// A cover is ~30–80 KB of JPEG, and a minute of fast scrolling passes over
/// thousands: together they stay under [idleArtworkMax].
/// Mutable only so tests need not wait a real minute.
@visibleForTesting
Duration artworkBytesGrace = const Duration(seconds: 60);

/// Resolves [artworkRef] to in-memory JPEG bytes by chaining off
/// `artworkPathProvider` and reading the resolved file from disk.
///
/// **Why this exists.** `Image.file` / `FileImage` are keyed by path
/// inside Flutter's global `imageCache` (`PaintingBinding.instance
/// .imageCache`). When the user clears artwork from settings:
///
///   1. We delete the file at `<cache>/<serverId>/<shard>/<id>.jpg`.
///   2. `getOrFetch` re-fetches and re-writes the SAME path.
///   3. `artworkPathProvider` resolves to the SAME `String`.
///
/// At step 3, Flutter's `imageCache` already has a `FileImage(path)`
/// entry pointing at the (now overwritten) bytes — but the cached
/// `ImageStreamCompleter` holds the previously-decoded bitmap. Even
/// `imageCache.clear()` + `clearLiveImages()` cannot fully evict it
/// while widgets remain mounted with `gaplessPlayback: true`, and
/// `ValueKey(path)` reuse means Flutter doesn't unmount the Image
/// element to force a fresh decode either.
///
/// Going through `Image.memory` solves this categorically:
///
/// - The cache key is the `Uint8List` identity, NOT the file path.
///   Each fresh `readAsBytes()` produces a new `Uint8List`, so
///   Flutter's cache always misses on the first decode and the
///   image rebuilds from the bytes we just handed it.
/// - Riverpod re-runs this provider whenever `artworkPathProvider`
///   re-emits (transitive watch via `.future`), and that re-runs
///   whenever `imageCacheGenerationProvider` bumps (declared watch
///   inside `artworkPath`).
///
/// Net effect: a clear-and-refetch ALWAYS produces a visibly fresh
/// image at the next consumer rebuild — no stale bitmap leak.
///
/// **Grace period.** The bytes outlive their last listener by
/// [artworkBytesGrace]. Without it a row scrolled off-screen would dispose
/// its entry, the scroll back would read the file into a *new* buffer, and —
/// since the buffer's identity is the cache key — Flutter would decode the
/// cover again and replay its fade. `ref.invalidate` and the generation bump
/// still rebuild the entry immediately, so a clear-and-refetch is
/// unaffected.
@riverpod
Future<Uint8List?> artworkBytes(Ref ref, ArtworkRef artworkRef) async {
  final idle = _IdleBytes(ref, keepAliveFor(ref, artworkBytesGrace));

  final path = await ref.watch(artworkPathProvider(artworkRef).future);
  if (path == null) return null;
  final bytes = await _read(path);
  idle.hold(bytes?.length ?? 0);
  return bytes;
}

/// The bytes of [artwork] for who needs them once and draws nothing. Listens
/// until they are there: a cover nobody listens to may be let go as it waits to
/// be fetched. In [container], since a provider's own subscriptions rest while
/// nobody listens to it.
Future<Uint8List?> readArtworkBytes(
  ProviderContainer container,
  ArtworkRef artwork,
) async {
  final sub = container.listen(artworkBytesProvider(artwork).future, (_, _) {});
  try {
    return await sub.read();
  } finally {
    sub.close();
  }
}

/// The most, in bytes, of the covers kept in their grace period: past it the
/// ones out of sight for longest go before their time.
@visibleForTesting
int idleArtworkMax = 32 << 20;

/// One cover's bytes while nothing watches them.
class _IdleBytes {
  _IdleBytes(Ref ref, this._link) {
    ref
      ..onCancel(() {
        _looked = false;
        _enter();
      })
      ..onResume(() {
        _looked = true;
        _leave();
      })
      ..onDispose(_leave);
  }

  /// Out of sight for longest first.
  static final _all = <_IdleBytes>{};
  static int _total = 0;

  final KeepAliveLink _link;
  bool _looked = true;
  int _size = 0;

  void hold(int size) {
    _size = size;
    if (!_looked) _enter();
  }

  void _enter() {
    if (_size == 0 || !_all.add(this)) return;
    _total += _size;
    while (_total > idleArtworkMax && _all.length > 1) {
      _all.first
        .._leave()
        .._link.close();
    }
  }

  void _leave() {
    if (_all.remove(this)) _total -= _size;
  }
}

/// The same cover kept large, for where one is drawn larger than the kept
/// size: null until it is there, and where there is none. What shows it has
/// [artworkBytesProvider]'s in the meantime.
@riverpod
Future<Uint8List?> largeArtworkBytes(Ref ref, ArtworkRef artwork) async {
  keepAliveFor(ref, artworkBytesGrace);
  final watch = ArtworkWatch(ref);
  // A blend is made at the kept size.
  if (artwork is! SingleArtworkRef) return null;
  // After the cover itself, whose change is this one's too.
  if (await ref.watch(artworkPathProvider(artwork).future) == null) return null;
  if (!ref.mounted) return null;
  final Object? service = ref.watch(currentServerIdProvider) == artwork.serverId
      ? ref.read(musicServiceProvider)
      : null;
  final path = await watch.run(
    () => ArtworkCacheService.getOrFetchLarge(
      service: service is LargeCovers ? service : null,
      serverId: artwork.serverId,
      itemId: artwork.itemId,
      version: artwork.version,
      wanted: watch.isLooked,
    ),
  );
  return path == null ? null : _read(path);
}

Future<Uint8List?> _read(String path) async {
  try {
    return await File(path).readAsBytes();
  } on PathNotFoundException {
    return null; // Evicted or cleared meanwhile.
  } catch (e, s) {
    ErrorReporter.reportOnce(
      e,
      s,
      source: 'artwork',
      key: 'read',
      context: 'reading cover $path',
    );
    return null;
  }
}
