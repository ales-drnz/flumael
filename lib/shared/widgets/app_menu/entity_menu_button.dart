import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The ⋯ of any entity wherever it is shown: a row, its page, the player.
/// One button and one menu ([EntityMenu]).
class EntityMenuButton extends ConsumerWidget {
  final MediaEntity entity;
  final double size;
  final IconButtonWidth width;
  final Color? color;

  /// A fill among a page's own actions; null for a bare glyph.
  final FlumaelButtonStyle? style;

  /// Its corners in a row, concentric with the row's; null for a circle.
  final double? corner;

  /// The page this ⋯ is on, so its menu does not offer to open it.
  final String? currentPageId;
  final String? playlistId;
  final void Function(String entityId)? onPlaylistDeleted;
  final VoidCallback? onRenamePlaylist;

  /// A playlist's own page: opens the library to choose from.
  final VoidCallback? onAddTracks;
  final void Function(String trackId)? onRemovedFromPlaylist;

  /// A song of a list where several can be picked: picks it, or lets it go
  /// when it is [selected].
  final VoidCallback? onSelect;
  final bool selected;

  /// What stands beside it, and is not in its menu.
  final Set<BesideMenu> beside;

  /// A group more, after its own.
  final List<Widget> Function(BuildContext context)? after;

  const EntityMenuButton({
    super.key,
    required this.entity,
    this.size = FlumaelTokens.controlL,
    this.width = IconButtonWidth.square,
    this.color,
    this.style,
    this.corner,
    this.currentPageId,
    this.playlistId,
    this.onPlaylistDeleted,
    this.onRenamePlaylist,
    this.onAddTracks,
    this.onRemovedFromPlaylist,
    this.onSelect,
    this.selected = false,
    this.beside = const {},
    this.after,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) => MenuDrop(
    builder: (context, toggle) => FlumaelIconButton(
      icon: AppIcons.more_horiz,
      size: size,
      width: width,
      color: color,
      style: style,
      corner: corner,
      // Named per entity: a list of identical "More options" is unusable
      // when moving from control to control.
      tooltip: AppLocalizations.of(context).menuMoreOptionsFor(entity.name),
      onTap: toggle,
    ),
    menuBuilder: (context) => [
      ...EntityMenu.buildItems(
        context: context,
        ref: ref,
        entity: entity,
        currentPageId: currentPageId,
        playlistId: playlistId,
        onPlaylistDeleted: onPlaylistDeleted,
        onRenamePlaylist: onRenamePlaylist,
        onAddTracks: onAddTracks,
        onRemovedFromPlaylist: onRemovedFromPlaylist,
        onSelect: onSelect,
        selected: selected,
        beside: beside,
      ),
      if (after case final after?) ...[
        const AppMenuDivider(),
        ...after(context),
      ],
    ],
  );
}
