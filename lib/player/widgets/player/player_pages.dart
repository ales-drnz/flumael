import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/widgets/lyrics/lyrics_view.dart';
import 'package:flumael/player/widgets/player/more_below.dart';
import 'package:flumael/player/widgets/player/player_queue.dart';
import 'package:flumael/shared/widgets/flumael/button_groups.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/section_change.dart';
import 'package:flumael/shared/widgets/track_info/track_info_view.dart';
import 'package:flumael/views/room/room_view.dart';
import 'package:material_ui/material_ui.dart';

/// The player's pages, one of them chosen or none. The one shown, chosen again,
/// gives the cover back.
class PlayerPages extends StatelessWidget {
  final PlayerView view;
  final ValueChanged<PlayerView> onView;
  final bool expand;

  const PlayerPages({
    super.key,
    required this.view,
    required this.onView,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // On the bare field the quietest fill is too faint for a control.
    return FillLevel(
      surface: FillSurface.sheet,
      child: ConnectedButtonGroup<PlayerView>(
        expand: expand,
        selected: view,
        items: [
          GroupItem(PlayerView.lyrics, l10n.playerLyrics),
          GroupItem(PlayerView.queue, l10n.playerQueue),
          GroupItem(PlayerView.info, l10n.playerInfo),
          GroupItem(PlayerView.room, l10n.roomTab),
        ],
        onSelected: (page) => onView(page == view ? PlayerView.cover : page),
      ),
    );
  }
}

/// The page itself, one giving way to the next.
class PlayerPanel extends StatelessWidget {
  final PlayerView view;
  final double inset;

  /// Where a page starts beside the cover: at the cover's top. The lyrics
  /// have the whole height, their line in the middle of it.
  final double top;

  /// What stands over the queue, and comes and goes with it: over the pages
  /// it would move them all.
  final Widget? queueHead;

  /// Leaves the details of a track that is not the one playing.
  final VoidCallback? onInfoClose;

  const PlayerPanel({
    super.key,
    required this.view,
    required this.inset,
    this.top = 0,
    this.queueHead,
    this.onInfoClose,
  });

  @override
  Widget build(BuildContext context) => PageInset(
    inset: inset,
    child: SectionChange(
      of: view,
      place: view == PlayerView.cover ? null : view.index,
      child: SizedBox.expand(
        child: Padding(
          padding: EdgeInsets.only(top: view == PlayerView.lyrics ? 0 : top),
          child: switch (view) {
            PlayerView.cover => const SizedBox.shrink(),
            PlayerView.lyrics => const LyricsView(),
            PlayerView.queue => switch (queueHead) {
              null => const MoreBelow(child: PlayerQueue()),
              final head => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  head,
                  const Expanded(child: MoreBelow(child: PlayerQueue())),
                ],
              ),
            },
            PlayerView.info => MoreBelow(
              child: TrackInfoView.player(onClose: onInfoClose),
            ),
            PlayerView.room => const MoreBelow(child: RoomView()),
          },
        ),
      ),
    ),
  );
}
