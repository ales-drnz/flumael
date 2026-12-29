import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/providers/suggestions.dart';
import 'package:flumael/shared/utils/library_lists.dart';
import 'package:flumael/views/home/providers/home_providers.dart';
import 'package:flumael/views/home/providers/home_taste.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the server got last.
final arrivalsProvider = FutureProvider<List<MediaEntity>>(
  (ref) => ref
      .watch(catalogueServiceProvider)
      .getAlbums(limit: 17, sortBy: SortField.dateAdded, descending: true),
);

/// The server's genres, with their covers.
final catalogueGenresProvider = FutureProvider<List<MediaEntity>>(
  (ref) => ref.watch(catalogueServiceProvider).getGenres(limit: 24),
);

/// A few of the server's artists, others each time the app is opened.
final catalogueArtistsProvider = FutureProvider<List<MediaEntity>>(
  (ref) => ref
      .watch(catalogueServiceProvider)
      .getArtists(limit: 20, sortBy: SortField.random, enrich: false),
);

/// What goes with the Library, other than what Home shows of it already; and
/// where the Library is everything, with what was played last.
final nearbyProvider = FutureProvider<List<Suggestions>>((ref) async {
  if (ref.watch(activeRoomLibraryProvider.select((r) => r != null))) {
    return const [];
  }
  if (ref.watch(collectingProvider)) {
    final all = await ref.watch(suggestionsProvider.future);
    const home = becauseOnHome;
    return all.length > home ? all.skip(home).toList() : all;
  }
  final played = await ref.watch(recentlyPlayedSongsProvider(limit: 12).future);
  final shelves = <Suggestions>[];
  final taken = <String>{};
  for (final seed in albumsOf(played)) {
    if (shelves.length == 3) break;
    final items = [
      for (final e in await ref.watch(similarProvider(seed).future))
        if (taken.add(e.id)) e,
    ];
    if (items.length >= 4) shelves.add((because: seed, items: items));
  }
  return shelves;
});
