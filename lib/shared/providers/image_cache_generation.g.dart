// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'image_cache_generation.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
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

@ProviderFor(ImageCacheGeneration)
final imageCacheGenerationProvider = ImageCacheGenerationProvider._();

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
final class ImageCacheGenerationProvider
    extends $NotifierProvider<ImageCacheGeneration, int> {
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
  ImageCacheGenerationProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'imageCacheGenerationProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$imageCacheGenerationHash();

  @$internal
  @override
  ImageCacheGeneration create() => ImageCacheGeneration();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$imageCacheGenerationHash() =>
    r'8e282d1556360ae08de3793c3397a14cc9295813';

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

abstract class _$ImageCacheGeneration extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
