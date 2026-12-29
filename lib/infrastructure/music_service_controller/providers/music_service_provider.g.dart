// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'music_service_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The id of the user's own active server, or null when none is selected
/// — whatever library the app is browsing.
///
/// Read this, not [currentServerIdProvider], for what belongs to the user:
/// downloads, the listening history (`PlayEvents`), For You, the settings'
/// server pages, a room this device hosts. While a guest browses a room
/// host's library ("room mode") the two differ.
///
/// Re-evaluates on every controller state change (cheap), but chains
/// downstream rebuilds via Riverpod's identity dedup — consumers only
/// rebuild when the resolved id actually changes (`String?` equality).

@ProviderFor(ownServerId)
final ownServerIdProvider = OwnServerIdProvider._();

/// The id of the user's own active server, or null when none is selected
/// — whatever library the app is browsing.
///
/// Read this, not [currentServerIdProvider], for what belongs to the user:
/// downloads, the listening history (`PlayEvents`), For You, the settings'
/// server pages, a room this device hosts. While a guest browses a room
/// host's library ("room mode") the two differ.
///
/// Re-evaluates on every controller state change (cheap), but chains
/// downstream rebuilds via Riverpod's identity dedup — consumers only
/// rebuild when the resolved id actually changes (`String?` equality).

final class OwnServerIdProvider
    extends $FunctionalProvider<String?, String?, String?>
    with $Provider<String?> {
  /// The id of the user's own active server, or null when none is selected
  /// — whatever library the app is browsing.
  ///
  /// Read this, not [currentServerIdProvider], for what belongs to the user:
  /// downloads, the listening history (`PlayEvents`), For You, the settings'
  /// server pages, a room this device hosts. While a guest browses a room
  /// host's library ("room mode") the two differ.
  ///
  /// Re-evaluates on every controller state change (cheap), but chains
  /// downstream rebuilds via Riverpod's identity dedup — consumers only
  /// rebuild when the resolved id actually changes (`String?` equality).
  OwnServerIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ownServerIdProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ownServerIdHash();

  @$internal
  @override
  $ProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String? create(Ref ref) {
    return ownServerId(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$ownServerIdHash() => r'55ab02c3d61d2629538ad58edf401256be7a85a5';

/// The user's own active `MusicService` (`NullMusicService` when none is
/// selected), whatever library the app is browsing. See [ownServerId].
/// The controller invalidates it when it reconnects to the same server,
/// whose id stays and whose service does not.

@ProviderFor(ownMusicService)
final ownMusicServiceProvider = OwnMusicServiceProvider._();

/// The user's own active `MusicService` (`NullMusicService` when none is
/// selected), whatever library the app is browsing. See [ownServerId].
/// The controller invalidates it when it reconnects to the same server,
/// whose id stays and whose service does not.

final class OwnMusicServiceProvider
    extends $FunctionalProvider<MusicService, MusicService, MusicService>
    with $Provider<MusicService> {
  /// The user's own active `MusicService` (`NullMusicService` when none is
  /// selected), whatever library the app is browsing. See [ownServerId].
  /// The controller invalidates it when it reconnects to the same server,
  /// whose id stays and whose service does not.
  OwnMusicServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ownMusicServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ownMusicServiceHash();

  @$internal
  @override
  $ProviderElement<MusicService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  MusicService create(Ref ref) {
    return ownMusicService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MusicService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MusicService>(value),
    );
  }
}

String _$ownMusicServiceHash() => r'996c82e426463b73b9a396ac3bb273ccd9f5d151';

/// The id of the library the app is browsing: the user's active server, or
/// — while a guest browses a room host's library — that room's virtual id
/// (`RoomGuest.artworkNamespaceFor`, a UUID: per-server caches such as the
/// artwork directories stay apart, and the orphan sweep reaps them).
///
/// Used by widgets that want to construct an [ArtworkRef] without digging
/// into the controller's nested state. Consumers only rebuild when the
/// resolved id actually changes (`String?` equality). `keepAlive: true` so
/// widgets coming and going don't re-allocate the provider on each mount.

@ProviderFor(currentServerId)
final currentServerIdProvider = CurrentServerIdProvider._();

/// The id of the library the app is browsing: the user's active server, or
/// — while a guest browses a room host's library — that room's virtual id
/// (`RoomGuest.artworkNamespaceFor`, a UUID: per-server caches such as the
/// artwork directories stay apart, and the orphan sweep reaps them).
///
/// Used by widgets that want to construct an [ArtworkRef] without digging
/// into the controller's nested state. Consumers only rebuild when the
/// resolved id actually changes (`String?` equality). `keepAlive: true` so
/// widgets coming and going don't re-allocate the provider on each mount.

final class CurrentServerIdProvider
    extends $FunctionalProvider<String?, String?, String?>
    with $Provider<String?> {
  /// The id of the library the app is browsing: the user's active server, or
  /// — while a guest browses a room host's library — that room's virtual id
  /// (`RoomGuest.artworkNamespaceFor`, a UUID: per-server caches such as the
  /// artwork directories stay apart, and the orphan sweep reaps them).
  ///
  /// Used by widgets that want to construct an [ArtworkRef] without digging
  /// into the controller's nested state. Consumers only rebuild when the
  /// resolved id actually changes (`String?` equality). `keepAlive: true` so
  /// widgets coming and going don't re-allocate the provider on each mount.
  CurrentServerIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentServerIdProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentServerIdHash();

  @$internal
  @override
  $ProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String? create(Ref ref) {
    return currentServerId(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$currentServerIdHash() => r'dd2a95f14119d6c73b09c1b0ac6e42807d5295a7';

/// The Library the app shows: the active server's, with the favourites of this
/// device where they are kept here (`DeviceFavouritesLibrary`), only what was chosen of it
/// where the user wants that (`CollectionLibrary`), `NullMusicService` when
/// nothing is selected, or the room host's (`RoomLibraryService`, read-only)
/// in room mode. Re-emits when that changes, a reconnection to the same
/// server included, and not on every change of the configuration.
///
/// What looks beyond the Library reads [catalogueServiceProvider].

@ProviderFor(musicService)
final musicServiceProvider = MusicServiceProvider._();

/// The Library the app shows: the active server's, with the favourites of this
/// device where they are kept here (`DeviceFavouritesLibrary`), only what was chosen of it
/// where the user wants that (`CollectionLibrary`), `NullMusicService` when
/// nothing is selected, or the room host's (`RoomLibraryService`, read-only)
/// in room mode. Re-emits when that changes, a reconnection to the same
/// server included, and not on every change of the configuration.
///
/// What looks beyond the Library reads [catalogueServiceProvider].

final class MusicServiceProvider
    extends $FunctionalProvider<MusicService, MusicService, MusicService>
    with $Provider<MusicService> {
  /// The Library the app shows: the active server's, with the favourites of this
  /// device where they are kept here (`DeviceFavouritesLibrary`), only what was chosen of it
  /// where the user wants that (`CollectionLibrary`), `NullMusicService` when
  /// nothing is selected, or the room host's (`RoomLibraryService`, read-only)
  /// in room mode. Re-emits when that changes, a reconnection to the same
  /// server included, and not on every change of the configuration.
  ///
  /// What looks beyond the Library reads [catalogueServiceProvider].
  MusicServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'musicServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$musicServiceHash();

  @$internal
  @override
  $ProviderElement<MusicService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  MusicService create(Ref ref) {
    return musicService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MusicService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MusicService>(value),
    );
  }
}

String _$musicServiceHash() => r'aa3e1e8b6433a059a3ca7bcd312702035e838868';

/// All there is where the app is browsing, whatever was chosen for the
/// Library: the search, the pages opened from it, and what is asked for a
/// role (`LiveLibrary`). The room host's library in room mode.

@ProviderFor(catalogueService)
final catalogueServiceProvider = CatalogueServiceProvider._();

/// All there is where the app is browsing, whatever was chosen for the
/// Library: the search, the pages opened from it, and what is asked for a
/// role (`LiveLibrary`). The room host's library in room mode.

final class CatalogueServiceProvider
    extends $FunctionalProvider<MusicService, MusicService, MusicService>
    with $Provider<MusicService> {
  /// All there is where the app is browsing, whatever was chosen for the
  /// Library: the search, the pages opened from it, and what is asked for a
  /// role (`LiveLibrary`). The room host's library in room mode.
  CatalogueServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'catalogueServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$catalogueServiceHash();

  @$internal
  @override
  $ProviderElement<MusicService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  MusicService create(Ref ref) {
    return catalogueService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MusicService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MusicService>(value),
    );
  }
}

String _$catalogueServiceHash() => r'd53c3890099d7458211f75fde0a0c67cce3fcf6f';

/// Whether the Library shows only what was chosen, and things can be added to
/// it here: never on a room host's.

@ProviderFor(collecting)
final collectingProvider = CollectingProvider._();

/// Whether the Library shows only what was chosen, and things can be added to
/// it here: never on a room host's.

final class CollectingProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the Library shows only what was chosen, and things can be added to
  /// it here: never on a room host's.
  CollectingProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'collectingProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$collectingHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return collecting(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$collectingHash() => r'e760b7478b3d9dce76c65b301de96363d703d820';

@ProviderFor(isAuthenticated)
final isAuthenticatedProvider = IsAuthenticatedProvider._();

final class IsAuthenticatedProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  IsAuthenticatedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'isAuthenticatedProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$isAuthenticatedHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return isAuthenticated(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$isAuthenticatedHash() => r'fe91c610d0096d5ecf965b086d05d67de065bc18';
