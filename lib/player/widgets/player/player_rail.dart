import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/providers/network_wait_provider.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/cover_flight.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/player/widgets/player/player_dock.dart';
import 'package:flumael/player/widgets/player/player_progress.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/player/widgets/player/queue_drop.dart';
import 'package:flumael/player/widgets/player/track_words.dart';
import 'package:flumael/shared/widgets/flumael/dock_place.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The player's column folded, everything in it upright: the cover, the names
/// read downwards along a bar that fills from the top, the transport one
/// button under the other between shuffle and repeat, the volume, and as many of
/// the pages as the window has room for. Its cover opens the player.
class PlayerRail extends ConsumerWidget {
  /// Opens the player over the window.
  final ValueChanged<PlayerView> onOpen;

  /// Unfolds the column on one of its pages.
  final ValueChanged<PlayerView> onView;

  const PlayerRail({super.key, required this.onOpen, required this.onView});

  static const double _inset = 8;
  static const double _width = 56;

  /// Its cover is a circle, concentric with the pane's corners.
  static const double width = _width + 2 * _inset;
  static const double _play = 88;
  static const double _gap = 12;

  /// Shuffle or repeat, and the gap to the transport.
  static const double _mode = FlumaelTokens.controlM + 8;

  /// The least the names and the bar are worth.
  static const double _middle = 150;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (inRoom, canControl) = ref.watch(
      roomControlsProvider.select((c) => (c.inRoom, c.canControl)),
    );
    final dropping = ref.watch(queueDropProvider.select((p) => p != null));
    PlayerDockPage page(PlayerView page, IconData icon, String name) => (
      icon: icon,
      place: DockPlace(
        name: name,
        // It takes what is held over the column.
        selected: dropping && page == PlayerView.queue,
        onTap: () => onView(page),
        glyph: (ink) => Icon(icon, size: 24, color: ink),
      ),
    );
    // As they stand, each with how soon a low window goes without it.
    final pages = <(int, PlayerDockPage)>[
      (1, page(PlayerView.lyrics, AppIcons.lyrics, l10n.playerLyrics)),
      (0, page(PlayerView.queue, AppIcons.queue_music, l10n.playerQueue)),
      (3, page(PlayerView.info, AppIcons.info, l10n.playerInfo)),
      (
        2,
        page(
          PlayerView.room,
          AppIcons.group,
          inRoom ? l10n.roomOpen : l10n.roomListenTogether,
        ),
      ),
    ];
    return QueueDrop(
      child: Padding(
        padding: const EdgeInsets.all(_inset),
        child: LayoutBuilder(
          builder: (context, c) {
            final taken =
                _width +
                _gap * 3 +
                _middle +
                _play +
                (canControl ? 2 * _width + 16 : 0);
            bool fits(int pages, {required bool modes}) =>
                c.maxHeight -
                    taken -
                    (modes ? 2 * _mode : 0) -
                    PlayerDock.uprightFor(pages) >=
                0;
            final modes = canControl && fits(1, modes: true);
            var fit = pages.length;
            while (fit > 0 && !fits(fit, modes: modes)) {
              fit--;
            }
            return Column(
              children: [
                Pressable(
                  onTap: () => onOpen(PlayerView.cover),
                  semanticLabel: l10n.playerOpen,
                  shape: const ControlShape.pill(),
                  child: const PlayingCover(
                    size: _width,
                    radius: _width / 2,
                    flies: true,
                  ),
                ),
                const SizedBox(height: _gap),
                const Expanded(
                  child: CoverGivesWay(
                    child: PlayerProgress.upright(beside: _Names()),
                  ),
                ),
                const SizedBox(height: _gap),
                if (modes) ...const [
                  SizedBox.square(
                    dimension: FlumaelTokens.controlM,
                    child: ShuffleButton(),
                  ),
                  SizedBox(height: 8),
                ],
                if (canControl) ...const [
                  SkipButton(next: false, size: _width, fill: true),
                  SizedBox(height: 8),
                ],
                const PlayButton.wide(
                  size: _play,
                  playingCorner: FlumaelShape.lPlus,
                ),
                if (canControl) ...const [
                  SizedBox(height: 8),
                  SkipButton(next: true, size: _width, fill: true),
                ],
                if (modes) ...const [
                  SizedBox(height: 8),
                  SizedBox.square(
                    dimension: FlumaelTokens.controlM,
                    child: RepeatButton(),
                  ),
                ],
                const SizedBox(height: _gap),
                PlayerDock(
                  axis: Axis.vertical,
                  pages: [
                    for (final (rank, page) in pages)
                      if (rank < fit) page,
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The song and who plays it, on one line.
class _Names extends ConsumerWidget {
  const _Names();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final waits = ref.watch(networkWaitShownProvider);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: TrackWords(
        alignment: Alignment.centerLeft,
        builder: (context, track, _) {
          final artist = track != null && waits
              ? l10n.playerWaitingForNetwork
              : track?.artist ?? '';
          return Text.rich(
            TextSpan(
              text: track?.title ?? l10n.playerNoTrack,
              style: FlumaelTokens.titleM(
                color: track == null ? t.inkMuted : t.ink,
              ),
              children: [
                if (artist.isNotEmpty)
                  TextSpan(
                    text: '   $artist',
                    style: FlumaelTokens.meta(color: t.inkMuted),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
        },
      ),
    );
  }
}
