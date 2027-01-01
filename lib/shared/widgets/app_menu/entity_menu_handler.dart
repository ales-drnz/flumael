import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/kept_playlists.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/shared/providers/entity_optimistic_state.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/favourite_songs_provider.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/app_menu/entity_tracks.dart';
import 'package:flumael/shared/widgets/app_menu/export_playlist.dart';
import 'package:flumael/shared/widgets/collection/collection_file.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/dialogs/remove_download.dart';
import 'package:flumael/shared/widgets/dialogs/rename_playlist_dialog.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/library/favourite_words.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/shared/widgets/sheets/add_to_playlist_sheet.dart';
import 'package:flumael/shared/widgets/track_info/track_info_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Runs what an [EntityMenu] row (or a detail page's button) asked for.
///
/// Every action reads what it needs from `ref` before its first `await`:
/// the menu's host — a row, a card — can be rebuilt away while a sheet is
/// open or the server answers. Feedback goes through what was captured up
/// front too, the root navigator for an error sheet and the messenger for a
/// success snackbar, for the same reason.
class EntityMenuHandler {
  static Future<void> handleAction({
    required BuildContext context,
    required WidgetRef ref,
    required MediaEntity entity,
    required String action,
    required bool isFavorite,
    void Function(MediaEntity updatedEntity, bool newFavorite)?
    onFavoriteChanged,
    void Function(String entityId)? onPlaylistDeleted,
    VoidCallback? onRenamePlaylist,
    String? playlistId,
    void Function(String trackId)? onRemovedFromPlaylist,
  }) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final rootNavigator = Navigator.maybeOf(context, rootNavigator: true);
    // The root navigator is over the shell, and cannot reach it.
    final shell = context.getInheritedWidgetOfExactType<PageOpener>();
    final service = ref.read(musicServiceProvider);
    final player = ref.read(playerControllerProvider.notifier);
    final downloader = ref.read(downloadServiceProvider.notifier);
    final isSong = entity.type == MediaItemType.song;
    // The user's own things (the Download tab) even in room mode, and
    // whether this is an item of the room host's library.
    final own = OwnLibraryScope.isOwn(context);
    final hostItem = readHostLibrary(context, ref) != null;
    final container = ProviderScope.containerOf(context, listen: false);
    Future<List<MediaEntity>> tracksOf(MediaEntity e) => e.isFavouriteSongs
        ? favouriteSongsNow(container)
        : entityTracks(service, e);

    /// Where sheets open: the root navigator, which outlives the menu's host.
    BuildContext? sheetContext() => rootNavigator?.mounted == true
        ? rootNavigator!.context
        : (context.mounted ? context : null);

    /// Runs [body]; if it fails, says that [what] did not work and offers it
    /// again.
    Future<void> attempt(String what, Future<void> Function() body) async {
      try {
        await body();
      } catch (e, s) {
        if (isRequestCancelled(e)) return;
        ErrorReporter.report(e, s, source: 'entity-menu', context: action);
        final target = sheetContext();
        if (target != null && target.mounted) {
          unawaited(
            ErrorDialog.failure(
              target,
              what,
              e,
              onRetry: () => unawaited(attempt(what, body)),
            ),
          );
        }
      }
    }

    // A room answers by itself, and may have refused.
    void confirmQueued(String message) {
      if (container.read(roomGuestProvider)?.joined ?? false) return;
      showAppMessage(messenger, message);
    }

    switch (action) {
      case 'play':
      case 'shuffle':
        await attempt(l10n.menuPlayFailed(entity.type.name), () async {
          if (isSong && action == 'play') {
            return player.playTrack(entity, own: own);
          }
          // Something else may be tapped while its tracks are fetched.
          final ask = player.askToPlay();
          final tracks = await tracksOf(entity);
          if (tracks.isEmpty) return;
          final from = QueueSource.of(entity);
          await (action == 'shuffle'
              ? player.shufflePlay(tracks, own: own, from: from, ask: ask)
              : player.playAlbum(tracks, own: own, from: from, ask: ask));
        });

      case 'play_next':
      case 'play_last':
        await attempt(l10n.menuQueueFailed, () async {
          final tracks = await tracksOf(entity);
          if (tracks.isEmpty) return;
          // One queue build and one queue update for the whole list.
          if (action == 'play_next') {
            await player.playAllNext(tracks, own: own);
            confirmQueued(l10n.menuQueuedNext(tracks.length));
          } else {
            await player.addAllToQueue(tracks, own: own);
            confirmQueued(l10n.menuQueuedLast(tracks.length));
          }
        });

      // A radio around the entity — the server's mix, or the local one —
      // played as a new queue, a song seed first. One request for the mix;
      // the queue build asks for nothing more (PlayableTrackFactory).
      case 'radio':
        await attempt(l10n.menuRadioFailed, () async {
          final ask = player.askToPlay();
          final mix = await service.getRadio(entity);
          if (!player.isLastAsk(ask)) return;
          if (mix.isEmpty) {
            final target = sheetContext();
            if (target != null && target.mounted) {
              unawaited(
                ErrorDialog.show(
                  target,
                  l10n.menuRadioFailed,
                  l10n.menuRadioEmpty,
                ),
              );
            }
            return;
          }
          await player.playAlbum(
            [
              if (isSong) entity,
              for (final t in mix)
                if (!isSong || t.id != entity.id) t,
            ],
            own: own,
            ask: ask,
          );
        });

      // Room mode: the host's items go into the room's queue (the player
      // turns these into room intents and says what happened).
      case 'room_add':
      case 'room_next':
      case 'room_now':
        await attempt(l10n.menuQueueFailed, () async {
          final ask = action == 'room_now' ? player.askToPlay() : null;
          final tracks = await tracksOf(entity);
          if (tracks.isEmpty) return;
          await switch (action) {
            'room_add' => player.addAllToQueue(tracks),
            'room_next' => player.playAllNext(tracks),
            _ => player.playNow(tracks, ask: ask),
          };
        });

      case 'info':
        await _showInfo(
          sheetContext,
          shell,
          service,
          downloader,
          entity,
          attempt,
          l10n,
          hostItem: hostItem,
        );

      case 'open':
        // A song has no page of its own: "open" on it shows its details.
        if (isSong) {
          await _showInfo(
            sheetContext,
            shell,
            service,
            downloader,
            entity,
            attempt,
            l10n,
            hostItem: hostItem,
          );
        } else if (context.mounted) {
          openEntity(context, entity);
        }

      case 'open_album':
        final albumId = entity.albumId;
        if (albumId != null && context.mounted) {
          openEntity(
            context,
            MediaEntity(
              id: albumId,
              // Shown only until the album page has loaded its own entity.
              name: entity.album ?? l10n.commonAlbum,
              type: MediaItemType.album,
            ),
          );
        }

      case 'go_to_artist':
        final artistId = entity.artistId;
        if (artistId != null && context.mounted) {
          openEntity(
            context,
            MediaEntity(
              id: artistId,
              name:
                  (entity.artistNames.isNotEmpty
                      ? entity.artistNames.first
                      : entity.artist) ??
                  l10n.commonArtist,
              type: MediaItemType.artist,
            ),
          );
        }

      case 'favorite':
        final newFavorite = !isFavorite;
        await attempt(l10n.menuFavoriteFailed, () async {
          // Single entry point that unifies local optimistic state
          // (repo), server toggle, timestamp, and rollback on failure.
          final told = await toggleFavoriteIn(
            container,
            entity.copyWith(isFavorite: isFavorite),
          );
          if (!told) {
            showAppMessage(
              messenger,
              favouriteWords(l10n, added: newFavorite, told: false),
            );
          }
          if (context.mounted) {
            onFavoriteChanged?.call(
              entity.copyWith(isFavorite: newFavorite),
              newFavorite,
            );
          }
        });

      case 'delete_playlist':
        final deleted = ref.read(deletedEntityIdsProvider.notifier);
        final target = sheetContext();
        if (target == null) return;
        final count = entity.childCount;
        final ok = await showDestructiveConfirm(
          target,
          title: l10n.menuDeletePlaylistTitle(entity.name),
          message: service.capabilities.indexed
              ? l10n.menuDeletePlaylistMessageHere
              : l10n.menuDeletePlaylistMessage,
          consequences: [
            if (count != null && count > 0)
              (l10n.menuDeletePlaylistTracks, l10n.trackCount(count)),
          ],
          confirmLabel: l10n.menuDeletePlaylist,
        );
        if (!ok) return;
        await attempt(l10n.menuDeletePlaylistFailed, () async {
          // Hidden at once, back if the server refuses.
          deleted.delete(entity.id);
          try {
            await service.deletePlaylist(entity.id);
          } catch (_) {
            deleted.restore(entity.id);
            rethrow;
          }
          unawaited(container.read(pinsProvider.notifier).unpin(entity.id));
          if (context.mounted) onPlaylistDeleted?.call(entity.id);
        });

      case 'rename_playlist':
        if (onRenamePlaylist != null) {
          onRenamePlaylist();
          return;
        }
        // From anywhere that has no rename of its own (a Home card, a search
        // result, the playlist's own page) the menu asks itself.
        final container = ProviderScope.containerOf(context);
        final name = await RenamePlaylistDialog.show(context, ref, entity);
        if (name != null && name != entity.name) {
          container.invalidate(serverItemProvider(entity.id));
        }

      case 'export_playlist':
        final library = ref.read(catalogueServiceProvider);
        final files = ref.read(collectionFilesProvider);
        await attempt(l10n.menuExportPlaylistFailed, () async {
          if (await exportPlaylist(
            files,
            library,
            entity.name,
            await tracksOf(entity),
          )) {
            showAppMessage(messenger, l10n.menuPlaylistExported);
          }
        });

      case 'add_to_playlist':
        AddToPlaylistSheet.show(context, entity);

      case 'download':
        if (isSong) {
          unawaited(downloader.downloadTrack(entity));
          return;
        }
        await attempt(l10n.menuDownloadFailed, () async {
          final tracks = await tracksOf(entity);
          if (tracks.isEmpty) return;
          unawaited(
            downloader.downloadAlbum(
              entity.id,
              tracks,
              // The service decides what to snapshot: an album as an
              // album, a playlist as a playlist (so the Downloads page lists
              // it), nothing for an artist.
              album: entity,
            ),
          );
        });

      case 'keep_up_to_date':
        final kept = ref.read(keptPlaylistsProvider);
        final follows = !(downloader.followsSync(entity.id) ?? false);
        await downloader.setFollows(entity.id, follows: follows);
        if (follows) kept.changed(entity.id);

      case 'cancel_download':
        if (isSong) {
          downloader.cancelDownload(entity.id);
        } else {
          downloader.cancelBatch(entity.id);
        }

      case 'delete_download':
        final target = sheetContext();
        if (target == null) return;
        // An album's downloaded tracks come from its snapshot: removing
        // them must work with the server out of reach.
        final List<String> ids;
        if (isSong) {
          ids = [entity.id];
        } else {
          final snapshot = await downloader.getAlbumSnapshot(entity.id);
          ids = [
            for (final t in snapshot?.tracks ?? const <MediaEntity>[])
              if (downloader.isTrackDownloadedSync(t.id)) t.id,
          ];
        }
        if (ids.isEmpty) return;
        final removal = isSong
            ? null
            : await downloader.removalOf(entity.id, ids);
        if (!target.mounted) return;
        final ok = await confirmRemoveDownload(
          target,
          ref,
          name: entity.name,
          count: removal?.going.length ?? 1,
          song: isSong,
          removal: removal,
        );
        if (!ok) return;
        unawaited(
          removal == null
              ? downloader.deleteTrack(entity.id)
              : downloader.remove(removal),
        );

      case 'remove_from_playlist':
        if (playlistId == null) return;
        await attempt(l10n.menuRemoveFromPlaylistFailed(1), () async {
          // The entity as the playlist listed it: its entry id names the
          // one copy chosen, when the track is there twice.
          await service.removeFromPlaylist(playlistId, [entity]);
          onRemovedFromPlaylist?.call(entity.id);
        });
    }
  }

  static Future<void> _showInfo(
    BuildContext? Function() sheetContext,
    PageOpener? shell,
    MusicService service,
    DownloadService downloader,
    MediaEntity entity,
    Future<void> Function(String what, Future<void> Function() body) attempt,
    AppLocalizations l10n, {
    bool hostItem = false,
  }) async {
    await attempt(l10n.menuDetailsFailed, () async {
      // A host's item (room mode): its ids are the host's — the user's own
      // downloads cannot have it, and its tags come from the host.
      final results = await Future.wait([
        hostItem ? Future.value(false) : downloader.isDownloaded(entity.id),
        service.getItem(entity.id),
      ]);
      final isDownloaded = results[0] as bool;
      final enriched = (results[1] as MediaEntity?) ?? entity;
      final target = sheetContext();
      if (target == null || !target.mounted) return;
      unawaited(
        showTrackInfo(
          target,
          enriched,
          shell: shell,
          downloaded: isDownloaded,
          hostLibrary: hostItem,
        ),
      );
    });
  }
}
