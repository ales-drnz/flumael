import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/providers/entity_optimistic_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The pins that can be opened now, or null where there is no place for them:
/// they are the user's own, and mean nothing on a room host's server.
final shownPinsProvider = Provider<List<MediaEntity>?>((ref) {
  if (ref.watch(activeRoomLibraryProvider.select((b) => b != null))) {
    return null;
  }
  final pins = ref.watch(pinsProvider);
  if (pins == null) return null;
  final favourites = ref.watch(
    musicServiceProvider.select((s) => s.capabilities.favourites),
  );
  final deleted = ref.watch(deletedEntityIdsProvider);
  return [
    for (final p in pins)
      if (p.isFavouriteSongs ? favourites : !deleted.contains(p.id)) p,
  ];
});

/// [shownPinsProvider], with the favourite songs named in the app's language.
List<MediaEntity>? watchPins(BuildContext context, WidgetRef ref) {
  final name = AppLocalizations.of(context).favouriteSongs;
  return ref
      .watch(shownPinsProvider)
      ?.map((p) => p.isFavouriteSongs ? favouriteSongsPlaylist(name) : p)
      .toList();
}

/// [id], where it is among the pins that show.
String? watchPinned(WidgetRef ref, String? id) =>
    ref.watch(
      shownPinsProvider.select((p) => p?.any((p) => p.id == id) ?? false),
    )
    ? id
    : null;
