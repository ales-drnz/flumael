import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/favourites/device_favourites_library.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/favourites/favourites_store.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the favourites of the server in use stay on this device. The
/// server's own are the default: they are the same everywhere, and whoever has
/// the same account shares them.
final favouritesOnDeviceProvider = NotifierProvider<FavouritesPlace, bool>(
  FavouritesPlace.new,
);

final favouritesStoreProvider = Provider<FavouritesStore?>((ref) {
  final server = ref.watch(ownServerIdProvider);
  return server == null
      ? null
      : FavouritesStore(ref.watch(localMusicDatabaseProvider), server);
});

/// The user's own server, with the favourites of this device where they are
/// kept here: what lists favourites reads this, never the server's service.
final favouritingServiceProvider = Provider<MusicService>((ref) {
  final own = ref.watch(ownMusicServiceProvider);
  if (!ref.watch(favouritesOnDeviceProvider)) return own;
  final store = ref.watch(favouritesStoreProvider);
  return store == null ? own : DeviceFavouritesLibrary(own, store);
});

/// All that [service] has as a favourite: songs, albums, artists and playlists.
Future<List<MediaEntity>> readFavourites(MusicService service) async => [
  ...await readFavouriteSongs(service),
  ...await readWhole(
    (start, limit) => service.getAlbums(
      startIndex: start,
      limit: limit,
      sortBy: SortField.dateAdded,
      descending: true,
      isFavorite: true,
    ),
  ),
  ...await readWhole(
    (start, limit) => service.getArtists(
      startIndex: start,
      limit: limit,
      isFavorite: true,
      enrich: false,
    ),
  ),
  ...await readWhole(
    (start, limit) => service.getPlaylists(
      startIndex: start,
      limit: limit,
      favoritesOnly: true,
    ),
  ),
];

class FavouritesPlace extends Notifier<bool> {
  /// The servers whose favourites stay on this device.
  static const String prefKey = 'device_favourites';

  @override
  bool build() {
    final server = ref.watch(ownServerIdProvider);
    return server != null && _servers.contains(server);
  }

  /// The same, for any [server].
  bool isFor(String server) => _servers.contains(server);

  List<String> get _servers =>
      ref.read(sharedPreferencesProvider).getStringList(prefKey) ?? const [];

  /// Whether this device kept some before: they are taken up again as they
  /// were left.
  Future<bool> hasKept() async =>
      (await ref.read(favouritesStoreProvider)?.all() ?? const []).isNotEmpty;

  /// From now on they stay here. With [copy] the server's are read and copied
  /// first, all or nothing; [since] says when one became a favourite, where
  /// that is known.
  Future<void> keepHere({
    bool copy = false,
    DateTime? Function(String id)? since,
  }) async {
    final store = ref.read(favouritesStoreProvider);
    if (store == null) return;
    if (copy) {
      final items = await readFavourites(ref.read(ownMusicServiceProvider));
      // The server's order stays, before all that is added from now on.
      final from = DateTime(2000);
      await store.replaceAll([
        for (final (i, item) in items.indexed)
          (
            item: item,
            since:
                since?.call(item.id) ??
                from.add(Duration(minutes: items.length - i)),
          ),
      ]);
    }
    // Another server may have been chosen meanwhile.
    await _set(store.serverId, here: true);
  }

  /// The server's again. Those of this device stay, for another time.
  Future<void> useServer() async {
    final server = ref.read(ownServerIdProvider);
    if (server != null) await _set(server, here: false);
  }

  Future<void> _set(String server, {required bool here}) async {
    final servers = {..._servers};
    here ? servers.add(server) : servers.remove(server);
    await ref.read(sharedPreferencesProvider).setStringList(prefKey, [
      ...servers,
    ]);
    if (ref.mounted) ref.invalidateSelf();
  }
}
