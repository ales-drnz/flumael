import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/search_pill.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/library/utils/song_order.dart';
import 'package:material_ui/material_ui.dart';

/// Over the songs of a long playlist: the field that finds one, and the order
/// they are looked at in.
class SongLookBar extends StatelessWidget {
  final TextEditingController controller;
  final String name;
  final SongLook look;
  final ValueChanged<String> onFind;
  final ValueChanged<SongOrder> onOrder;

  /// The favourite songs: their own order is the last added first.
  final bool favourites;

  const SongLookBar({
    super.key,
    required this.controller,
    required this.name,
    required this.look,
    required this.onFind,
    required this.onOrder,
    this.favourites = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String label(SongOrder o) => switch (o) {
      SongOrder.own => favourites ? l10n.songOrderLastAdded : l10n.songOrderOwn,
      SongOrder.added => l10n.songOrderAddedLast,
      SongOrder.title => l10n.songOrderTitle,
      SongOrder.artist => l10n.commonArtist,
      SongOrder.album => l10n.commonAlbum,
    };
    return PageSliver(
      child: Padding(
        padding: const EdgeInsets.only(bottom: FlumaelTokens.itemGap),
        child: Row(
          spacing: FlumaelTokens.itemGap,
          children: [
            Expanded(
              child: SearchPill(
                controller: controller,
                hint: l10n.playlistFind(name),
                onChanged: onFind,
              ),
            ),
            MenuDrop(
              menuBuilder: (context) => [
                AppMenuLabel(l10n.menuSortBy),
                for (final o in SongOrder.values)
                  if (!favourites || o != SongOrder.added)
                    AppMenuItem(
                      icon: switch (o) {
                        SongOrder.own =>
                          favourites ? AppIcons.history : AppIcons.queue_music,
                        SongOrder.added => AppIcons.history,
                        SongOrder.title => AppIcons.sort_by_alpha,
                        SongOrder.artist => AppIcons.person,
                        SongOrder.album => AppIcons.album,
                      },
                      label: label(o),
                      selected: look.order == o,
                      onPressed: () => onOrder(o),
                    ),
              ],
              builder: (context, toggle) => FlumaelIconButton(
                icon: AppIcons.sort,
                size: FlumaelTokens.controlL,
                style: FlumaelButtonStyle.soft,
                tooltip: l10n.menuOrderViewTooltipCurrent(label(look.order)),
                onTap: toggle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
