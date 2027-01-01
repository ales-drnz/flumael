import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/my_friend_link.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/discord_presence.dart';
import 'package:flumael/shared/services/discord/discord_account.dart';
import 'package:flumael/shared/services/discord/discord_sdk_client.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/library/section_frame.dart';
import 'package:flumael/shared/widgets/people/fingerprint.dart';
import 'package:flumael/shared/widgets/people/invite.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/notifications/notifications_settings.dart';
import 'package:flumael/views/settings/pages/permissions/permissions_page.dart';
import 'package:flumael/views/settings/pages/sharing/blocked_people_page.dart';
import 'package:flumael/views/settings/pages/sharing/sharing_cards.dart';
import 'package:flumael/views/settings/pages/sharing/sharing_rules_sheet.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Settings → Sharing: who one is to the others, what friends and Discord see,
/// each in a card with a picture of it, and the notifications. Every change
/// applies at once and reaches connected friends.
class SharingPage extends ConsumerWidget {
  /// Whether this build has Discord; null: as it was built.
  @visibleForTesting
  final bool? withDiscord;

  const SharingPage({super.key, this.withDiscord});

  static const String location = '/settings?tab=sharing';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(friendsControllerProvider.select((s) => s.settings));
    final c = ref.read(friendsControllerProvider.notifier);
    final anyBlocked = ref.watch(
      friendsControllerProvider.select((s) => s.data.blocked.isNotEmpty),
    );
    final discord = withDiscord ?? DiscordSdkClient.available;
    final onDiscord =
        discord &&
        ref.watch(discordSettingsControllerProvider.select((d) => d.enabled));
    final linked =
        discord && ref.watch(discordLinkStateProvider) != DiscordLink.none;

    return SettingsPage(
      title: l10n.settingsSharingTitle,
      sections: [
        const _Who(),
        SettingsColumns(
          start: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: FlumaelTokens.inlineGap,
              children: [
                // Over both cards: it rules both.
                RowGroup(
                  children: [
                    SwitchRow(
                      key: const ValueKey('sharing_private_session'),
                      leading: const IconMark(AppIcons.visibility_off),
                      title: l10n.friendsPrivateSession,
                      description: l10n.friendsPrivateSessionHelp,
                      value: s.privateSession,
                      onChanged: s.enabled || onDiscord
                          ? (v) => unawaited(
                              c.updateSettings(s.copyWith(privateSession: v)),
                            )
                          : null,
                    ),
                  ],
                ),
                LayoutBuilder(
                  builder: (context, box) => EvenColumns(
                    count: discord && box.maxWidth >= _twoFrom(context) ? 2 : 1,
                    gap: FlumaelTokens.inlineGap,
                    alike: true,
                    children: [
                      const FriendsCard(key: ValueKey('sharing_friends')),
                      if (discord)
                        const DiscordCard(key: ValueKey('sharing_discord')),
                    ],
                  ),
                ),
                // One that is linked can be unlinked with Discord off too.
                if (onDiscord || linked)
                  const RowGroup(children: [DiscordAccountRow()]),
                RowGroup(
                  children: [
                    SettingRow(
                      key: const ValueKey('sharing_rules'),
                      leading: const IconMark(AppIcons.policy),
                      title: l10n.rulesTitle,
                      onTap: () => unawaited(showSharingRules(context)),
                    ),
                    if (anyBlocked)
                      const BlockedPeopleRow(key: ValueKey('sharing_blocked')),
                  ],
                ),
              ],
            ),
          ],
          end: [
            if (!SettingsRoot.isListed(context)) ...[
              ...NotificationsSettings.parts(context, ref),
              ...PermissionsSettings.parts(context, ref, notifications: false),
            ],
          ],
        ),
      ],
    );
  }

  /// The room two cards take side by side.
  static double _twoFrom(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(560);
}

/// This device as others meet it: its picture, its name, its symbols and its
/// link.
class _Who extends ConsumerWidget {
  const _Who();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final identity = ref.watch(roomIdentityProvider).value;
    final (enabled, picture) = ref.watch(
      friendsControllerProvider.select(
        (s) => (s.settings.enabled, s.data.myAvatarKey),
      ),
    );
    final (name, color) = ref.watch(
      roomSettingsControllerProvider.select((s) => (s.displayName, s.color)),
    );
    final who = Row(
      children: [
        RoomAvatar(name: name, color: color, size: 64, pictureKey: picture),
        const SizedBox(width: FlumaelTokens.itemGap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TitleText(name, role: TitleRole.headline, maxLines: 2),
              if (identity != null) ...[
                const SizedBox(height: 2),
                Text(
                  l10n.sharingSymbolsHint,
                  style: FlumaelTokens.meta(color: t.inkMuted, height: 1.35),
                ),
              ],
            ],
          ),
        ),
      ],
    );
    final symbols = identity == null
        ? null
        : FingerprintSymbols(
            publicKey: identity.publicKey,
            size: 22,
            gap: FlumaelTokens.glyphGap,
          );
    final link = enabled ? ref.watch(myFriendLinkProvider) : null;
    final invite = Invite(
      link: link?.value,
      // Read when it is sent: the addresses change with the network.
      read: enabled
          ? () => ref.read(friendsControllerProvider.notifier).myLink()
          : null,
      qrLabel: l10n.friendsQr,
      hint: link != null && link.hasValue && link.value == null
          ? l10n.friendsAddNoLink
          : l10n.roomQrHint,
      shareLabel: l10n.friendsShareMyLink,
      copyLabel: l10n.friendsCopyMyLink,
    );
    Widget send(Widget qr) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: FlumaelTokens.inlineGap,
      children: [
        Flexible(
          child: InviteButton(invite, key: const ValueKey('sharing_send_link')),
        ),
        qr,
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InviteFold(
          invite: invite,
          builder: (context, qr) => LayoutBuilder(
            builder: (context, box) =>
                box.maxWidth >= MediaQuery.textScalerOf(context).scale(640)
                ? Row(
                    spacing: FlumaelTokens.itemGap,
                    children: [
                      Expanded(child: who),
                      ?symbols,
                      send(qr),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: FlumaelTokens.titleGap,
                    children: [
                      who,
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: FlumaelTokens.itemGap,
                        runSpacing: FlumaelTokens.titleGap,
                        children: [?symbols, send(qr)],
                      ),
                    ],
                  ),
          ),
        ),
        if (identity != null && !identity.persistent) ...[
          const SizedBox(height: FlumaelTokens.inlineGap),
          Text(
            l10n.roomIdentityTemporary,
            style: FlumaelTokens.meta(color: t.danger),
          ),
        ],
      ],
    );
  }
}
