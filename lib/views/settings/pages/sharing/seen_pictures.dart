import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/discord_presence.dart';
import 'package:flumael/shared/services/discord/discord_account.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/look_cards.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/flumael_logo.dart';
import 'package:flumael/shared/widgets/icons/flumael_logo_paths.dart';
import 'package:flumael/shared/widgets/icons/server_mark.dart';
import 'package:flumael/shared/widgets/image/artwork_image.dart';
import 'package:flumael/shared/widgets/image/greyed.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final _playingProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(
    playerControllerProvider.select((s) => s.value?.playWhenReady ?? false),
  ),
);

/// What friends see of the user: who, in the corner of the cover, and the song.
class FriendsPicture extends ConsumerWidget {
  const FriendsPicture({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (enabled, private, face) = ref.watch(
      friendsControllerProvider.select(
        (s) => (s.settings.enabled, s.hidesPlaying, s.data.myAvatarKey),
      ),
    );
    final (name, color) = ref.watch(
      roomSettingsControllerProvider.select((s) => (s.displayName, s.color)),
    );
    final track = ref.watch(currentTrackProvider).value;
    final playing = track == null || ref.watch(_playingProvider);
    final artwork = ref.watch(playingArtworkProvider);
    final shown = enabled && !private;
    return SeenPicture(
      shown: shown,
      state: !enabled
          ? l10n.sharingSeenOff
          : private
          ? l10n.sharingSeenPrivate
          : playing
          ? l10n.sharingSeenListening
          : l10n.sharingSeenPaused,
      art: artwork == null
          ? const ExampleCover(size: SeenPicture.cover)
          : ArtworkImage(
              artwork: artwork,
              width: SeenPicture.cover,
              height: SeenPicture.cover,
            ),
      corner: (rim) => RoomAvatar(
        name: name,
        color: color,
        size: SeenPicture.badge,
        live: shown && playing,
        rim: rim,
        rimWidth: SeenPicture.rim,
        pictureKey: face,
      ),
      title: track?.title ?? l10n.discordPreviewTitle,
      artist: track == null ? l10n.discordPreviewArtist : track.artist,
    );
  }
}

/// What Discord shows on the user's profile: the app's icon with the badge of
/// where the music comes from, the song and how far it is. [asIfOn]: what it
/// would show, before it is turned on.
class DiscordPicture extends ConsumerWidget {
  final bool asIfOn;

  const DiscordPicture({super.key, this.asIfOn = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final discord = ref.watch(discordSettingsControllerProvider);
    final private = ref.watch(
      friendsControllerProvider.select((s) => s.hidesPlaying),
    );
    final unlinked =
        ref.watch(discordPresenceServiceProvider).needsAccount &&
        ref.watch(discordLinkStateProvider) != DiscordLink.linked;
    final track = ref.watch(currentTrackProvider).value;
    final playing = track == null || ref.watch(_playingProvider);
    final room = watchDiscordRoomLine(ref, l10n, names: discord.roomNames);
    final (badge, _) = watchDiscordBadge(ref, l10n, roomLine: room);
    final title = track?.title ?? l10n.discordPreviewTitle;
    final hidden = asIfOn
        ? null
        : !discord.enabled
        ? l10n.sharingSeenOff
        : private
        ? l10n.sharingSeenPrivate
        : unlinked
        ? l10n.sharingSeenNoAccount
        : playing
        ? null
        : l10n.sharingSeenDiscordPaused;
    return SeenPicture(
      shown: hidden == null,
      state: hidden ?? l10n.sharingSeenDiscord,
      art: const FlumaelLogo.onDiscord(size: SeenPicture.cover),
      corner: badge == null ? null : (rim) => _Badge(badge, rim: rim),
      title: room == null ? title : '$title, $room',
      artist: track == null ? l10n.discordPreviewArtist : track.artist,
      timed: true,
    );
  }
}

/// The badge of [kind], as it is on Discord's portal: in the icon's own two
/// looks (`tool/app_icon/discord.py`).
class _Badge extends StatelessWidget {
  final String kind;
  final Color rim;

  const _Badge(this.kind, {required this.rim});

  @override
  Widget build(BuildContext context) {
    final look = FlumaelTokens.of(context).isDark
        ? flumaelIconDark
        : flumaelIconLight;
    final (sign, part) = kind == 'room'
        ? (AppIcons.group, 0.55)
        : ServerMark.signOf(kind);
    return Container(
      width: SeenPicture.badge + 2 * SeenPicture.rim,
      height: SeenPicture.badge + 2 * SeenPicture.rim,
      decoration: BoxDecoration(
        color: look.ground,
        shape: BoxShape.circle,
        border: Border.all(color: rim, width: SeenPicture.rim),
      ),
      child: Icon(sign, size: SeenPicture.badge * part, color: look.note),
    );
  }
}

/// The song as the others see it, in the colour of the cover that plays: an
/// invented one where nothing does. Not [shown] it is grey, and [state] says
/// why.
class SeenPicture extends StatelessWidget {
  final bool shown;
  final String state;
  final Widget art;

  /// What stands on the cover's corner, with a border in the colour under it.
  final Widget Function(Color rim)? corner;
  final String title;
  final String? artist;

  /// Whether they see how far the song is.
  final bool timed;

  const SeenPicture({
    super.key,
    required this.shown,
    required this.state,
    required this.art,
    this.corner,
    required this.title,
    required this.artist,
    this.timed = false,
  });

  /// The side of a cover, and the room round it: its corner and the
  /// picture's are concentric, as the picture's and the card's. The words of
  /// one with a bar are no taller, so two pictures side by side are alike.
  static const double cover = 64;
  static const double _pad = FlumaelTokens.inlineGap;

  /// What stands on the corner, its border, and how far past the cover it goes.
  static const double badge = 28;
  static const double rim = 3;
  static const double _out = 3;

  @override
  Widget build(BuildContext context) {
    final off = FillLevel.control(context);
    return Consumer(
      builder: (context, ref, child) {
        final page = FlumaelTokens.of(context);
        final t = shown
            ? FlumaelTokens.cover(
                ref.watch(exampleColourProvider),
                page.brightness,
              ).onContainer
            : page;
        final ground = shown ? t.ground : off;
        Widget line(String text, TextStyle style, {int lines = 1}) => Text(
          text,
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
        return MergeSemantics(
          child: AnimatedContainer(
            duration: FlumaelMotion.state,
            curve: FlumaelMotion.curve,
            padding: const EdgeInsetsDirectional.fromSTEB(
              _pad,
              _pad,
              FlumaelTokens.boxPad,
              _pad,
            ),
            decoration: BoxDecoration(
              color: ground,
              borderRadius: BorderRadius.circular(FlumaelShape.lPlus),
            ),
            child: Row(
              children: [
                ColorFiltered(
                  colorFilter: shown ? Greyed.off : Greyed.on,
                  child: SizedBox.square(
                    dimension: cover,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        art,
                        if (corner case final corner?)
                          PositionedDirectional(
                            end: -_out,
                            bottom: -_out,
                            child: ExcludeSemantics(child: corner(ground)),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: FlumaelTokens.itemGap),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // The reason is read whole.
                      line(
                        state,
                        FlumaelTokens.caption(color: t.inkMuted),
                        lines: 3,
                      ),
                      line(
                        title,
                        FlumaelTokens.titleM(color: shown ? t.ink : t.inkMuted),
                        lines: 2,
                      ),
                      if (artist case final artist?)
                        line(artist, FlumaelTokens.body(color: t.inkMuted)),
                      if (timed)
                        _Bar(
                          on: shown ? t.ink : t.inkMuted,
                          under: t.inkDisabled,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// How far a song is, as a drawing: it does not move.
class _Bar extends StatelessWidget {
  final Color on;
  final Color under;

  const _Bar({required this.on, required this.under});

  static const double _height = 3;
  static const double _share = 0.4;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    height: _height,
    margin: const EdgeInsets.only(top: 1),
    decoration: ShapeDecoration(color: under, shape: const StadiumBorder()),
    child: FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: _share,
      child: DecoratedBox(
        decoration: ShapeDecoration(color: on, shape: const StadiumBorder()),
      ),
    ),
  );
}
