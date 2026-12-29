import 'package:flumael/infrastructure/servers/shared/artwork/artwork_path_provider.dart';
import 'package:flumael/shared/providers/entity_optimistic_state.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/genre_covers.dart';
import 'package:flumael/shared/providers/library_cache.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

/// Callback shape compatible with both `Ref.invalidate` and
/// `WidgetRef.invalidate`, so the same list of providers can be reused from
/// Riverpod notifiers and from widgets.
typedef InvalidateFn = void Function(ProviderOrFamily provider);

/// Invalidates every provider whose cached value depends on **which** music
/// service is active. Call this after switching server, disconnecting, or
/// removing the current server — anything that makes the previously cached
/// entities belong to a database the app is no longer reading from.
///
/// Includes user-scoped overrides (favorites, name edits, deletions) because
/// they are server-scoped in this app: a new server starts with a clean set.
void invalidateCachesAfterServerSwitch(InvalidateFn invalidate) {
  // Server-scoped user overrides.
  invalidate(favoritesRepositoryProvider);
  invalidate(deletedEntityIdsProvider);
  invalidate(nameOverridesProvider);

  // Artwork resolution: every cached `artworkPathProvider(ArtworkRef)` entry,
  // or a removed server's items would keep a path to files that are gone.
  // Invalidating the whole family is cheap: resolving again finds the other
  // servers' files on disk.
  invalidate(artworkPathProvider);

  // Shared data caches — also cleared on re-index.
  invalidateMusicDataCaches(invalidate);
}

/// Invalidates every provider that caches data read from the music service.
/// Call this after re-indexing finishes or on pull-to-refresh — the service
/// instance stays the same but the underlying database has been rewritten,
/// so nothing in the provider graph would rebuild on its own.
///
/// Does **not** touch user overrides — those are preserved across re-index.
///
/// Invalidating a family (without an argument) drops every cached instance
/// in one call, so consumers with differing arguments (e.g. `limit: 21` vs
/// `limit: 10`) don't drift between their widgets and this helper.
void invalidateMusicDataCaches(InvalidateFn invalidate) {
  // Library.
  invalidate(libraryScreenCacheProvider);
  invalidate(libraryMutationSignalProvider);

  // Home and For You: the features' own caches, registered by
  // `registerFeatureDataCaches` (lib/views/feature_data_caches.dart).
  for (final provider in FeatureDataCaches.registered) {
    invalidate(provider);
  }

  // Detail-view entity and track families.
  invalidate(serverItemProvider);
  invalidate(itemEntityProvider);
  invalidate(albumTracksProvider);
  invalidate(playlistTracksProvider);
  invalidate(genreCoverProvider);
}

/// The caches of the features (`lib/views`: Home's sections, For You) that
/// hold data read from the music service, for [invalidateMusicDataCaches].
///
/// `lib/shared` and `lib/infrastructure` may not import `lib/views`
/// (`test/layering_test.dart`), and `MusicServiceController` has to clear
/// them on a server switch, so the features hand their list in:
/// `registerFeatureDataCaches()` runs from `main()`, and again from every
/// feature-side call (`invalidateAllMusicDataCaches`), so a test that never
/// ran `main()` still clears them from Home or the shell.
abstract final class FeatureDataCaches {
  static final List<ProviderOrFamily> _registered = [];

  /// The providers registered so far, in registration order.
  static List<ProviderOrFamily> get registered =>
      List.unmodifiable(_registered);

  /// Adds [providers]; one already registered is not added twice.
  static void register(Iterable<ProviderOrFamily> providers) {
    for (final provider in providers) {
      if (!_registered.contains(provider)) _registered.add(provider);
    }
  }

  static final List<ProviderOrFamily> _live = [];

  /// The registered caches a library change heard from the server
  /// refreshes (`liveLibraryUpdatesProvider`): Home's lists — cheap, and
  /// what a change shows in. Not For You's feed, which is rebuilt on its
  /// own schedule (a rebuild costs server round trips and reshuffles the
  /// cards).
  static List<ProviderOrFamily> get live => List.unmodifiable(_live);

  /// Adds [providers] to [live] (and to [registered]).
  static void registerLive(Iterable<ProviderOrFamily> providers) {
    register(providers);
    for (final provider in providers) {
      if (!_live.contains(provider)) _live.add(provider);
    }
  }
}
