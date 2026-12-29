import 'dart:async';

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/library_changes.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_address_provider.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/infrastructure/servers/shared/library_change_feed.dart';
import 'package:flumael/shared/providers/cache_invalidation.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/library_cache.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How long changes heard from the server are gathered before they are
/// applied (`LibraryChangeFeed.window`).
@visibleForTesting
Duration liveLibraryWindow = const Duration(seconds: 1);

/// Follows the server's change notifications while the library in use is
/// a [LiveLibrary] (Plex, Jellyfin), so a change made on another device —
/// an edit, a favourite, a play, an album added — shows without a refresh.
/// Watched by the shell (`AppNavigation`).
///
/// It is rebuilt — closing the socket and opening the next one — whenever
/// `catalogueServiceProvider` changes: a server switch, a disconnect (the
/// service becomes `NullMusicService`), entering or leaving a listening
/// room's library. **Nothing in room mode**: the library there is the
/// host's (`RoomLibraryService` is not a [LiveLibrary]), and the user's
/// own server's changes concern pages that are not shown.
///
/// Changes are batched about a second ([liveLibraryWindow]) and the
/// socket reconnected with a backoff when it drops ([LibraryChangeFeed]);
/// what each batch does is [applyLibraryChange].
final liveLibraryUpdatesProvider = Provider<void>((ref) {
  final Object service = ref.watch(catalogueServiceProvider);
  if (service is! LiveLibrary) return;
  if (service case MusicService(isAuthenticated: false)) return;
  final feed = LibraryChangeFeed(
    service.libraryChanges,
    window: liveLibraryWindow,
    // The server being unreachable is not news; anything else is reported
    // once per session.
    onError: (e, s) {
      if (isNetworkFailure(e)) return;
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'server',
        key: 'live-updates',
        context: 'library notifications',
      );
    },
  );
  final sub = feed.changes.listen((change) {
    applyLibraryChange(
      ref.invalidate,
      change,
      favourites: ref.read(favoritesRepositoryProvider.notifier),
      lists: ref.read(libraryLiveRevisionProvider.notifier),
      items: ref.read(libraryLiveChangesProvider.notifier),
    );
    // The chosen part of the library is a copy of its own.
    unawaited(
      ref.read(collectionProvider.notifier).serverChanged({
        ...change.updated,
        ...change.userData,
      }, lists: change.listsChanged),
    );
    unawaited(ref.read(pinsProvider.notifier).serverChanged(change.updated));
  });
  // At another address: the socket is still at the one before.
  ref.listen(serverAddressProvider, (before, now) {
    if (before != null && now != null) feed.reopen();
  });
  ref.onDispose(() {
    unawaited(sub.cancel());
    unawaited(feed.close());
  });
  feed.start();
});

/// Drops the Library's kept lists when what was chosen for it changes, or what
/// follows from it is read: a list of it on screen, or on Home, listens by
/// itself, and a page of the server's own is not another. Watched by the shell
/// (`AppNavigation`).
final collectionListsProvider = Provider<void>((ref) {
  ref.listen(collectionRevisionProvider, (_, _) {
    if (ref.read(collectionProvider).on) {
      ref.invalidate(libraryScreenCacheProvider);
    }
  });
  // A share or a folder was walked: its artists may have more.
  ref.listen(
    localIndexingProvider.select((s) => s.revision),
    (_, _) => unawaited(
      ref
          .read(collectionProvider.notifier)
          .serverChanged(const {}, lists: true, settled: true),
    ),
  );
});

/// Bumped when a library change makes the lists out of date (items added
/// or removed, a scan ended). The Library's list screens refresh on it
/// (`listenLibraryRefresh`).
final libraryLiveRevisionProvider = NotifierProvider<LibraryLiveRevision, int>(
  LibraryLiveRevision.new,
);

class LibraryLiveRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

/// The last batch of server changes, for an open page that holds a list
/// of its own and must be told which items changed — an album's or a
/// playlist's track list (`LiveTrackList`), whose tracks the change may
/// name rather than the album or playlist itself. Null until the first
/// batch; each batch is a new [LibraryLiveEvent], so the same change heard
/// twice notifies twice.
///
/// Published by [applyLibraryChange] **after** its invalidations, so a
/// listener that reads the track list again reads it from the server.
final libraryLiveChangesProvider =
    NotifierProvider<LibraryLiveChanges, LibraryLiveEvent?>(
      LibraryLiveChanges.new,
    );

/// One batch of [LibraryChange] as [libraryLiveChangesProvider] hands it
/// out: [sequence] tells two equal batches apart.
@immutable
final class LibraryLiveEvent {
  const LibraryLiveEvent(this.sequence, this.change);

  final int sequence;
  final LibraryChange change;

  @override
  bool operator ==(Object other) =>
      other is LibraryLiveEvent &&
      other.sequence == sequence &&
      other.change == change;

  @override
  int get hashCode => Object.hash(sequence, change);
}

class LibraryLiveChanges extends Notifier<LibraryLiveEvent?> {
  @override
  LibraryLiveEvent? build() => null;

  void publish(LibraryChange change) =>
      state = LibraryLiveEvent((state?.sequence ?? 0) + 1, change);
}

/// What one batch of server changes refreshes — only what it concerns:
/// - every item named (updated, removed, its user data): its
///   `serverItemProvider` (the detail page's header, favourite and
///   counts), and its album's or playlist's track list;
/// - the Library's screen cache (lists kept for the next visit) and
///   Home's lists ([FeatureDataCaches.live]) — never For You's feed;
/// - a favourite flag the server sent: the favourites overlay gives way
///   to it ([FavoritesRepository.applyServerFavorite]);
/// - lists out of date: the open list screens refresh
///   ([libraryLiveRevisionProvider]);
/// - and last, the batch goes to the open pages that hold a list of their
///   own ([libraryLiveChangesProvider]).
void applyLibraryChange(
  InvalidateFn invalidate,
  LibraryChange change, {
  required FavoritesRepository favourites,
  required LibraryLiveRevision lists,
  required LibraryLiveChanges items,
}) {
  if (change.isEmpty) return;
  for (final id in {...change.updated, ...change.removed, ...change.userData}) {
    invalidate(serverItemProvider(id));
    invalidate(albumTracksProvider(id));
    invalidate(playlistTracksProvider(id));
  }
  invalidate(libraryScreenCacheProvider);
  for (final provider in FeatureDataCaches.live) {
    invalidate(provider);
  }
  change.favourites.forEach(favourites.applyServerFavorite);
  if (change.listsChanged) lists.bump();
  items.publish(change);
}
