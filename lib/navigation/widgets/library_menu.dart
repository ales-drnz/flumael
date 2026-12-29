import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/views/library/providers/library_place.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The library's own sections, held out of its glyph in a phone's dock.
class LibraryMenu extends ConsumerWidget {
  final ValueChanged<int> onLibrary;
  final ValueChanged<MediaEntity> onPlaylist;

  /// The glyph.
  final Widget child;

  const LibraryMenu({
    super.key,
    required this.onLibrary,
    required this.onPlaylist,
    required this.child,
  });

  @override
  // One node: the glyph's name, its tap and the menu's own action.
  Widget build(BuildContext context, WidgetRef ref) => MergeSemantics(
    child: AppMenuRegion(
      contextMenuBuilder: (context) {
        final l10n = AppLocalizations.of(context);
        final room = ref.read(activeRoomLibraryProvider);
        return [
          for (final (i, (label, icon)) in librarySections(
            l10n,
            playlists: room == null || room.playlists,
          ).indexed)
            AppMenuItem(
              label: label,
              icon: icon,
              onPressed: () => onLibrary(i),
            ),
          if (ref.read(musicServiceProvider).capabilities.favourites)
            AppMenuItem(
              label: l10n.favouriteSongs,
              icon: AppIcons.favorite,
              onPressed: () =>
                  onPlaylist(favouriteSongsPlaylist(l10n.favouriteSongs)),
            ),
        ];
      },
      child: child,
    ),
  );
}
