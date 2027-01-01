import 'dart:async';

import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_server.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/copy_button.dart';
import 'package:flumael/shared/widgets/flumael/equal_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/on_edge.dart';
import 'package:flumael/shared/widgets/flumael/section_change.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/people/fingerprint.dart';
import 'package:flumael/shared/widgets/people/invite.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/room/room_people.dart';
import 'package:flumael/views/room/room_permissions.dart';
import 'package:flumael/views/room/room_request_sheet.dart';
import 'package:flumael/views/room/room_settings_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The room this device hosts: its name, who is at the door, who is here, the
/// way in and the way to close it.
class RoomHostView extends ConsumerWidget {
  const RoomHostView({super.key});

  Future<void> _end(BuildContext context, WidgetRef ref) async {
    final host = ref.read(roomHostProvider.notifier);
    final guests = ref.read(roomHostProvider)?.guests.length ?? 0;
    final l10n = AppLocalizations.of(context);
    final ok = await showDestructiveConfirm(
      context,
      title: l10n.roomEndConfirmTitle,
      message: l10n.roomEndConfirmBody(guests),
      confirmLabel: l10n.roomEnd,
    );
    if (ok) await host.end();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(roomHostProvider);
    if (st == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    // With nobody here only the way in matters. Someone at the door does not
    // take the code away from who is pointing a camera at it.
    final alone = st.guests.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(state: st),
        HeightFollow(
          child: st.requests.isEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: FlumaelTokens.titleGap),
                  child: RowGroup(
                    children: [
                      for (final r in st.requests)
                        _RequestRow(key: ValueKey(r.id), request: r),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: FlumaelTokens.sectionGapDense),
        HeightFollow(
          child: alone
              ? null
              : Padding(
                  padding: const EdgeInsets.only(
                    bottom: FlumaelTokens.sectionGapDense,
                  ),
                  child: RoomPeople(
                    members: st.members,
                    me: st.members.where((m) => m.isHost).firstOrNull?.id,
                    playing: ref.watch(
                      playerControllerProvider.select(
                        (s) => s.value?.playWhenReady ?? false,
                      ),
                    ),
                    onTap: (m) => showRoomPersonSheet(context, m),
                  ),
                ),
        ),
        _Invite(state: st, alone: alone),
        const SizedBox(height: FlumaelTokens.titleGap),
        FlumaelButton(
          label: l10n.roomEnd,
          style: FlumaelButtonStyle.soft,
          expand: true,
          onTap: () => unawaited(_end(context, ref)),
        ),
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  final RoomHostState state;
  const _Header({required this.state});

  Future<void> _rename(BuildContext context, RoomHost host) async {
    final l10n = AppLocalizations.of(context);
    final name = await showTextInputSheet(
      context,
      title: l10n.roomRename,
      label: l10n.roomNameLabel,
      initial: state.name,
      confirmLabel: l10n.commonSave,
      validate: (v) => v.trim().isEmpty ? l10n.roomNameRequired : null,
    );
    if (name != null) host.rename(name);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final host = ref.read(roomHostProvider.notifier);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: TitleText(
                  state.name,
                  role: TitleRole.headline,
                  maxLines: 2,
                ),
              ),
              const SizedBox(height: FlumaelTokens.subtitleGap),
              Text(
                l10n.roomPeople(state.members.length),
                style: FlumaelTokens.meta(color: t.inkMuted),
              ),
            ],
          ),
        ),
        const SizedBox(width: FlumaelTokens.controlGap),
        OnEdge.glyph(
          child: MenuButton(
            icon: AppIcons.more_horiz,
            tooltip: l10n.menuMoreOptionsFor(state.name),
            // The page's own context: the menu's is gone once it closes.
            menuBuilder: (_) => [
              AppMenuItem(
                icon: AppIcons.edit,
                label: l10n.roomRename,
                onPressed: () => _rename(context, host),
              ),
              AppMenuItem(
                icon: AppIcons.tune,
                label: l10n.roomSettingsTitle,
                onPressed: () => showRoomSettings(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The way in, in one card: the invite, with the code while the room asks for
/// one, and who may find the room.
class _Invite extends ConsumerWidget {
  final RoomHostState state;

  /// Nobody is here yet: the code for a camera is in sight. With people here
  /// it is folded under the button.
  final bool alone;
  const _Invite({required this.state, required this.alone});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // An open room lets in whoever finds it: its code would do nothing.
    final code = state.visibility == RoomVisibility.codeOnly
        ? _Code(state.code)
        : null;
    // The addresses take a moment to be known.
    final link = state.addresses.isEmpty ? null : state.inviteLink;
    final invite = Invite(
      link: link,
      read: link == null ? null : () => link,
      qrLabel: l10n.roomQr,
      hint: l10n.roomQrHint,
      shareLabel: l10n.roomShareInvite,
      copyLabel: l10n.roomCopyLink,
      copyAloneLabel: l10n.roomCopyInviteLink,
    );
    // Someone at the door comes first: letting them in is the action then.
    final style = state.requests.isEmpty
        ? FlumaelButtonStyle.primary
        : FlumaelButtonStyle.soft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.roomInvite),
        const SizedBox(height: FlumaelTokens.inlineGap),
        RowGroup(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: FlumaelTokens.rowInset,
              ),
              child: HeightFollow(
                child: SectionChange(
                  of: alone,
                  child: alone
                      ? InviteCard(invite, words: code, style: style)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            HeightFollow(
                              child: code == null
                                  ? null
                                  : Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: FlumaelTokens.controlGap,
                                      ),
                                      child: code,
                                    ),
                            ),
                            InviteFold(
                              invite: invite,
                              builder: (context, qr) => Row(
                                spacing: FlumaelTokens.inlineGap,
                                children: [
                                  Expanded(
                                    child: InviteButton(
                                      invite,
                                      style: style,
                                      expand: true,
                                    ),
                                  ),
                                  qr,
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
            // In sight, not in the settings: it is as the last room left it.
            SettingRow(
              key: const ValueKey('room_visibility'),
              title: l10n.roomVisibilityThis,
              control: RoomVisibilityChoice(
                selected: state.visibility,
                onSelected: ref.read(roomHostProvider.notifier).setVisibility,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The room's code, to be read aloud or copied.
class _Code extends StatelessWidget {
  final String code;
  const _Code(this.code);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: Semantics(
            label: l10n.roomCodeSemantics(code.split('').join(' ')),
            child: ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  code,
                  style: FlumaelTokens.text(
                    context.isPhoneWindow ? 34 : 40,
                    color: FlumaelTokens.of(context).ink,
                    weight: FontWeight.w600,
                    height: 1.1,
                  ).copyWith(letterSpacing: 1),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: FlumaelTokens.inlineGap),
        OnEdge.glyph(
          child: CopyButton.glyph(label: l10n.roomCopyCode, text: () => code),
        ),
      ],
    );
  }
}

/// Someone at the door: who, the eight symbols to compare, and the answer. The
/// answer has a row of its own, so it stands in one place whatever the length
/// of the name.
class _RequestRow extends ConsumerWidget {
  final RoomJoinRequest request;
  const _RequestRow({super.key, required this.request});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final host = ref.read(roomHostProvider.notifier);
    final symbols = FingerprintSymbols(
      publicKey: request.publicKey,
      size: 30,
      gap: FlumaelTokens.glyphGap,
    );
    final who = Row(
      children: [
        RequestAvatar(request),
        const SizedBox(width: FlumaelTokens.controlGap),
        Expanded(
          child: MarkedWords(
            l10n.roomWantsToJoin(request.name),
            line: request.device,
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // As far from the top as from the side, and from the answer.
        Padding(
          padding: const EdgeInsets.symmetric(vertical: FlumaelTokens.rowInset),
          child: LayoutBuilder(
            // The symbols go under a name they would cut.
            builder: (context, c) =>
                c.maxWidth < MediaQuery.textScalerOf(context).scale(400)
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: FlumaelTokens.controlGap,
                    children: [who, symbols],
                  )
                : Row(
                    spacing: FlumaelTokens.itemGap,
                    children: [
                      Expanded(child: who),
                      symbols,
                    ],
                  ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: FlumaelTokens.rowInset),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: FlumaelTokens.inlineGap,
            children: [
              // What they may do, and whether to remember them.
              FlumaelIconButton(
                icon: AppIcons.more_horiz,
                tooltip: l10n.roomRequestDetails,
                onTap: () => showRoomRequestSheet(context, request),
              ),
              Expanded(
                child: EqualButtons(
                  stacks: false,
                  children: [
                    FlumaelButton(
                      label: l10n.roomDecline,
                      style: FlumaelButtonStyle.soft,
                      onTap: () => host.decide(request.id, admit: false),
                    ),
                    FlumaelButton(
                      label: l10n.roomLetIn,
                      onTap: () => host.decide(
                        request.id,
                        admit: true,
                        permissions:
                            ref.read(roomHostProvider)?.joinPermissions ??
                            RoomPermissions.listenOnly,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
