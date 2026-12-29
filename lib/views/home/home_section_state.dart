import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/friends_together.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/library_playlists.dart';
import 'package:flumael/shared/providers/shown_pins.dart';
import 'package:flumael/shared/utils/library_lists.dart';
import 'package:flumael/views/friends/friend_entries.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flumael/views/home/providers/home_providers.dart';
import 'package:flumael/views/home/providers/home_settings_provider.dart';
import 'package:flumael/views/home/providers/home_taste.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where a Home section stands. Each section hides itself unless it is
/// [loading] or [shown]; Home reads the same answer to space the visible
/// ones and to tell "the server failed" from "there is nothing yet".
enum HomeSectionStatus { loading, shown, empty, failed }

/// A section's status and, when it [HomeSectionStatus.failed], why.
typedef HomeSectionState = ({HomeSectionStatus status, Object? error});

HomeSectionState _stateOf(AsyncValue<Object?> async, bool hasItems) {
  if (hasItems) return (status: HomeSectionStatus.shown, error: null);
  if (async.isLoading) return (status: HomeSectionStatus.loading, error: null);
  if (async.hasError) {
    return (status: HomeSectionStatus.failed, error: async.error);
  }
  return (status: HomeSectionStatus.empty, error: null);
}

/// The one definition of what each section shows, read by the section to
/// draw itself and by Home to lay the sections out.
HomeSectionState homeSectionState(WidgetRef ref, HomeSection section) =>
    switch (section) {
      HomeSection.shortcuts => (
        status: switch (shortcutItems(ref)) {
          null => HomeSectionStatus.loading,
          [] => HomeSectionStatus.empty,
          _ => HomeSectionStatus.shown,
        },
        error: null,
      ),
      // Friends need no server: shown as soon as there is a card — not
      // when every friend is listening with this device (they are not
      // offered), which would leave an empty row.
      HomeSection.friends => (
        status: _hasFriendCards(ref)
            ? HomeSectionStatus.shown
            : HomeSectionStatus.empty,
        error: null,
      ),
      HomeSection.forYou => _stateOf(
        ref.watch(forYouFeedProvider),
        ref.watch(forYouCardsProvider).isNotEmpty,
      ),
      HomeSection.because => _stateOf(
        ref.watch(becauseProvider),
        ref.watch(becauseProvider).value?.isNotEmpty ?? false,
      ),
      HomeSection.recentlyAdded =>
        ref.watch(collectingProvider)
            ? (
                status: arrivalItems(ref).isEmpty
                    ? HomeSectionStatus.empty
                    : HomeSectionStatus.shown,
                error: null,
              )
            : _listState(ref.watch(recentlyAddedAlbumsProvider(limit: 21))),
      HomeSection.genres => _listState(ref.watch(genreListProvider())),
      HomeSection.artists => _stateOf(
        ref.watch(favoriteArtistsProvider(limit: 10)),
        homeArtistItems(ref).isNotEmpty,
      ),
      HomeSection.mostPlayed => _listState(
        ref.watch(mostPlayedSongsProvider(limit: 12)),
      ),
    };

HomeSectionState _listState(AsyncValue<List<MediaEntity>> async) =>
    _stateOf(async, (async.value ?? const []).isNotEmpty);

bool _hasFriendCards(WidgetRef ref) {
  final together = ref.watch(friendsTogetherProvider);
  return ref.watch(
    friendsControllerProvider.select(
      (s) =>
          s.friends.isNotEmpty &&
          (together.isEmpty || friendEntries(s, together).isNotEmpty),
    ),
  );
}

/// What was added last: to the server or, where the Library is only what was
/// chosen, to it.
List<MediaEntity> arrivalItems(WidgetRef ref) => ref.watch(collectingProvider)
    ? ref
          .watch(collectionProvider.select((c) => c.pieces))
          .reversed
          .take(21)
          .toList()
    : ref.watch(recentlyAddedAlbumsProvider(limit: 21)).value ?? const [];

/// The artists listened to most, then the favourite ones.
List<MediaEntity> homeArtistItems(WidgetRef ref) {
  final seen = <String>{};
  return [
    for (final a in [
      ...ref.watch(listenedArtistsProvider).value ?? const <MediaEntity>[],
      ...favouriteArtistItems(ref),
    ])
      if (seen.add(a.id)) a,
  ].take(16).toList();
}

/// The favourite artists: the server's, with this app's own
/// changes over them, the ones added last first.
List<MediaEntity> favouriteArtistItems(WidgetRef ref) => _favourites(
  ref,
  ref.watch(favoriteArtistsProvider(limit: 10)).value,
  MediaItemType.artist,
);

/// The favourite albums (see [favouriteArtistItems]).
List<MediaEntity> favouriteAlbumItems(WidgetRef ref) => _favourites(
  ref,
  ref.watch(favoriteAlbumsProvider(limit: 24)).value,
  MediaItemType.album,
);

List<MediaEntity> _favourites(
  WidgetRef ref,
  List<MediaEntity>? items,
  MediaItemType type,
) {
  final list = applyFavoriteOverlay(
    ref,
    items ?? const [],
    filterToFavorites: true,
    mergeAdditionsOfType: type,
  );
  sortByFavoriteDate(ref, list);
  return list;
}

/// Whether [section] is still on its way.
bool homeSectionLoading(WidgetRef ref, HomeSection section) =>
    homeSectionState(ref, section).status == HomeSectionStatus.loading;

/// How many tiles open Home.
const int shortcutCount = 6;

/// What the tiles show: the albums played last, the playlists and the
/// favourites, one of each in turn. Null while any of them is on its way:
/// the tiles do not change places under the pointer.
///
/// Where no sidebar shows them, what the user pinned comes before all of it.
/// The favourite songs, pinned from the start, do not open Home by themselves.
List<MediaEntity>? shortcutItems(WidgetRef ref) {
  final pins = PageOpener.hasSidebar(ref.context)
      ? null
      : watchPins(ref.context, ref);
  final played = ref.watch(recentlyPlayedSongsProvider(limit: 12));
  final playlists = ref.watch(libraryPlaylistsProvider);
  final albums = ref.watch(favoriteAlbumsProvider(limit: 24));
  final artists = ref.watch(favoriteArtistsProvider(limit: 10));
  if ([
    played,
    playlists,
    albums,
    artists,
  ].any((a) => a.isLoading && !a.hasValue)) {
    return null;
  }
  final kinds = [
    albumsOf(played.value ?? const []),
    watchPlaylists(ref),
    favouriteAlbumItems(ref),
    favouriteArtistItems(ref),
  ];
  final items = [...?pins];
  final seen = {for (final p in items) p.id};
  for (var i = 0; i < shortcutCount; i++) {
    for (final kind in kinds) {
      if (i < kind.length && seen.add(kind[i].id)) items.add(kind[i]);
    }
  }
  if (items.every((e) => e.isFavouriteSongs)) return const [];
  return items.take(shortcutCount).toList();
}
