import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/views/feature_data_caches.dart';
import 'package:flumael/views/library/providers/library_filters.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps the library caches honest across a switch of library — into room
/// mode, back to the user's own, or out of a room: the in-memory list
/// caches (`libraryScreenCacheProvider` and friends) are keyed by name, not
/// by server, so they would show one library's albums in the other. The
/// Library's filters go too (favourites and downloads mean nothing on the
/// host's library). Watched by the shell.
final roomLibrarySwitchEffectsProvider = Provider<void>((ref) {
  ref.listen(activeRoomLibraryProvider.select((b) => b?.serverId), (
    prev,
    next,
  ) {
    if (prev == next) return;
    invalidateAllMusicDataCaches(ref.invalidate);
    ref.invalidate(libraryFiltersProvider);
  });
});
