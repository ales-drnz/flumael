// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'server_settings_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Albums, artists and songs of the server in use, for the server card.
///
/// Null with no server. Only the active server can be counted — the
/// services answer for the one they are connected to. Re-counts when the
/// library changes, when an indexing run ends and now and then during one.

@ProviderFor(activeLibraryCounts)
final activeLibraryCountsProvider = ActiveLibraryCountsProvider._();

/// Albums, artists and songs of the server in use, for the server card.
///
/// Null with no server. Only the active server can be counted — the
/// services answer for the one they are connected to. Re-counts when the
/// library changes, when an indexing run ends and now and then during one.

final class ActiveLibraryCountsProvider
    extends
        $FunctionalProvider<
          AsyncValue<({int albums, int artists, int songs})?>,
          ({int albums, int artists, int songs})?,
          FutureOr<({int albums, int artists, int songs})?>
        >
    with
        $FutureModifier<({int albums, int artists, int songs})?>,
        $FutureProvider<({int albums, int artists, int songs})?> {
  /// Albums, artists and songs of the server in use, for the server card.
  ///
  /// Null with no server. Only the active server can be counted — the
  /// services answer for the one they are connected to. Re-counts when the
  /// library changes, when an indexing run ends and now and then during one.
  ActiveLibraryCountsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'activeLibraryCountsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$activeLibraryCountsHash();

  @$internal
  @override
  $FutureProviderElement<({int albums, int artists, int songs})?>
  $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<({int albums, int artists, int songs})?> create(Ref ref) {
    return activeLibraryCounts(ref);
  }
}

String _$activeLibraryCountsHash() =>
    r'c13f3e4683c986d98b349ae18bd2c5f1c9ad5268';

/// The libraries (Plex sections, Jellyfin views) of the server in use.
/// Empty for Samba and local folders, which have none.

@ProviderFor(activeLibraries)
final activeLibrariesProvider = ActiveLibrariesProvider._();

/// The libraries (Plex sections, Jellyfin views) of the server in use.
/// Empty for Samba and local folders, which have none.

final class ActiveLibrariesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MusicLibrary>>,
          List<MusicLibrary>,
          FutureOr<List<MusicLibrary>>
        >
    with
        $FutureModifier<List<MusicLibrary>>,
        $FutureProvider<List<MusicLibrary>> {
  /// The libraries (Plex sections, Jellyfin views) of the server in use.
  /// Empty for Samba and local folders, which have none.
  ActiveLibrariesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'activeLibrariesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$activeLibrariesHash();

  @$internal
  @override
  $FutureProviderElement<List<MusicLibrary>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<MusicLibrary>> create(Ref ref) {
    return activeLibraries(ref);
  }
}

String _$activeLibrariesHash() => r'83f628753cce36f8d70eb0758d7eeec87ebd9d71';
