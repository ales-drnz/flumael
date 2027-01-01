import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/discord_presence.dart';
import 'package:flumael/shared/services/discord/discord_account.dart';
import 'package:flumael/shared/services/discord/discord_client.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/custom_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/sharing/discord_sheet.dart';
import 'package:flumael/views/settings/pages/sharing/seen_pictures.dart';
import 'package:flumael/views/settings/pages/sharing/sharing_rules_sheet.dart';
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
    return _Card(
      mark: const IconMark(AppIcons.group),
      name: l10n.friendsEnabled,
      on: s.enabled,
      onChanged: (v) async {
        if (v && !await acceptSharingRules(context, ref)) return;
        set(s.copyWith(enabled: v));
      },
      picture: const FriendsPicture(),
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

  /// The first time it says what Discord shows and receives. It is only for who
  /// is old enough: where the system does not say it, the date of birth is asked,
  /// with no hint of the age.
  Future<void> _turn(
    BuildContext context,
    WidgetRef ref, {
    required bool on,
  }) async {
    final n = ref.read(discordSettingsControllerProvider.notifier);
    if (!on) return n.setEnabled(false);
    var age = n.checkAge();
    if (age != DiscordAge.tooYoung && !n.wasTurnedOn()) {
      final answer = await showDiscordSheet(
        context,
        askBirth: age == DiscordAge.unknown,
      );
      if (answer == null) return;
      if (answer.birth case final birth?) {
        age = await n.giveBirth(year: birth.year, month: birth.month);
      }
    }
    // The system may have said it meanwhile.
    if (age != DiscordAge.tooYoung) await n.setEnabled(true);
    if (n.checkAge() == DiscordAge.tooYoung && context.mounted) {
      await showTooYoungSheet(context);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final discord = ref.watch(discordSettingsControllerProvider);
    final n = ref.read(discordSettingsControllerProvider.notifier);
    return _Card(
      mark: const IconMark(CustomIcons.discord, part: 0.72),
      name: 'Discord',
      on: discord.enabled,
      onChanged: (v) => unawaited(_turn(context, ref, on: v)),
      picture: const DiscordPicture(),
      words: l10n.settingsAppearanceDiscordRpcSubtitle,
      choice: l10n.settingsAppearanceDiscordRoomNamesTitle,
      chosen: discord.roomNames,
      onChosen: n.setRoomNames,
    );
  }
}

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
