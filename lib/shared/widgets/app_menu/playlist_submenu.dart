import 'dart:async';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/library_playlists.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flumael/shared/widgets/dialogs/create_playlist_dialog.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/sheets/add_to_playlist_sheet.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The playlists beside "Add to playlist": one press adds to one.
class PlaylistSubmenu extends ConsumerWidget {
  final MediaEntity entity;

  /// The page's own, which outlives the menu.
  final BuildContext host;
  final WidgetRef hostRef;

  const PlaylistSubmenu({
    super.key,
    required this.entity,
    required this.host,
    required this.hostRef,
  });

  /// Eight rows and a half: there are more under them.
  static const double _most = AppMenuItem.height * 8.5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = [
      for (final p in watchPlaylists(ref))
        if (p.id != entity.id && !p.smart) p,
    ];
    final l10n = AppLocalizations.of(context);
    final makes = ref.watch(
      musicServiceProvider.select((s) => s.capabilities.playlistEdit),
    );
    if (playlists.isEmpty && !makes) {
      final waiting = ref.watch(libraryPlaylistsProvider).isLoading;
      return AppMenuLabel(
        waiting ? l10n.commonLoading : l10n.commonNoPlaylistsFound,
      );
    }
    final server = ref.watch(currentServerIdProvider);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: _most),
      child: SingleChildScrollView(
        // Its own: the page has the primary one.
        primary: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: FlumaelTokens.segmentGap,
          children: MenuItemPlace.group([
            if (makes)
              AppMenuItem(
                label: l10n.libraryCreatePlaylist,
                leading: const SizedBox.square(
                  dimension: 28,
                  child: _NewPlaylist(),
                ),
                onPressed: () {
                  if (host.mounted) {
                    unawaited(
                      CreatePlaylistDialog.show(host, hostRef, from: entity),
                    );
                  }
                },
              ),
            for (final p in playlists)
              AppMenuItem(
                label: p.name,
                leading: CommonImage(
                  artwork: p.toArtworkRef(server),
                  placeholderIcon: AppIcons.queue_music,
                  width: 28,
                  height: 28,
                ),
                onPressed: () {
                  if (host.mounted) {
                    unawaited(addToPlaylists(host, hostRef, entity, [p]));
                  }
                },
              ),
          ]),
        ),
      ),
    );
  }
}

/// A plus where the covers of the others stand.
class _NewPlaylist extends StatelessWidget {
  const _NewPlaylist();

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.secondaryContainer,
        borderRadius: BorderRadius.circular(FlumaelShape.s),
      ),
      child: Icon(AppIcons.add, size: 20, color: t.onSecondaryContainer),
    );
  }
}
