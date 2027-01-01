import 'dart:async';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/widgets/player/source_play.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_button.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_handler.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/dialogs/remove_download.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/download_ring.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Whether this guest may add to the room's queue.
bool _canAdd(WidgetRef ref) =>
    ref.watch(roomGuestProvider.select((g) => g?.permissions.add ?? false));

/// An action the host's library has not: a [DetailPage] leaves no place for
/// it there.
abstract interface class OwnLibraryAction {}

/// How a detail page draws the icon buttons beside its Play.
enum ActionLook {
  /// Filled, as tall as Play.
  full,

  /// Where the word has no room: Play is its glyph alone, as
  /// long as the line leaves it.
  glyph,

  /// The same, a circle like the others.
  round,

  /// Icon buttons on a line of their own, which they share.
  shared,

  /// Play alone, in what is left of the header at the page's top.
  bar;

  static ActionLook of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ActionLookScope>()?.look ??
      full;
}

class ActionLookScope extends InheritedWidget {
  final ActionLook look;

  const ActionLookScope({super.key, required this.look, required super.child});

  @override
  bool updateShouldNotify(ActionLookScope old) => old.look != look;
}

/// What a detail page has as buttons, for the ⋯ beside them.
class ButtonsBeside extends InheritedWidget {
  final Set<BesideMenu> buttons;

  ButtonsBeside({
    super.key,
    required List<Widget> actions,
    required super.child,
  }) : buttons = {
         for (final a in actions)
           ?switch (a) {
             DetailPlayButton() => BesideMenu.play,
             DetailShuffleButton() => BesideMenu.shuffle,
             DetailFavouriteButton() => BesideMenu.favourite,
             DetailDownloadButton() => BesideMenu.download,
             _ => null,
           },
       };

  static Set<BesideMenu> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ButtonsBeside>()?.buttons ??
      const {};

  @override
  bool updateShouldNotify(ButtonsBeside old) =>
      !setEquals(old.buttons, buttons);
}

IconButtonWidth _widthIn(BuildContext context) =>
    ActionLook.of(context) == ActionLook.shared
    ? IconButtonWidth.fill
    : IconButtonWidth.square;

/// An icon button among a detail page's actions.
class DetailIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool? toggled;
  final VoidCallback? onTap;

  const DetailIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.toggled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => FlumaelIconButton(
    icon: icon,
    size: FlumaelTokens.controlXL,
    width: _widthIn(context),
    style: FlumaelButtonStyle.soft,
    toggled: toggled,
    tooltip: tooltip,
    onTap: onTap,
  );
}

/// The ⋯ of what a detail page is about: what is not a button beside it.
class DetailMenuButton extends StatelessWidget {
  final MediaEntity entity;
  final String currentPageId;
  final VoidCallback? onRenamePlaylist;
  final VoidCallback? onAddTracks;
  final void Function(String id)? onPlaylistDeleted;

  const DetailMenuButton({
    super.key,
    required this.entity,
    required this.currentPageId,
    this.onRenamePlaylist,
    this.onAddTracks,
    this.onPlaylistDeleted,
  });

  @override
  Widget build(BuildContext context) => EntityMenuButton(
    entity: entity,
    size: FlumaelTokens.controlXL,
    width: _widthIn(context),
    style: FlumaelButtonStyle.soft,
    currentPageId: currentPageId,
    onRenamePlaylist: onRenamePlaylist,
    onAddTracks: onAddTracks,
    onPlaylistDeleted: onPlaylistDeleted,
    beside: ButtonsBeside.of(context),
  );
}

/// A detail page's main button: plays [tracks], or pauses them and goes on
/// while they are what the player has. On a room host's library it adds them
/// to the room instead. Null or empty tracks grey it.
class DetailPlayButton extends ConsumerWidget {
  final List<MediaEntity>? tracks;
  final MediaEntity? entity;

  /// What the queue says it came from: [entity], but for a mix.
  final QueueSource? from;

  const DetailPlayButton({
    super.key,
    required this.tracks,
    this.entity,
    this.from,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final player = ref.read(playerControllerProvider.notifier);
    final wide = context.isWide;
    final list = tracks ?? const <MediaEntity>[];
    final look = ActionLook.of(context);
    final glyph = switch (look) {
      ActionLook.glyph || ActionLook.round || ActionLook.bar => true,
      ActionLook.full || ActionLook.shared => false,
    };
    Widget alone(IconData icon, String tooltip, VoidCallback? onTap) =>
        FlumaelIconButton(
          icon: icon,
          size: look == ActionLook.bar
              ? DockPill.place
              : FlumaelTokens.controlXL,
          width: look == ActionLook.glyph
              ? IconButtonWidth.fill
              : IconButtonWidth.square,
          filled: true,
          tooltip: tooltip,
          onTap: onTap,
        );
    if (watchHostLibrary(context, ref) != null) {
      final add = _canAdd(ref) && list.isNotEmpty
          ? () => player.addAllToQueue(list)
          : null;
      if (glyph) return alone(AppIcons.playlist_add, l10n.roomAddToRoom, add);
      return FlumaelButton(
        icon: AppIcons.playlist_add,
        label: l10n.roomAddToRoom,
        size: ControlSize.l,
        expand: !wide,
        onTap: add,
      );
    }
    final own = OwnLibraryScope.isOwn(context);
    final source = from ?? QueueSource.of(entity);
    final state = SourcePlay.watch(ref, source);
    final press = state.press(
      ref,
      list.isEmpty
          ? null
          : () => player.playAlbum(list, own: own, from: source),
    );
    if (glyph) return alone(state.icon, state.label(l10n), press);
    return FlumaelButton(
      icon: state.icon,
      label: state.label(l10n),
      otherLabel: state.otherLabel(l10n),
      size: ControlSize.l,
      expand: !wide,
      onTap: press,
    );
  }
}

/// Plays [tracks] with the player's shuffle on. On a room host's library:
/// next in the room.
class DetailShuffleButton extends ConsumerWidget {
  final List<MediaEntity>? tracks;

  /// What the queue says it came from.
  final QueueSource? from;

  const DetailShuffleButton({super.key, required this.tracks, this.from});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final player = ref.read(playerControllerProvider.notifier);
    final list = tracks ?? const <MediaEntity>[];
    if (watchHostLibrary(context, ref) != null) {
      return DetailIconButton(
        icon: AppIcons.playlist_play,
        tooltip: l10n.roomPlayNext,
        onTap: _canAdd(ref) && list.isNotEmpty
            ? () => player.playAllNext(list)
            : null,
      );
    }
    return DetailIconButton(
      icon: AppIcons.shuffle,
      tooltip: l10n.commonShuffle,
      onTap: list.isEmpty
          ? null
          : () => player.shufflePlay(
              list,
              own: OwnLibraryScope.isOwn(context),
              from: from,
            ),
    );
  }
}

/// The heart of an album, an artist or a playlist. Not for a room host's.
class DetailFavouriteButton extends ConsumerWidget implements OwnLibraryAction {
  final MediaEntity entity;

  /// Off until the entity is read.
  final bool enabled;
  final VoidCallback? onChanged;

  const DetailFavouriteButton({
    super.key,
    required this.entity,
    this.enabled = true,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (watchHostLibrary(context, ref) != null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final on = ref.watch(
      favoritesRepositoryProvider.select(
        (s) =>
            s.effectiveFavorite(entity.id, serverIsFavorite: entity.isFavorite),
      ),
    );
    return CollectionPlace(
      entity: entity,
      builder: (context, add) => DetailIconButton(
        icon: add?.icon ?? (on ? AppIcons.favorite : AppIcons.favorite_line),
        toggled: add == null && on,
        tooltip:
            add?.label ??
            (on ? l10n.playerRemoveFromFavorites : l10n.playerAddToFavorites),
        onTap: add != null
            ? add.onTap
            : !enabled
            ? null
            : () async {
                await EntityMenuHandler.handleAction(
                  context: context,
                  ref: ref,
                  entity: entity,
                  action: 'favorite',
                  isFavorite: on,
                );
                if (context.mounted) onChanged?.call();
              },
      ),
    );
  }
}

/// What a press does to the download of a whole collection: starts it, stops
/// it, or takes it off this device.
class CollectionDownload {
  final MediaEntity collection;
  final List<MediaEntity> tracks;
  final bool running;
  final bool here;

  const CollectionDownload._(
    this.collection,
    this.tracks, {
    required this.running,
    required this.here,
  });

  /// Null where there is nothing to download, from a folder of this device.
  static CollectionDownload? watch(
    WidgetRef ref,
    MediaEntity collection,
    List<MediaEntity>? tracks,
  ) {
    final (running, here) = ref.watch(
      downloadServiceProvider.select((s) => _stateIn(s, collection, tracks)),
    );
    return _of(
      collection,
      tracks,
      running,
      here,
      can: () => ref.watch(
        ownMusicServiceProvider.select((s) => s.capabilities.downloads),
      ),
    );
  }

  /// As it is now, for a menu that opens.
  static CollectionDownload? read(
    WidgetRef ref,
    MediaEntity collection,
    List<MediaEntity>? tracks,
  ) {
    final (running, here) = _stateIn(
      ref.read(downloadServiceProvider),
      collection,
      tracks,
    );
    return _of(
      collection,
      tracks,
      running,
      here,
      can: () => ref.read(ownMusicServiceProvider).capabilities.downloads,
    );
  }

  static (bool running, bool here) _stateIn(
    DownloadState state,
    MediaEntity collection,
    List<MediaEntity>? tracks,
  ) => (
    state.hasBatch(collection.id),
    tracks != null &&
        tracks.isNotEmpty &&
        tracks.every((t) => state.fullyDownloadedIds.contains(t.id)),
  );

  static CollectionDownload? _of(
    MediaEntity collection,
    List<MediaEntity>? tracks,
    bool running,
    bool here, {
    required bool Function() can,
  }) => running || here || can()
      ? CollectionDownload._(
          collection,
          tracks ?? const [],
          running: running,
          here: here,
        )
      : null;

  IconData get icon => running
      ? AppIcons.stop
      : here
      ? AppIcons.download_done
      : AppIcons.download;

  String label(AppLocalizations l10n) => running
      ? l10n.commonStop
      : here
      ? l10n.menuRemoveDownload
      : l10n.commonDownload;

  Future<void> press(BuildContext context, WidgetRef ref) async {
    final downloader = ref.read(downloadServiceProvider.notifier);
    if (running) {
      downloader.cancelBatch(collection.id);
    } else if (here) {
      final removal = await downloader.removalOf(collection.id, [
        for (final t in tracks) t.id,
      ]);
      if (!context.mounted) return;
      if (await confirmRemoveDownload(
        context,
        ref,
        name: collection.name,
        count: removal.going.length,
        removal: removal,
      )) {
        await downloader.remove(removal);
      }
    } else {
      unawaited(
        downloader.downloadAlbum(
          collection.id,
          tracks,
          album: collection,
          name: collection.name,
        ),
      );
    }
  }

  /// Its row in a menu.
  Widget item(BuildContext context, WidgetRef ref) => AppMenuItem(
    icon: here && !running ? AppIcons.file_download_off : icon,
    label: label(AppLocalizations.of(context)),
    onPressed: () => unawaited(press(context, ref)),
  );
}

/// [CollectionDownload] as a button; a ring inside its edge says how far it
/// is. Not for a room host's.
class DetailDownloadButton extends ConsumerWidget implements OwnLibraryAction {
  final MediaEntity collection;
  final List<MediaEntity>? tracks;

  const DetailDownloadButton({
    super.key,
    required this.collection,
    required this.tracks,
  });

  /// From the button's edge to the ring.
  static const double _ringInset = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (watchHostLibrary(context, ref) != null) return const SizedBox.shrink();
    final download = CollectionDownload.watch(ref, collection, tracks);
    if (download == null) return const SizedBox.shrink();
    return Stack(
      // As wide as a line gives it.
      fit: StackFit.passthrough,
      children: [
        DetailIconButton(
          icon: download.icon,
          tooltip: download.label(AppLocalizations.of(context)),
          onTap: download.tracks.isEmpty
              ? null
              : () => unawaited(download.press(context, ref)),
        ),
        Positioned.fill(
          child: DownloadRing(
            id: collection.id,
            size: FlumaelTokens.controlXL - 2 * _ringInset,
            color: FlumaelTokens.of(context).onSecondaryContainer,
          ),
        ),
      ],
    );
  }
}
