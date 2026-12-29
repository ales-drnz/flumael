// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'artwork_path_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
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

@ProviderFor(artworkPath)
final artworkPathProvider = ArtworkPathFamily._();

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

final class ArtworkPathProvider
    extends $FunctionalProvider<AsyncValue<String?>, String?, FutureOr<String?>>
    with $FutureModifier<String?>, $FutureProvider<String?> {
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
  ArtworkPathProvider._({
    required ArtworkPathFamily super.from,
    required ArtworkRef super.argument,
  }) : super(
         retry: null,
         name: r'artworkPathProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$artworkPathHash();

  @override
  String toString() {
    return r'artworkPathProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<String?> create(Ref ref) {
    final argument = this.argument as ArtworkRef;
    return artworkPath(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ArtworkPathProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$artworkPathHash() => r'6bc98cf9ac963f3a9c6c4b13718c1daeb0d1c1c1';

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

final class ArtworkPathFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<String?>, ArtworkRef> {
  ArtworkPathFamily._()
    : super(
        retry: null,
        name: r'artworkPathProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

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

  ArtworkPathProvider call(ArtworkRef artworkRef) =>
      ArtworkPathProvider._(argument: artworkRef, from: this);

  @override
  String toString() => r'artworkPathProvider';
}
