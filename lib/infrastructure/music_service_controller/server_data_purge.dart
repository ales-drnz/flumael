import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/favourites/favourites_place.dart';
import 'package:flumael/infrastructure/music_service_controller/known_libraries.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/servers/local/folder_bookmarks.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_options.dart';
import 'package:flumael/infrastructure/storage/orphan_sweep.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Wipes what the server [id] left on this device: the state of the
/// providers that registered a hook, its files, its rows and the memory of
/// its missing covers. Its indexing must be stopped first, or it would go on
/// writing rows.
///
/// Every step is on its own, so one that fails (a locked database) does not
/// stop the others. A failure is recorded, never thrown: see
/// `MusicServiceController.removeServer`.
Future<void> purgeServerData(Ref ref, String id) async {
  // 1. State owned by providers that depend on the controller — today
  //    DownloadService's offline index and album snapshots and its
  //    in-memory projection. Reached through ServerPurgeHooks: the
  //    controller reading `downloadServiceProvider` is a dependency loop
  //    riverpod rejects. BEFORE the disk wipe, so an index write still in
  //    flight lands first and none can land after.
  try {
    await ref.read(serverPurgeHooksProvider).run(id);
  } catch (e, s) {
    _report(e, s, id, 'provider purge hooks');
  }

  // 2. Disk: songs (`<persistentRoot>/<id>`) and artwork
  //    (`<cacheRoot>/<id>`, including the composites subdir).
  //    Whatever is held by the system is left for the next launch.
  try {
    await ServerStoragePaths.deleteServer(id);
  } catch (e, s) {
    _report(e, s, id, 'disk wipe');
    try {
      await noteUnfinishedRemoval(id);
    } catch (e, s) {
      _report(e, s, id, 'noting what is left');
    }
  }

  // 3. Database: every per-server table. The composite PK
  //    (`{id, serverId}`) means each row carries serverId — a single
  //    DELETE per table, in parallel since they're independent.
  try {
    final db = ref.read(localMusicDatabaseProvider);
    await Future.wait([
      (db.delete(db.localTracks)..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.localAlbums)..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.localArtists)..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.localGenres)..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.localPlaylists)..where((t) => t.serverId.equals(id))).go(),
      (db.delete(
        db.localTrackGenres,
      )..where((t) => t.serverId.equals(id))).go(),
      (db.delete(
        db.localPlaylistTracks,
      )..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.localFavorites)..where((t) => t.serverId.equals(id))).go(),
      // The listening log is per-server too. It doesn't use the composite
      // PK (its ids are minted locally — see the `PlayEvents` docstring),
      // but it carries `serverId` on every row for exactly this reason.
      (db.delete(db.playEvents)..where((e) => e.serverId.equals(id))).go(),
      // The offline index and album snapshots (schema v9). The purge hook
      // of `DownloadService` already deleted them; this is the floor for a
      // session where that provider never ran.
      (db.delete(db.downloads)..where((t) => t.serverId.equals(id))).go(),
      (db.delete(
        db.albumSnapshotTracks,
      )..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.albumSnapshots)..where((t) => t.serverId.equals(id))).go(),
      // What was chosen of it for the Library (schema v11).
      (db.delete(
        db.collectionPieces,
      )..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.collectionItems)..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.movedItems)..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.removedTracks)..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.pins)..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.recentFound)..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.lyricShifts)..where((t) => t.serverId.equals(id))).go(),
      // The downloads still to do, and what it was not told of.
      (db.delete(db.queuedDownloads)..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.unsentPlays)..where((t) => t.serverId.equals(id))).go(),
      (db.delete(db.unsentHearts)..where((t) => t.serverId.equals(id))).go(),
    ]);
  } catch (e, s) {
    _report(e, s, id, 'database rows');
  }

  // 4. Whether its Library showed only what was chosen, where its favourites
  //    were kept, since when they were, and how it was read,
  //    and its libraries.
  try {
    final prefs = await SharedPreferences.getInstance();
    for (final key in const [
      CollectionController.prefKey,
      FavouritesPlace.prefKey,
    ]) {
      final servers = prefs.getStringList(key);
      if (servers != null && servers.remove(id)) {
        await prefs.setStringList(key, servers);
      }
    }
    await prefs.remove(FavoritesRepository.prefKeyOf(id));
    await prefs.remove(CollectionController.orderKeyOf(id));
    await forgetIndexingOptions(prefs, id);
    await KnownLibraries.forgetIn(prefs, id);
  } catch (e, s) {
    _report(e, s, id, 'preferences');
  }

  // 5. The way into its folder, on iOS and macOS.
  try {
    await FolderBookmarks.removeBookmark(id);
  } catch (e, s) {
    _report(e, s, id, 'folder bookmark');
  }

  // 6. Drop the in-memory + on-disk negative-cache memory for this
  //    server — without this, ghost "no artwork" entries from the
  //    removed server would persist until the 7-day TTL expires.
  ArtworkCacheService.forgetMissing(serverId: id);
}

void _report(Object e, StackTrace s, String id, String step) =>
    ErrorReporter.report(
      e,
      s,
      source: 'server-removal',
      context: 'purging $step for server $id',
    );
