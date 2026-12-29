import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'image_cache_generation.g.dart';

/// Monotonic counter bumped every time the on-disk artwork cache is
/// cleared or wiped (per-server or aggregate). Watched by
/// [artworkPathProvider] (declared dependency, NOT a side effect)
/// so a `bump()` deterministically forces the family to re-evaluate
/// at every cached entry.
///
/// **Why it can't be replaced by a plain `ref.invalidate`.** An invalidation
/// schedules the rebuild, and a consumer that subscribes to the family before
/// it runs (a widget inserted in the tree at the moment of the wipe) can read
/// the previous cached value. Declaring `imageCacheGenerationProvider` as an
/// upstream dependency makes the edge **part of the provider graph**: any read
/// of `artworkPathProvider` AFTER the bump observes the new generation,
/// regardless of subscription timing.
///
/// **Why the additional layers exist.** `_invalidateArtworkConsumers`
/// in `CacheController` runs FOUR steps in sequence:
/// 1. `bump()` (this provider)            — primary mechanism
/// 2. `invalidate(artworkBytesProvider)`  — drops cached `Uint8List`
/// 3. `invalidate(artworkPathProvider)`   — belt-and-suspenders
/// 4. `imageCache.clear()` + `clearLiveImages()` — Flutter's bitmap
///    LRU + live-attached completer cache
///
/// Each layer defends against a different failure mode. (1) is the
/// primary mechanism (described above). (2) drops bytes synchronously
/// so a consumer that already had the bytes Future doesn't keep its
/// stale buffer alive in a captured local. (3) is defensive — it
/// catches the rare case where the path provider hasn't yet observed
/// the generation bump (e.g. an in-flight resolution started before
/// the bump landed). (4) is needed because `ArtworkImage` renders via
/// `Image.memory(bytes)` and Flutter's `imageCache` keys decoded
/// bitmaps by `Uint8List` identity — clearing it isn't strictly
/// required since fresh `File.readAsBytes()` produces a new buffer
/// every time, but `clearLiveImages()` ensures any widget still
/// holding a previous bytes reference releases its decoded bitmap
/// instead of waiting for GC.
///
/// `keepAlive: true` because UI consumers come and go but the generation must
/// persist across navigation: a counter that starts again could answer a number
/// already seen, and a rewritten cover would not read as newer.
@Riverpod(keepAlive: true)
class ImageCacheGeneration extends _$ImageCacheGeneration {
  @override
  int build() => 0;

  /// Increment the generation. Called only from
  /// `CacheController._invalidateArtworkConsumers()` after every
  /// disk wipe (per-server clear, aggregate clear, server removal).
  /// Don't call from elsewhere — bumping without an actual disk
  /// change forces every mounted artwork widget to re-decode for
  /// no reason.
  void bump() => state = state + 1;
}
