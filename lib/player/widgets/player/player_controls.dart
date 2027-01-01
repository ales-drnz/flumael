import 'dart:async';

import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/queued_servers.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/track_travel.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/button_groups.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/glyph_swap.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/favourite_words.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:material_ui/material_ui.dart';

/// Whether a track is loaded at all: without one every control is disabled.
final _hasTrackProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(currentTrackProvider.select((s) => s.value != null)),
);

/// What Play shows and whether it answers. [here]: a pause is this device's
/// alone.
final playStateProvider =
    Provider.autoDispose<({bool playing, bool enabled, bool here})>((ref) {
      final playing = ref.watch(
        playerControllerProvider.select((s) => s.value?.playWhenReady ?? false),
      );
      final room = ref.watch(
        roomControlsProvider.select(
          (c) => (canControl: c.canControl, held: c.held, here: c.pausesHere),
        ),
      );
      return (
        playing: playing,
        // While the room itself is paused, only who controls it can start it.
        enabled:
            ref.watch(_hasTrackProvider) &&
            (room.canControl || room.held || playing),
        here: room.here,
      );
    });

/// Whether Play draws its ring: one answer for every button that shows it, so
/// the ring does not start anew where Play goes.
final playLoadingProvider = NotifierProvider.autoDispose<_PlayLoading, bool>(
  _PlayLoading.new,
);

class _PlayLoading extends Notifier<bool> {
  @override
  bool build() {
    Timer? delay;
    ref
      ..onDispose(() => delay?.cancel())
      ..listen(
        playerControllerProvider.select(
          (s) => s.value?.processing == PlaybackProcessing.buffering,
        ),
        (before, loading) {
          delay?.cancel();
          if (loading) {
            delay = Timer(PlayButton.loadingDelay, () => state = true);
          } else if (before != null) {
            state = false;
          }
        },
        fireImmediately: true,
      );
    return false;
  }
}

/// The play/pause button, inverted on the player's field. In a transport it
/// is as wide as its place and squares its corners to [playingCorner] while
/// it plays; [round], it is a circle in both states.
///
/// Loading (a file being opened, a stall for the cache) draws a ring inside
/// the button after [loadingDelay], so a local file does not flash it on
/// every track change. What it announces follows: "Pause, loading".
class PlayButton extends ConsumerWidget {
  final double size;
  final double? playingCorner;
  final bool round;

  const PlayButton.round({super.key})
    : size = FlumaelTokens.controlL,
      round = true,
      playingCorner = null;

  const PlayButton.wide({
    super.key,
    required this.size,
    required double this.playingCorner,
  }) : round = false;

  static const Duration loadingDelay = Duration(milliseconds: 300);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:playing, :enabled, :here) = ref.watch(playStateProvider);
    final loading = ref.watch(playLoadingProvider);
    final notifier = ref.read(playerControllerProvider.notifier);
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final action = switch ((playing, here && enabled)) {
      (true, true) => l10n.playerPauseHere,
      (true, false) => l10n.pause,
      (false, true) => l10n.playerResumeHere,
      (false, false) => l10n.play,
    };
    return Stack(
      alignment: Alignment.center,
      children: [
        FlumaelIconButton(
          icon: playing ? AppIcons.pause : AppIcons.play_arrow,
          tooltip: loading ? l10n.playButtonLoading(action) : action,
          size: size,
          iconSize: round ? null : 32,
          filled: true,
          round: round,
          width: round ? IconButtonWidth.square : IconButtonWidth.fill,
          corner: playing ? playingCorner : null,
          onTap: enabled ? (playing ? notifier.pause : notifier.play) : null,
        ),
        if (loading) PlayRing(color: enabled ? t.onPrimary : t.inkDisabled),
      ],
    );
  }
}

/// What a room's guest who may only listen has in the place of the transport:
/// one button that says what it does, on this device alone.
class HereButton extends ConsumerWidget {
  final double height;
  final double playingCorner;

  const HereButton({
    super.key,
    required this.height,
    required this.playingCorner,
  });

  static const double glyph = 28;
  static const double gap = FlumaelTokens.inlineGap;

  /// While the room itself is paused there is nothing to do here.
  static String wordOf(
    AppLocalizations l10n, {
    required bool playing,
    required bool enabled,
  }) => !enabled
      ? l10n.playerRoomPaused
      : playing
      ? l10n.playerPauseHere
      : l10n.playerResumeHere;

  static TextStyle styleOf(Color ink) => FlumaelTokens.titleM(color: ink);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final play = ref.watch(playStateProvider);
    final playing = play.playing;
    final loading = ref.watch(playLoadingProvider);
    final notifier = ref.read(playerControllerProvider.notifier);
    final word = wordOf(l10n, playing: playing, enabled: play.enabled);
    final ink = play.enabled ? t.onPrimary : t.inkDisabled;
    return Pressable(
      onTap: !play.enabled
          ? null
          : playing
          ? notifier.pause
          : notifier.play,
      semanticLabel: loading ? l10n.playButtonLoading(word) : word,
      shape: playing
          ? ControlShape.rounded(playingCorner)
          : const ControlShape.pill(),
      pressedShape: ControlSize.near(height).pressedShape,
      fill: play.enabled ? t.primary : t.disabledFill,
      overlayColor: ink,
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: height / 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox.square(
                dimension: glyph,
                child: loading
                    ? ControlSpinner(size: glyph, color: ink)
                    : ControlInk(
                        color: ink,
                        builder: (context, ink) => GlyphSwap(
                          playing ? AppIcons.pause : AppIcons.play_arrow,
                          size: glyph,
                          color: ink,
                        ),
                      ),
              ),
              const SizedBox(width: gap),
              Flexible(
                child: ControlInk(
                  color: ink,
                  builder: (context, ink) => Text(
                    word,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: styleOf(ink),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The loading ring in a play button of any size.
class PlayRing extends StatelessWidget {
  final Color color;

  const PlayRing({super.key, required this.color});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: SizedBox.square(
        dimension: FlumaelTokens.controlM,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          trackGap: 2,
          color: color,
          backgroundColor: color.withValues(alpha: 0.28),
          value: FlumaelMotion.reduced(context) ? 0.25 : null,
        ),
      ),
    ),
  );
}

/// Previous or next: a bare glyph, or a tonal button as wide as its place
/// in the transport ([fill]).
class SkipButton extends ConsumerWidget {
  final bool next;
  final double size;
  final bool fill;

  const SkipButton({
    super.key,
    required this.next,
    this.size = FlumaelTokens.controlL,
    this.fill = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final enabled =
        ref.watch(_hasTrackProvider) &&
        ref.watch(roomControlsProvider.select((c) => c.canControl));
    final notifier = ref.read(playerControllerProvider.notifier);
    return FlumaelIconButton(
      icon: next ? AppIcons.skip_next : AppIcons.skip_previous,
      size: size,
      iconSize: fill ? 28 : null,
      style: fill ? FlumaelButtonStyle.soft : null,
      width: fill ? IconButtonWidth.fill : IconButtonWidth.square,
      tooltip: next ? l10n.nextTrack : l10n.previousTrack,
      onTap: !enabled
          ? null
          : next
          ? notifier.skipToNext
          : notifier.skipToPrevious,
    );
  }
}

/// Previous, play and next with shuffle and repeat at their ends, sharing the
/// width: the one held grows and its neighbours give way. A room's guest who
/// may only listen has one [HereButton] in their place.
class PlayerTransport extends ConsumerWidget {
  final double height;
  final double playingCorner;

  final double gap;

  /// Carries Play to the header of a phone's sheet.
  final SheetTravel? travel;

  /// The open player's in a wide window: with shuffle and repeat at its ends,
  /// as in the docked one.
  const PlayerTransport.wide({super.key})
    : travel = null,
      height = 64,
      playingCorner = FlumaelShape.lPlus,
      gap = FlumaelTokens.inlineGap;

  /// What shuffle and repeat add to the width of [PlayerTransport.wide].
  static const double modesWidth =
      2 * (FlumaelTokens.controlL + FlumaelTokens.inlineGap);

  /// How large shuffle and repeat are beside circles of [height]: a size less,
  /// in every player.
  static double modeFor(double height) => height >= 80
      ? FlumaelTokens.controlXL
      : height >= 64
      ? FlumaelTokens.controlL
      : FlumaelTokens.controlM;

  /// The docked player's, [width] wide: with shuffle and repeat at its ends,
  /// and lower where Play would have no room to stand out.
  const PlayerTransport.docked({super.key, required double width})
    : travel = null,
      height = width < 300 ? FlumaelTokens.controlL : FlumaelTokens.controlXL,
      playingCorner = FlumaelShape.l,
      gap = width < 300 ? 4 : FlumaelTokens.inlineGap;

  const PlayerTransport._({
    super.key,
    required this.height,
    required this.playingCorner,
    required this.gap,
    this.travel,
  });

  /// The open player's in a narrow window, [width] wide: as high as leaves
  /// Play well wider than the circles beside it, and never the highest where
  /// the window is not [tall].
  factory PlayerTransport.phone({
    Key? key,
    required double width,
    required bool tall,
    SheetTravel? travel,
  }) {
    for (final (height, corner, gap) in const [
      (80.0, FlumaelShape.xl, FlumaelTokens.inlineGap),
      (64.0, FlumaelShape.lPlus, FlumaelTokens.inlineGap),
      (FlumaelTokens.controlXL, FlumaelShape.l, FlumaelTokens.inlineGap),
    ]) {
      if (height == 80 && !tall) continue;
      final play = width - 2 * modeFor(height) - 2 * height - 4 * gap;
      if (play < 1.5 * height) continue;
      return PlayerTransport._(
        key: key,
        height: height,
        playingCorner: corner,
        gap: gap,
        travel: travel,
      );
    }
    return PlayerTransport._(
      key: key,
      height: FlumaelTokens.controlL,
      playingCorner: FlumaelShape.l,
      gap: 4,
      travel: travel,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(roomControlsProvider.select((c) => c.canControl))
      ? _group()
      : SizedBox(
          height: height,
          child: Center(child: _play(_here())),
        );

  /// In the room the transport has, and never as tall as the largest: it is as
  /// wide as the player.
  Widget _here() {
    final low = height >= 80;
    return HereButton(
      height: low ? FlumaelTokens.controlXL : height,
      playingCorner: low ? FlumaelShape.l : playingCorner,
    );
  }

  /// Where Play comes to from the pill, and leaves from for the sheet.
  Widget _play(Widget child) =>
      TravelStop.open(travel, TravelEnd.fromPlay, child: child);

  Widget _group() => ReactiveButtonGroup(
    gap: gap,
    items: [
      ReactiveItem.fixed(
        modeFor(height),
        child: ShuffleButton(size: modeFor(height)),
      ),
      // Circles: what is left is Play's, the one that stands out.
      ReactiveItem.fixed(
        height,
        child: SkipButton(next: false, size: height, fill: true),
      ),
      ReactiveItem(
        child: _play(
          PlayButton.wide(size: height, playingCorner: playingCorner),
        ),
      ),
      ReactiveItem.fixed(
        height,
        child: SkipButton(next: true, size: height, fill: true),
      ),
      ReactiveItem.fixed(
        modeFor(height),
        child: RepeatButton(size: modeFor(height)),
      ),
    ],
  );
}

/// Whether shuffle and repeat may be changed: a room's are the host's alone.
bool _canShuffleRepeat(WidgetRef ref) =>
    ref.watch(_hasTrackProvider) &&
    ref.watch(roomControlsProvider.select((c) => c.canShuffleRepeat));

/// As wide as its place, with a fill while off too.
class ShuffleButton extends ConsumerWidget {
  final double size;

  /// Says what it does in a word too.
  final bool worded;

  const ShuffleButton({
    super.key,
    this.size = FlumaelTokens.controlM,
    this.worded = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final on = ref.watch(
      playerControllerProvider.select((s) => s.value?.shuffle ?? false),
    );
    return FlumaelIconButton(
      icon: AppIcons.shuffle,
      size: size,
      style: FlumaelButtonStyle.soft,
      width: IconButtonWidth.fill,
      toggled: on,
      tooltip: on ? l10n.shuffleOn : l10n.shuffleOff,
      word: worded ? l10n.commonShuffle : null,
      onTap: _canShuffleRepeat(ref)
          ? ref.read(playerControllerProvider.notifier).toggleShuffle
          : null,
    );
  }
}

class RepeatButton extends ConsumerWidget {
  final double size;

  /// Says how it repeats in a few words too.
  final bool worded;

  const RepeatButton({
    super.key,
    this.size = FlumaelTokens.controlM,
    this.worded = false,
  });

  static String wordOf(AppLocalizations l10n, TrackRepeatMode mode) =>
      switch (mode) {
        TrackRepeatMode.off => l10n.menuBarRepeat,
        TrackRepeatMode.all => l10n.playerRepeatAll,
        TrackRepeatMode.one => l10n.playerRepeatOne,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final mode = ref.watch(
      playerControllerProvider.select(
        (s) => s.value?.repeatMode ?? TrackRepeatMode.off,
      ),
    );
    return FlumaelIconButton(
      icon: mode == TrackRepeatMode.one ? AppIcons.repeat_one : AppIcons.repeat,
      size: size,
      style: FlumaelButtonStyle.soft,
      width: IconButtonWidth.fill,
      toggled: mode != TrackRepeatMode.off,
      tooltip: mode.accessibilityLabel(l10n),
      word: worded ? wordOf(l10n, mode) : null,
      onTap: _canShuffleRepeat(ref)
          ? ref.read(playerControllerProvider.notifier).cycleRepeatMode
          : null,
    );
  }
}

/// The playing track's heart, through the favourites repository like every
/// other heart. Absent for a room's track: its id is the host's.
/// A track of a server no longer in use is a favourite there, for as long as
/// that server can be asked.
class PlayingHeart extends ConsumerWidget {
  final double size;

  const PlayingHeart({super.key, this.size = FlumaelTokens.controlL});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final track = ref.watch(currentTrackProvider.select((s) => s.value));
    if (track?.room != null) return const SizedBox.shrink();
    final entity = track?.track;
    final elsewhere =
        track != null && !track.isFromOwnServer(ref.watch(ownServerIdProvider))
        ? track.serverId
        : null;
    final service = elsewhere == null
        ? null
        : ref.read(queuedServersProvider).serviceFor(track!);
    if (elsewhere != null && service == null) return const SizedBox.shrink();
    final ProviderListenable<FavoritesState> favourites = elsewhere == null
        ? favoritesRepositoryProvider
        : favoritesOfServerProvider(elsewhere);
    final favorite =
        entity != null &&
        ref.watch(
          favourites.select(
            (r) => r.effectiveFavorite(
              entity.id,
              serverIsFavorite: entity.isFavorite,
            ),
          ),
        );
    return FlumaelIconButton(
      icon: favorite ? AppIcons.favorite : AppIcons.favorite_line,
      size: size,
      toggled: favorite,
      toggledFill: false,
      tooltip: favorite
          ? l10n.playerRemoveFromFavorites
          : l10n.playerAddToFavorites,
      onTap: entity == null
          ? null
          : () async {
              final messenger = ScaffoldMessenger.maybeOf(context);
              try {
                final told = await (elsewhere == null
                    ? toggleFavorite(ref, entity)
                    : toggleFavoriteOf(
                        ref,
                        entity,
                        server: elsewhere,
                        service: service!,
                      ));
                if (!told) {
                  showAppMessage(
                    messenger,
                    favouriteWords(l10n, added: !favorite, told: false),
                  );
                }
              } catch (e, s) {
                ErrorReporter.report(
                  e,
                  s,
                  source: 'player',
                  context: 'favorite',
                );
                if (context.mounted) {
                  unawaited(
                    ErrorDialog.failure(context, l10n.menuFavoriteFailed, e),
                  );
                }
              }
            },
    );
  }
}
