import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/providers/network_wait_provider.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/cover_flight.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/player/widgets/player/player_progress.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/player/widgets/player/room_line.dart';
import 'package:flumael/player/widgets/player/track_deck.dart';
import 'package:flumael/player/widgets/player/track_travel.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The player as a phone shows it at rest: what fills a pill [height] high,
/// which the shell cuts and paints. A tap anywhere but on its buttons opens
/// it ([onOpen]).
class PlayerStrip extends ConsumerStatefulWidget {
  final VoidCallback onOpen;

  const PlayerStrip({super.key, required this.onOpen});

  static const double height = 64;
  static const double cover = 48;
  static const double _padding = 8;

  /// Its texts grow with the reader's size only so far as they still fit
  /// over the progress.
  static const double maxTextScale = 1.2;

  @override
  ConsumerState<PlayerStrip> createState() => _PlayerStripState();
}

class _PlayerStripState extends ConsumerState<PlayerStrip> {
  static const double _cover = PlayerStrip.cover;

  final _places = <String, double>{};

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final (inRoom, canControl) = ref.watch(
      roomControlsProvider.select((c) => (c.inRoom, c.canControl)),
    );
    final waits = ref.watch(networkWaitShownProvider);
    final travel = PlayerTravel.maybeOf(context);
    Widget names(PlayableTrack? track, {bool here = true}) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TravelStop(
          here ? travel : null,
          TravelEnd.fromNames,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track?.title ?? l10n.playerNoTrack,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FlumaelTokens.titleM(
                  color: track == null ? t.inkMuted : t.ink,
                ).copyWith(height: 1.25),
              ),
              if (!inRoom &&
                  track != null &&
                  (waits || (track.artist ?? '').isNotEmpty))
                Text(
                  waits ? l10n.playerWaitingForNetwork : track.artist!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FlumaelTokens.meta(color: t.inkMuted, height: 1.25),
                ),
            ],
          ),
        ),
        if (inRoom) const RoomLine.pill(),
      ],
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: PlayerStrip.maxTextScale,
      child: SizedBox(
        height: PlayerStrip.height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: PlayerStrip._padding),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  hint: l10n.playerOpen,
                  child: Pressable(
                    onTap: widget.onOpen,
                    child: ClipRect(
                      clipper: const _StripClip(),
                      child: Stack(
                        fit: StackFit.expand,
                        clipBehavior: Clip.none,
                        children: [
                          // The cover, the names and the line go together:
                          // nothing passes over anything else.
                          TrackDeck(
                            still: () =>
                                CoverFlight.maybeOf(context)?.flying ?? false,
                            builder: (context, track, here) => Row(
                              children: [
                                switch (TrackCover.playing(
                                  track: track,
                                  size: _cover,
                                  radius: _cover / 2,
                                )) {
                                  final it when here => CoverSpot(
                                    radius: _cover / 2,
                                    child: it,
                                  ),
                                  final it => it,
                                },
                                const SizedBox(width: FlumaelTokens.controlGap),
                                Expanded(
                                  child: CoverGivesWay(
                                    child: track == null
                                        ? Align(
                                            alignment: Alignment.centerLeft,
                                            child: names(null),
                                          )
                                        : Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 8,
                                            ),
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.end,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              spacing: 4,
                                              children: [
                                                names(track, here: here),
                                                PlayerLine(
                                                  trackId: track.id,
                                                  places: _places,
                                                  here: here,
                                                ),
                                              ],
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: FlumaelTokens.inlineGap),
              if (canControl) ...const [
                SkipButton(next: true),
                SizedBox(width: 4),
              ],
              TravelStop(
                travel,
                TravelEnd.fromPlay,
                child: const PlayButton.round(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// All of the strip but its left end, where the pill's own cut is.
class _StripClip extends CustomClipper<Rect> {
  const _StripClip();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-PlayerStrip._padding, 0, size.width, size.height);

  @override
  bool shouldReclip(_StripClip old) => false;
}
