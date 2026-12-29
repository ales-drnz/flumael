// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'artwork_bytes_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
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

@ProviderFor(artworkBytes)
final artworkBytesProvider = ArtworkBytesFamily._();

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

final class ArtworkBytesProvider
    extends
        $FunctionalProvider<
          AsyncValue<Uint8List?>,
          Uint8List?,
          FutureOr<Uint8List?>
        >
    with $FutureModifier<Uint8List?>, $FutureProvider<Uint8List?> {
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
  ArtworkBytesProvider._({
    required ArtworkBytesFamily super.from,
    required ArtworkRef super.argument,
  }) : super(
         retry: null,
         name: r'artworkBytesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$artworkBytesHash();

  @override
  String toString() {
    return r'artworkBytesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Uint8List?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Uint8List?> create(Ref ref) {
    final argument = this.argument as ArtworkRef;
    return artworkBytes(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ArtworkBytesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$artworkBytesHash() => r'10af66fa0e7dfc04a899b0550fe0465e72b637b1';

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

final class ArtworkBytesFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Uint8List?>, ArtworkRef> {
  ArtworkBytesFamily._()
    : super(
        retry: null,
        name: r'artworkBytesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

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

  ArtworkBytesProvider call(ArtworkRef artworkRef) =>
      ArtworkBytesProvider._(argument: artworkRef, from: this);

  @override
  String toString() => r'artworkBytesProvider';
}

/// The same cover kept large, for where one is drawn larger than the kept
/// size: null until it is there, and where there is none. What shows it has
/// [artworkBytesProvider]'s in the meantime.

@ProviderFor(largeArtworkBytes)
final largeArtworkBytesProvider = LargeArtworkBytesFamily._();

/// The same cover kept large, for where one is drawn larger than the kept
/// size: null until it is there, and where there is none. What shows it has
/// [artworkBytesProvider]'s in the meantime.

final class LargeArtworkBytesProvider
    extends
        $FunctionalProvider<
          AsyncValue<Uint8List?>,
          Uint8List?,
          FutureOr<Uint8List?>
        >
    with $FutureModifier<Uint8List?>, $FutureProvider<Uint8List?> {
  /// The same cover kept large, for where one is drawn larger than the kept
  /// size: null until it is there, and where there is none. What shows it has
  /// [artworkBytesProvider]'s in the meantime.
  LargeArtworkBytesProvider._({
    required LargeArtworkBytesFamily super.from,
    required ArtworkRef super.argument,
  }) : super(
         retry: null,
         name: r'largeArtworkBytesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$largeArtworkBytesHash();

  @override
  String toString() {
    return r'largeArtworkBytesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Uint8List?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Uint8List?> create(Ref ref) {
    final argument = this.argument as ArtworkRef;
    return largeArtworkBytes(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is LargeArtworkBytesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$largeArtworkBytesHash() => r'c51bb820dbf2b0efd013228c60795806c8a759ed';

/// The same cover kept large, for where one is drawn larger than the kept
/// size: null until it is there, and where there is none. What shows it has
/// [artworkBytesProvider]'s in the meantime.

final class LargeArtworkBytesFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Uint8List?>, ArtworkRef> {
  LargeArtworkBytesFamily._()
    : super(
        retry: null,
        name: r'largeArtworkBytesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The same cover kept large, for where one is drawn larger than the kept
  /// size: null until it is there, and where there is none. What shows it has
  /// [artworkBytesProvider]'s in the meantime.

  LargeArtworkBytesProvider call(ArtworkRef artwork) =>
      LargeArtworkBytesProvider._(argument: artwork, from: this);

  @override
  String toString() => r'largeArtworkBytesProvider';
}
