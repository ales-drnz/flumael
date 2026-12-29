import 'dart:math' as math;

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/m3u.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_handler.dart';
import 'package:flumael/shared/widgets/app_menu/playlist_submenu.dart';
import 'package:flumael/shared/widgets/app_menu/song_artists.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What already stands beside a ⋯, whose menu then leaves it out.
enum BesideMenu { play, shuffle, queue, favourite, download, details }

/// The one menu of an entity — a track, an album, an artist, a playlist, a
/// genre — wherever it is opened: its ⋯ ([EntityMenuButton]), a right click
/// or a long press ([AppMenuRegion]), the player.
///
/// Every kind gets the same actions where they make sense, in the same
/// order: play, shuffle, play next, add to queue, radio; favourite, add to
/// playlist, download; open / go to album / go to artist / info; last, what
/// takes away (remove from the playlist) or changes the playlist itself.
///
/// Every row is in the one ink; only a destructive row is not.
class EntityMenu {
  /// Builds a list of menu items for use in a [MenuAnchor].
  ///
  /// [onMoveUp] and [onMoveDown] are of a pinned item, in its own list.
  ///
  /// [currentPageId] is the id of the page the menu is opened on (the album of
  /// an album page, the artist of an artist page): "Open …" and "Go to …" rows
  /// that would lead back to it are left out.
  ///
  /// [beside] is what the ⋯ has beside it as buttons. A list's rows have none,
  /// and their menu is whole.
  static List<Widget> buildItems({
    required BuildContext context,
    required WidgetRef ref,
    required MediaEntity entity,
    String? currentPageId,
    String? playlistId,
    void Function(MediaEntity updatedEntity, bool newFavorite)?
    onFavoriteChanged,
    void Function(String entityId)? onPlaylistDeleted,
    VoidCallback? onRenamePlaylist,
    VoidCallback? onAddTracks,
    void Function(String trackId)? onRemovedFromPlaylist,
    VoidCallback? onSelect,
    VoidCallback? onSetAside,
    VoidCallback? onMoveUp,
    VoidCallback? onMoveDown,
    bool selected = false,
    Set<BesideMenu> beside = const {},
  }) {
    final l10n = AppLocalizations.of(context);
    final isFavorite = ref
        .read(favoritesRepositoryProvider)
        .effectiveFavorite(entity.id, serverIsFavorite: entity.isFavorite);
    void handle(String action) {
      EntityMenuHandler.handleAction(
        context: context,
        ref: ref,
        entity: entity,
        action: action,
        isFavorite: isFavorite,
        onFavoriteChanged: onFavoriteChanged,
        onPlaylistDeleted: onPlaylistDeleted,
        onRenamePlaylist: onRenamePlaylist,
        playlistId: playlistId,
        onRemovedFromPlaylist: onRemovedFromPlaylist,
      );
    }

    final type = entity.type;
    final isTrack = type == MediaItemType.song;
    final isAlbum = type == MediaItemType.album;
    final isPlaylist = type == MediaItemType.playlist;
    // No server's: it cannot be changed but by its songs' hearts.
    final favourites = entity.isFavouriteSongs;
    final isArtist = type == MediaItemType.artist;
    final isGenre = type == MediaItemType.genre;
    final isCollection = isAlbum || isPlaylist || isArtist || isGenre;
    bool here(String? id) => id != null && id == currentPageId;

    // A snapshot taken when the menu opens — `read`, not `watch`. This runs
    // from a menu builder, not from the host widget's `build`.
    // Room mode: the host's library has a menu of its own (below).
    final host = readHostLibrary(context, ref);
    if (host != null) {
      return _roomItems(
        context: context,
        ref: ref,
        entity: entity,
        handle: handle,
        here: here,
        currentPageId: currentPageId,
      );
    }

    final downloads = ref.read(downloadServiceProvider);
    final downloader = ref.read(downloadServiceProvider.notifier);
    final isDownloading = isTrack
        ? downloads.progress.containsKey(entity.id)
        : downloads.hasBatch(entity.id);
    final isDownloaded =
        !isDownloading &&
        (isTrack
            ? downloader.isTrackDownloadedSync(entity.id)
            : (isAlbum || isPlaylist) &&
                  downloader.isAlbumDownloadedSync(entity.id));
    // Not from a folder of this device; what is there already can go.
    final canDownload =
        !beside.contains(BesideMenu.download) &&
        (isDownloading ||
            isDownloaded ||
            (isTrack || isAlbum || isPlaylist) &&
                ref.read(ownMusicServiceProvider).capabilities.downloads);
    final canExport =
        isPlaylist && ref.read(catalogueServiceProvider) is TrackPaths;
    final fromFile = M3u.isFile(entity.id);

    // A radio needs a library that can build one (not a room's, not "no
    // server") and an entity it can be seeded from.
    final showRadio =
        (isTrack || isCollection) &&
        !favourites &&
        ref.read(musicServiceProvider).capabilities.radio;

    final pinner = ref.read(pinsProvider.notifier);
    final showOpen = isCollection && !here(entity.id);
    final showAlbum =
        isTrack && entity.albumId != null && !here(entity.albumId);
    final showArtist =
        SongArtists.several(entity) ||
        ((isTrack || isAlbum) &&
            entity.artistId != null &&
            !here(entity.artistId));

    Widget item(
      IconData icon,
      String label,
      String action, {
      bool destructive = false,
      bool more = false,
    }) => AppMenuItem(
      icon: icon,
      label: label,
      isDestructive: destructive,
      more: more,
      onPressed: () => handle(action),
    );

    // The place of a page's heart is the plus of what is not in the Library.
    final collectable = !isGenre && !isPlaylist && ref.read(collectingProvider);
    final held = collectable && ref.read(collectionProvider).holds(entity);
    final plusBeside =
        !isTrack &&
        collectable &&
        !held &&
        beside.contains(BesideMenu.favourite);
    final showFavourite =
        !favourites && (plusBeside || !beside.contains(BesideMenu.favourite));
    final info = isTrack && !beside.contains(BesideMenu.details);

    final plays = [
      if (!beside.contains(BesideMenu.play))
        item(AppIcons.play_arrow, switch (type) {
          MediaItemType.playlist => l10n.menuPlayPlaylist,
          MediaItemType.artist => l10n.menuPlayArtist,
          MediaItemType.genre => l10n.menuPlayGenre,
          MediaItemType.album => l10n.menuPlayAlbum,
          _ => l10n.play,
        }, 'play'),
      if (isCollection && !beside.contains(BesideMenu.shuffle))
        item(AppIcons.shuffle, l10n.commonShuffle, 'shuffle'),
      if (!beside.contains(BesideMenu.queue)) ...[
        item(AppIcons.playlist_play, l10n.menuPlayNext, 'play_next'),
        item(AppIcons.queue_music, l10n.menuPlayLast, 'play_last'),
      ],
      if (showRadio) item(AppIcons.radio, l10n.menuStartRadio, 'radio'),
    ];
    final keeps = [
      if (showFavourite)
        item(
          isFavorite ? AppIcons.favorite : AppIcons.favorite_line,
          isFavorite
              ? l10n.playerRemoveFromFavorites
              : l10n.playerAddToFavorites,
          'favorite',
        ),
      if (collectable && !plusBeside)
        if (held)
          AppMenuItem(
            icon: AppIcons.remove,
            label: l10n.collectionRemove,
            onPressed: () => removeFromCollection(context, ref, entity),
          )
        else ...[
          AppMenuItem(
            icon: AppIcons.add,
            label: collectionAddLabel(l10n, entity),
            onPressed: () => addToCollection(context, ref, entity),
          ),
          if (onSetAside != null)
            AppMenuItem(
              icon: AppIcons.visibility_off,
              label: l10n.collectionDontSuggest,
              onPressed: onSetAside,
            ),
        ],
      if (!isGenre)
        AppMenuItem(
          icon: AppIcons.playlist_add,
          label: l10n.menuAddToPlaylist,
          more: true,
          onPressed: () => handle('add_to_playlist'),
          submenu: (_) =>
              PlaylistSubmenu(entity: entity, host: context, hostRef: ref),
        ),
      if (canDownload)
        if (isDownloading)
          _Downloading(
            entity: entity,
            onCancel: () => handle('cancel_download'),
          )
        else if (isDownloaded)
          item(
            AppIcons.file_download_off,
            l10n.menuRemoveDownload,
            'delete_download',
          )
        else
          item(AppIcons.download, l10n.commonDownload, 'download'),
      if (isPlaylist)
        if (downloader.followsSync(entity.id) case final follows?)
          AppMenuItem(
            icon: AppIcons.sync,
            label: l10n.menuKeepUpToDate,
            subtitle: l10n.menuKeepUpToDateHint,
            selected: follows,
            onPressed: () => handle('keep_up_to_date'),
          ),
      if (isAlbum || isPlaylist)
        if (ref.read(pinsProvider) case final pins?)
          pins.any((p) => p.id == entity.id)
              ? AppMenuItem(
                  icon: AppIcons.keep_off,
                  label: l10n.unpinItem,
                  onPressed: () => pinner.unpin(entity.id),
                )
              : AppMenuItem(
                  icon: AppIcons.keep,
                  label: l10n.pinItem,
                  onPressed: () => pinner.pin(entity),
                ),
      if (onMoveUp != null)
        AppMenuItem(
          icon: AppIcons.arrow_upward,
          label: l10n.queueMoveUp,
          onPressed: onMoveUp,
        ),
      if (onMoveDown != null)
        AppMenuItem(
          icon: AppIcons.arrow_downward,
          label: l10n.queueMoveDown,
          onPressed: onMoveDown,
        ),
      if (onSelect != null)
        AppMenuItem(
          icon: selected ? AppIcons.remove_done : AppIcons.check_circle,
          label: selected ? l10n.libraryDeselect : l10n.librarySelect,
          onPressed: onSelect,
        ),
    ];
    return [
      ...plays,
      if (plays.isNotEmpty && keeps.isNotEmpty) const AppMenuDivider(),
      ...keeps,
      if (showOpen || showAlbum || showArtist || info) const AppMenuDivider(),
      ..._links(
        l10n,
        entity,
        item,
        open: showOpen,
        album: showAlbum,
        artist: showArtist,
        info: info,
        host: context,
        currentPageId: currentPageId,
      ),
      if (isTrack && playlistId != null) ...[
        const AppMenuDivider(),
        item(
          AppIcons.playlist_remove,
          l10n.menuRemoveFromPlaylist,
          'remove_from_playlist',
          destructive: true,
        ),
      ],
      if (canExport) ...[
        const AppMenuDivider(),
        item(AppIcons.upload, l10n.menuExportPlaylist, 'export_playlist'),
      ],
      if (isPlaylist && !favourites && !fromFile) ...[
        if (!canExport) const AppMenuDivider(),
        if (onAddTracks != null && !entity.smart)
          AppMenuItem(
            icon: AppIcons.add,
            label: l10n.libraryAddTracks,
            onPressed: onAddTracks,
          ),
        item(AppIcons.edit, l10n.commonRenamePlaylist, 'rename_playlist'),
        item(
          AppIcons.delete,
          l10n.menuDeletePlaylist,
          'delete_playlist',
          destructive: true,
        ),
      ],
    ];
  }

  static IconData _iconOf(MediaItemType? type) => switch (type) {
    MediaItemType.playlist => AppIcons.queue_music,
    MediaItemType.artist => AppIcons.person,
    MediaItemType.genre => AppIcons.sell,
    MediaItemType.album => AppIcons.album,
    _ => AppIcons.music_note,
  };

  /// The pages the item leads to.
  static List<Widget> _links(
    AppLocalizations l10n,
    MediaEntity entity,
    Widget Function(IconData icon, String label, String action) item, {
    required bool open,
    required bool album,
    required bool artist,
    required bool info,
    required BuildContext host,
    required String? currentPageId,
  }) => [
    if (open)
      item(_iconOf(entity.type), switch (entity.type) {
        MediaItemType.playlist => l10n.menuOpenPlaylist,
        MediaItemType.artist => l10n.menuOpenArtist,
        MediaItemType.genre => l10n.menuOpenGenre,
        _ => l10n.commonOpenAlbum,
      }, 'open'),
    if (album) item(AppIcons.album, l10n.menuGoToAlbum, 'open_album'),
    if (artist)
      SongArtists.several(entity)
          ? AppMenuItem.choice(
              icon: AppIcons.person,
              label: l10n.commonGoToArtist,
              submenu: (_) => SongArtists(
                song: entity,
                host: host,
                currentPageId: currentPageId,
              ),
            )
          : item(AppIcons.person, l10n.commonGoToArtist, 'go_to_artist'),
    if (info) item(AppIcons.info, l10n.menuViewDetails, 'info'),
  ];

  /// The menu of an item of the room host's library (room mode): it goes
  /// into the room's queue — at the end, next, or now (only with the
  /// control permission) — and the page links stay inside the host's
  /// library. No favourite, no playlist, no download: it is not the
  /// user's library. Adding without the permission is greyed, not hidden.
  static List<Widget> _roomItems({
    required BuildContext context,
    required WidgetRef ref,
    required MediaEntity entity,
    required void Function(String action) handle,
    required bool Function(String? id) here,
    required String? currentPageId,
  }) {
    final l10n = AppLocalizations.of(context);
    final perms =
        ref.read(roomGuestProvider)?.permissions ?? RoomPermissions.listenOnly;
    final type = entity.type;
    final isTrack = type == MediaItemType.song;
    final isCollection =
        type == MediaItemType.album ||
        type == MediaItemType.playlist ||
        type == MediaItemType.artist ||
        type == MediaItemType.genre;
    final showOpen = isCollection && !here(entity.id);
    final showAlbum =
        isTrack && entity.albumId != null && !here(entity.albumId);
    final showArtist =
        SongArtists.several(entity) ||
        ((isTrack || type == MediaItemType.album) &&
            entity.artistId != null &&
            !here(entity.artistId));

    Widget item(IconData icon, String label, String action, {bool on = true}) =>
        AppMenuItem(
          icon: icon,
          label: label,
          onPressed: on ? () => handle(action) : null,
        );

    return [
      item(
        AppIcons.playlist_add,
        l10n.roomAddToRoomQueue,
        'room_add',
        on: perms.add,
      ),
      item(
        AppIcons.playlist_play,
        l10n.roomPlayNext,
        'room_next',
        on: perms.add,
      ),
      if (perms.control)
        item(AppIcons.play_arrow, l10n.roomPlayNow, 'room_now'),
      if (showOpen || showAlbum || showArtist || isTrack)
        const AppMenuDivider(),
      ..._links(
        l10n,
        entity,
        item,
        open: showOpen,
        album: showAlbum,
        artist: showArtist,
        info: isTrack,
        host: context,
        currentPageId: currentPageId,
      ),
    ];
  }
}

/// A download on its way, for as long as the menu is open: how far it is, and
/// its stop. Once it is over the row says so, in the same place.
class _Downloading extends ConsumerWidget {
  final MediaEntity entity;
  final VoidCallback onCancel;

  const _Downloading({required this.entity, required this.onCancel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final track = entity.type == MediaItemType.song;
    // Null once it is over, or stopped.
    final far = ref.watch(
      downloadServiceProvider.select((s) {
        if (track) {
          final part = s.progress[entity.id];
          return part == null
              ? null
              : l10n.trackDownloadingPercent(
                  (part.clamp(0.0, 1.0) * 100).round(),
                );
        }
        final tracks = s.batches[entity.id];
        if (tracks == null) return null;
        final done = tracks.where(s.fullyDownloadedIds.contains).length;
        return l10n.downloadsBatchProgress(
          math.min(done + 1, tracks.length),
          tracks.length,
        );
      }),
    );
    if (far != null) {
      return AppMenuItem(
        icon: AppIcons.stop,
        label: l10n.menuCancelDownload,
        subtitle: far,
        onPressed: onCancel,
      );
    }
    final downloader = ref.read(downloadServiceProvider.notifier);
    final done = track
        ? downloader.isTrackDownloadedSync(entity.id)
        : downloader.isAlbumDownloadedSync(entity.id);
    return AppMenuItem(
      icon: done ? AppIcons.download_done : AppIcons.stop,
      label: done ? l10n.trackDownloaded : l10n.menuCancelDownload,
      onPressed: null,
    );
  }
}
