import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/shared/providers/discord_presence.dart';
import 'package:flumael/shared/services/discord/discord_account.dart';
import 'package:flumael/shared/services/discord/discord_client.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/shared/widgets/flumael/look_cards.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/custom_icons.dart';
import 'package:flumael/shared/widgets/icons/flumael_logo.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/image/artwork_image.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What friends see, and whether this device can be found by who is not one.
class FriendsCard extends ConsumerWidget {
  const FriendsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(friendsControllerProvider.select((s) => s.settings));
    final c = ref.read(friendsControllerProvider.notifier);
    void set(FriendsSettings next) => unawaited(c.updateSettings(next));
    final track = ref.watch(currentTrackProvider).value;
    final playing = ref.watch(_playingProvider);
    final artwork = ref.watch(playingArtworkProvider);
    return _Card(
      mark: const IconMark(AppIcons.group),
      name: l10n.friendsEnabled,
      on: s.enabled,
      onChanged: (v) => set(s.copyWith(enabled: v)),
      picture: _Seen(
        shown: s.enabled && !s.privateSession,
        state: !s.enabled
            ? l10n.sharingSeenOff
            : s.privateSession
            ? l10n.sharingSeenPrivate
            : track != null && !playing
            ? l10n.sharingSeenPaused
            : l10n.sharingSeenListening,
        art: artwork == null
            ? const ExampleCover(size: _Seen.cover)
            : ArtworkImage(
                artwork: artwork,
                width: _Seen.cover,
                height: _Seen.cover,
              ),
        title: track?.title ?? l10n.discordPreviewTitle,
        artist: track == null ? l10n.discordPreviewArtist : track.artist,
      ),
      words: l10n.friendsEnabledHelp,
      choice: l10n.friendsDiscoverable,
      chosen: s.discoverable,
      onChosen: (v) => set(s.copyWith(discoverable: v)),
    );
  }
}

/// What Discord shows on the user's profile: the app's icon in the theme's
/// look, the song with who is in the room, the artist.
class DiscordCard extends ConsumerWidget {
  const DiscordCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final discord = ref.watch(discordSettingsControllerProvider);
    final n = ref.read(discordSettingsControllerProvider.notifier);
    final private = ref.watch(
      friendsControllerProvider.select((s) => s.settings.privateSession),
    );
    final unlinked =
        ref.watch(discordPresenceServiceProvider).needsAccount &&
        ref.watch(discordLinkStateProvider) != DiscordLink.linked;
    final track = ref.watch(currentTrackProvider).value;
    final playing = ref.watch(_playingProvider);
    final room = watchDiscordRoomLine(ref, l10n, names: discord.roomNames);
    final title = track?.title ?? l10n.discordPreviewTitle;
    return _Card(
      mark: const IconMark(CustomIcons.discord, part: 0.72),
      name: 'Discord',
      on: discord.enabled,
      onChanged: n.setEnabled,
      picture: _Seen(
        shown: discord.enabled && !private && !unlinked,
        state: !discord.enabled
            ? l10n.sharingSeenOff
            : private
            ? l10n.sharingSeenPrivate
            : unlinked
            ? l10n.sharingSeenNoAccount
            : track != null && !playing
            ? l10n.sharingSeenDiscordPaused
            : l10n.sharingSeenDiscord,
        art: const FlumaelLogo.onDiscord(size: _Seen.cover),
        title: room == null ? title : '$title, $room',
        artist: track == null ? l10n.discordPreviewArtist : track.artist,
      ),
      words: l10n.settingsAppearanceDiscordRpcSubtitle,
      choice: l10n.settingsAppearanceDiscordRoomNamesTitle,
      chosen: discord.roomNames,
      onChosen: n.setRoomNames,
    );
  }
}

final _playingProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(
    playerControllerProvider.select((s) => s.value?.playWhenReady ?? false),
  ),
);

/// Who sees the user: a mark, a name and its switch, a [picture] of exactly
/// what they see, a line of [words] and one more [choice]. As tall as the one
/// beside it, with the choice at the foot.
class _Card extends StatelessWidget {
  final Widget mark;
  final String name;
  final bool on;
  final ValueChanged<bool> onChanged;
  final Widget picture;
  final String words;
  final String choice;
  final bool chosen;
  final ValueChanged<bool> onChosen;

  /// A line with a switch, as tall as a touch needs, and what is left in it
  /// over a mark and over a switch.
  static const double _line = 48;
  static const double _overMark = (_line - 40) / 2;
  static const double _overSwitch = (_line - FlumaelSwitch.height) / 2;

  const _Card({
    required this.mark,
    required this.name,
    required this.on,
    required this.onChanged,
    required this.picture,
    required this.words,
    required this.choice,
    required this.chosen,
    required this.onChosen,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    // The switch says its words itself. [inset] is what is left over and
    // under what the line shows in the room a touch needs.
    Widget line(
      List<Widget> before,
      Widget text,
      String label,
      bool value,
      ValueChanged<bool>? onChanged, {
      required double inset,
    }) => ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _line),
      child: Row(
        children: [
          ...before,
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: inset),
              child: ExcludeSemantics(child: text),
            ),
          ),
          const SizedBox(width: FlumaelTokens.controlGap),
          FlumaelSwitch(
            value: value,
            onChanged: onChanged,
            semanticLabel: label,
          ),
        ],
      ),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Segment(
        place: RowPlace.only,
        corner: FlumaelShape.pane,
        child: Padding(
          // The mark and the last switch are as far from the edge as from the
          // side.
          padding: const EdgeInsets.only(
            top: FlumaelTokens.rowInset - _overMark,
            bottom: FlumaelTokens.rowInset - _overSwitch,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: FlumaelTokens.controlGap - _overSwitch,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: FlumaelTokens.controlGap,
                children: [
                  line(
                    [mark, const SizedBox(width: FlumaelTokens.controlGap)],
                    Text(name, style: FlumaelTokens.titleL(color: t.ink)),
                    name,
                    on,
                    onChanged,
                    inset: _overMark,
                  ),
                  picture,
                  Text(
                    words,
                    style: FlumaelTokens.meta(color: t.inkMuted, height: 1.35),
                  ),
                ],
              ),
              line(
                const [],
                Text(
                  choice,
                  style: FlumaelTokens.titleS(
                    color: on ? t.ink : t.inkDisabled,
                  ),
                ),
                choice,
                chosen,
                on ? onChosen : null,
                inset: _overSwitch,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The song as the others see it, in the colour of the cover that plays: an
/// invented one where nothing does. Not [shown] it is grey, and [state] says
/// why.
class _Seen extends StatelessWidget {
  final bool shown;
  final String state;
  final Widget art;
  final String title;
  final String? artist;

  const _Seen({
    required this.shown,
    required this.state,
    required this.art,
    required this.title,
    required this.artist,
  });

  /// The side of a cover, and the room round it: its corner and the
  /// picture's are concentric, as the picture's and the card's.
  static const double cover = 64;
  static const double _pad = FlumaelTokens.inlineGap;

  static const ColorFilter _asIs = ColorFilter.matrix([
    1, 0, 0, 0, 0, //
    0, 1, 0, 0, 0, //
    0, 0, 1, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);
  static const ColorFilter _grey = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 0.5, 0, //
  ]);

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
              color: shown ? t.ground : off,
              borderRadius: BorderRadius.circular(FlumaelShape.lPlus),
            ),
            child: Row(
              children: [
                ColorFiltered(
                  colorFilter: shown ? _asIs : _grey,
                  child: SizedBox.square(dimension: _Seen.cover, child: art),
                ),
                const SizedBox(width: FlumaelTokens.controlGap),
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

/// The linked account, and the button that links or unlinks it.
class DiscordAccountRow extends ConsumerWidget implements SegmentRow {
  const DiscordAccountRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final presence = ref.watch(discordPresenceServiceProvider);
    final link = ref.watch(discordLinkStateProvider);

    Future<void> run(Future<void> Function() action) async {
      try {
        await action();
      } on DiscordException catch (e) {
        if (e.cancelled || !context.mounted) return;
        await ErrorDialog.show(
          context,
          l10n.discordAccountFailed,
          l10n.discordAccountFailedWhy,
        );
      }
    }

    final (label, action) = switch (link) {
      DiscordLink.none => (l10n.discordAccountLink, presence.link),
      DiscordLink.linking => (l10n.commonCancel, presence.cancelLink),
      DiscordLink.linked => (l10n.discordAccountUnlink, presence.unlink),
    };
    return SettingRow(
      leading: const IconMark(AppIcons.person),
      title: l10n.discordAccountTitle,
      description: switch (link) {
        DiscordLink.none when presence.needsAccount =>
          l10n.discordAccountNeeded,
        DiscordLink.none => l10n.discordAccountOptional,
        DiscordLink.linking => l10n.discordAccountLinking,
        DiscordLink.linked => l10n.discordAccountLinked,
      },
      control: FlumaelButton(
        label: label,
        style: FlumaelButtonStyle.soft,
        onTap: () => unawaited(run(action)),
      ),
    );
  }
}
