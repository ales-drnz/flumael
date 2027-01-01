// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'server_settings_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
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
