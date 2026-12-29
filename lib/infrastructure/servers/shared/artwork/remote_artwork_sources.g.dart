// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'remote_artwork_sources.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Artwork namespaces that are not the connected server, with the service
/// that fetches their covers.
///
/// Used for the listening room this device is a guest in. Its tracks carry
/// the host's ids, cached under the room's own namespace, and their covers
/// come from the host (`/art`), never from the guest's server — which would
/// look the ids up and find nothing, or worse, something else.
/// `artworkPathProvider` consults this when a ref's server is not the
/// active one; without an entry it answers null.

@ProviderFor(RemoteArtworkSources)
final remoteArtworkSourcesProvider = RemoteArtworkSourcesProvider._();

/// Artwork namespaces that are not the connected server, with the service
/// that fetches their covers.
///
/// Used for the listening room this device is a guest in. Its tracks carry
/// the host's ids, cached under the room's own namespace, and their covers
/// come from the host (`/art`), never from the guest's server — which would
/// look the ids up and find nothing, or worse, something else.
/// `artworkPathProvider` consults this when a ref's server is not the
/// active one; without an entry it answers null.
final class RemoteArtworkSourcesProvider
    extends $NotifierProvider<RemoteArtworkSources, Map<String, MusicService>> {
  /// Artwork namespaces that are not the connected server, with the service
  /// that fetches their covers.
  ///
  /// Used for the listening room this device is a guest in. Its tracks carry
  /// the host's ids, cached under the room's own namespace, and their covers
  /// come from the host (`/art`), never from the guest's server — which would
  /// look the ids up and find nothing, or worse, something else.
  /// `artworkPathProvider` consults this when a ref's server is not the
  /// active one; without an entry it answers null.
  RemoteArtworkSourcesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'remoteArtworkSourcesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$remoteArtworkSourcesHash();

  @$internal
  @override
  RemoteArtworkSources create() => RemoteArtworkSources();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, MusicService> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<String, MusicService>>(value),
    );
  }
}

String _$remoteArtworkSourcesHash() =>
    r'e079d94b7c89938db079735af6edb3d273f5e221';

/// Artwork namespaces that are not the connected server, with the service
/// that fetches their covers.
///
/// Used for the listening room this device is a guest in. Its tracks carry
/// the host's ids, cached under the room's own namespace, and their covers
/// come from the host (`/art`), never from the guest's server — which would
/// look the ids up and find nothing, or worse, something else.
/// `artworkPathProvider` consults this when a ref's server is not the
/// active one; without an entry it answers null.

abstract class _$RemoteArtworkSources
    extends $Notifier<Map<String, MusicService>> {
  Map<String, MusicService> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<Map<String, MusicService>, Map<String, MusicService>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Map<String, MusicService>, Map<String, MusicService>>,
              Map<String, MusicService>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
