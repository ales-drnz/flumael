import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/cover_morph.dart';
import 'package:flumael/shared/widgets/library/cover_play.dart';
import 'package:flumael/shared/widgets/library/download_ring.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/shared/widgets/library/pin_drag.dart';
import 'package:flumael/shared/widgets/library/playing_album.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// An album, an artist or a playlist as its cover with two lines under it.
/// A tap opens its page (or [onTap]); a long press or a right click its
/// menu. As wide as it is given, in a [SliverCoverGrid] or a [CoverRail].
class CoverCard extends ConsumerWidget {
  final MediaEntity entity;
  final VoidCallback? onTap;

  /// The artist whose page this is: their albums say the year instead.
  final String? omitArtist;
  final void Function(MediaEntity updatedEntity, bool newFavorite)?
  onFavoriteChanged;
  final void Function(String entityId)? onPlaylistDeleted;
  final VoidCallback? onRenamePlaylist;

  /// The name alone under the cover: a row that is all favourites needs no
  /// heart either.
  final bool nameOnly;

  /// Says on the cover whether it is in the Library, and puts it there.
  final SignShow? sign;

  /// What its plus does, told where the cover is on screen; null: adds it.
  final ValueChanged<Rect>? onAdd;

  /// The most lines of its name.
  final int nameLines;

  /// In the place of what its line says of it.
  final String? note;

  /// A group more in its menu.
  final List<Widget> Function(BuildContext context)? after;

  /// A suggestion: its menu can set it aside.
  final VoidCallback? onSetAside;

  const CoverCard({
    super.key,
    required this.entity,
    this.onTap,
    this.omitArtist,
    this.onFavoriteChanged,
    this.onPlaylistDeleted,
    this.onRenamePlaylist,
    this.nameOnly = false,
    this.sign,
    this.onAdd,
    this.nameLines = 1,
    this.note,
    this.after,
    this.onSetAside,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final artist = entity.type == MediaItemType.artist;
    // A room host's things are asked for in the room, from the menu.
    final plays = watchHostLibrary(context, ref) == null;
    final align = artist ? TextAlign.center : TextAlign.start;
    final shape = artist
        ? const ControlShape.pill()
        : const ControlShape.rounded(FlumaelShape.cover);

    return AppMenuRegion(
      contextMenuBuilder: (context) => [
        ...EntityMenu.buildItems(
          context: context,
          ref: ref,
          entity: entity,
          onFavoriteChanged: onFavoriteChanged,
          onPlaylistDeleted: onPlaylistDeleted,
          onRenamePlaylist: onRenamePlaylist,
          onSetAside: onSetAside,
        ),
        if (after case final after?) ...[
          const AppMenuDivider(),
          ...after(context),
        ],
      ],
      child: PinDrag(
        item: entity,
        child: Pressable(
          onTap: onTap ?? () => openEntity(context, entity),
          pressedScale: FlumaelTokens.pressLarge,
          builder: (context, states) => Column(
            crossAxisAlignment: artist
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: _Signed(
                  entity: entity,
                  show: sign,
                  onAdd: onAdd,
                  active: states.hovered || states.focused,
                  circle: artist,
                  child: CoverHover(
                    over: plays
                        ? CoverPlay(entity: entity, shown: states.hovered)
                        : null,
                    shape: shape,
                    active: states.hovered || states.pressed,
                    child: MorphCover(
                      id: entity.id,
                      artwork: entity.toArtworkRef(
                        ref.watch(currentServerIdProvider),
                      ),
                      circle: artist,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CommonImage(
                            artwork: entity.toArtworkRef(
                              ref.watch(currentServerIdProvider),
                            ),
                            placeholderIcon: entityIcon(entity),
                            shape: artist
                                ? BoxShape.circle
                                : BoxShape.rectangle,
                            width: double.infinity,
                            height: double.infinity,
                          ),
                          CoverDownload(id: entity.id, shape: shape),
                          if (entity.type == MediaItemType.album)
                            PlayingAlbumMark(
                              // Under the pointer Pause has its place.
                              shown:
                                  !(plays && states.hovered) &&
                                  watchPlayingAlbum(ref, entity),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: CoverMetrics.titleGap),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      entity.name,
                      maxLines: nameLines,
                      overflow: TextOverflow.ellipsis,
                      // A cut name ends where its words do, and the marks
                      // follow it.
                      textWidthBasis: TextWidthBasis.longestLine,
                      textAlign: align,
                      style: CoverMetrics.title(t.ink),
                    ),
                  ),
                  if (!nameOnly) EntityMarks(entity: entity),
                ],
              ),
              if (!nameOnly)
                Text(
                  note ?? entitySubtitle(l10n, entity, omitArtist: omitArtist),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: align,
                  style: CoverMetrics.subtitle(t.inkMuted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A cover with the Library's sign on its corner.
class _Signed extends StatelessWidget {
  final MediaEntity entity;
  final SignShow? show;
  final bool active;
  final bool circle;
  final ValueChanged<Rect>? onAdd;
  final Widget child;

  const _Signed({
    required this.entity,
    required this.show,
    required this.active,
    required this.circle,
    required this.onAdd,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final show = this.show;
    if (show == null) return child;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        CollectionSign.place(
          circle: circle,
          child: CollectionSign(
            entity: entity,
            show: show,
            active: active,
            circle: circle,
            onAdd: onAdd == null
                ? null
                : () {
                    final box = context.findRenderObject()! as RenderBox;
                    onAdd!(box.localToGlobal(Offset.zero) & box.size);
                  },
          ),
        ),
      ],
    );
  }
}

/// A cover under the pointer ([active]): a light veil, and its shape stays.
class CoverHover extends StatelessWidget {
  final bool active;

  /// The cover's own.
  final ControlShape shape;

  /// Above the veil.
  final Widget? over;
  final Widget child;

  const CoverHover({
    super.key,
    this.over,
    required this.active,
    this.shape = const ControlShape.rounded(FlumaelShape.cover),
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      child,
      IgnorePointer(
        child: AnimatedOpacity(
          opacity: active ? FlumaelTokens.hoverAlpha : 0,
          duration: FlumaelMotion.micro,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: FlumaelTokens.onCoverVeil,
              shape: shape.border,
            ),
          ),
        ),
      ),
      ?over,
    ],
  );
}

/// What is true of an entity, in small muted glyphs after its name: a
/// favourite, on this device. Nothing of a room host's library is either.
class EntityMarks extends ConsumerWidget {
  final MediaEntity entity;

  /// Of a name that is not in the usual ink.
  final Color? color;

  const EntityMarks({super.key, required this.entity, this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (watchHostLibrary(context, ref) != null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final favourite = ref.watch(
      favoritesRepositoryProvider.select(
        (s) =>
            s.effectiveFavorite(entity.id, serverIsFavorite: entity.isFavorite),
      ),
    );
    var downloaded = false;
    if (entity.type == MediaItemType.album) {
      ref.watch(downloadServiceProvider.select((s) => s.contentRevision));
      downloaded = ref
          .read(downloadServiceProvider.notifier)
          .isAlbumDownloadedSync(entity.id);
    }
    if (!favourite && !downloaded) return const SizedBox.shrink();
    final color = this.color ?? FlumaelTokens.of(context).inkMuted;
    Widget mark(IconData icon, String label) => Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Icon(icon, size: 14, color: color, semanticLabel: label),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (favourite) mark(AppIcons.favorite, l10n.commonFavorites),
        if (downloaded) mark(AppIcons.download_done, l10n.trackDownloaded),
      ],
    );
  }
}

/// A veil with the progress over the cover of a collection while it is
/// being downloaded; nothing otherwise.
class CoverDownload extends StatelessWidget {
  final String id;
  final ControlShape shape;

  const CoverDownload({super.key, required this.id, required this.shape});

  static const double ring = 32;

  @override
  Widget build(BuildContext context) => DownloadRing(
    id: id,
    size: ring,
    color: FlumaelTokens.onCoverVeil,
    ground: ShapeDecoration(
      color: FlumaelTokens.coverVeil,
      shape: shape.border,
    ),
  );
}
