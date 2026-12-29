import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/favourites/favourites_place.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'music_service_provider.g.dart';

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
@Riverpod(keepAlive: true)
String? ownServerId(Ref ref) {
  return ref.watch(musicServiceControllerProvider).value?.currentServer?.id;
}

/// The user's own active `MusicService` (`NullMusicService` when none is
/// selected), whatever library the app is browsing. See [ownServerId].
/// The controller invalidates it when it reconnects to the same server,
/// whose id stays and whose service does not.
@Riverpod(keepAlive: true)
MusicService ownMusicService(Ref ref) {
  ref.watch(ownServerIdProvider);
  final controller = ref.read(musicServiceControllerProvider.notifier);
  return controller.service ?? NullMusicService();
}

/// The id of the library the app is browsing: the user's active server, or
/// — while a guest browses a room host's library — that room's virtual id
/// (`RoomGuest.artworkNamespaceFor`, a UUID: per-server caches such as the
/// artwork directories stay apart, and the orphan sweep reaps them).
///
/// Used by widgets that want to construct an [ArtworkRef] without digging
/// into the controller's nested state. Consumers only rebuild when the
/// resolved id actually changes (`String?` equality). `keepAlive: true` so
/// widgets coming and going don't re-allocate the provider on each mount.
@Riverpod(keepAlive: true)
String? currentServerId(Ref ref) {
  // Both watched, always: the own one stays current under room mode, so
  // switching back is immediate.
  final own = ref.watch(ownServerIdProvider);
  final room = ref.watch(activeRoomLibraryProvider.select((r) => r?.serverId));
  return room ?? own;
}

/// The Library the app shows: the active server's, with the favourites of this
/// device where they are kept here (`DeviceFavouritesLibrary`), only what was chosen of it
/// where the user wants that (`CollectionLibrary`), `NullMusicService` when
/// nothing is selected, or the room host's (`RoomLibraryService`, read-only)
/// in room mode. Re-emits when that changes, a reconnection to the same
/// server included, and not on every change of the configuration.
///
/// What looks beyond the Library reads [catalogueServiceProvider].
@Riverpod(keepAlive: true)
MusicService musicService(Ref ref) {
  final own = ref.watch(favouritingServiceProvider);
  final chosen = ref.watch(collectionLibraryProvider);
  final room = ref.watch(activeRoomLibraryProvider.select((r) => r?.service));
  return room ?? chosen ?? own;
}

/// All there is where the app is browsing, whatever was chosen for the
/// Library: the search, the pages opened from it, and what is asked for a
/// role (`LiveLibrary`). The room host's library in room mode.
@Riverpod(keepAlive: true)
MusicService catalogueService(Ref ref) {
  final own = ref.watch(ownMusicServiceProvider);
  final room = ref.watch(activeRoomLibraryProvider.select((r) => r?.service));
  return room ?? own;
}

/// Whether the Library shows only what was chosen, and things can be added to
/// it here: never on a room host's.
@Riverpod(keepAlive: true)
bool collecting(Ref ref) =>
    ref.watch(collectionProvider.select((c) => c.on)) &&
    ref.watch(activeRoomLibraryProvider.select((r) => r == null));

@riverpod
bool isAuthenticated(Ref ref) {
  if (ref.watch(activeRoomLibraryProvider.select((r) => r != null))) {
    return true;
  }
  // Same pattern: `ownServerIdProvider` already wraps the equality dedup,
  // so watching it (instead of the raw controller) avoids cascading
  // rebuilds when only credentials are refreshed.
  ref.watch(ownServerIdProvider);
  final controller = ref.read(musicServiceControllerProvider.notifier);
  return controller.isAuthenticated;
}
