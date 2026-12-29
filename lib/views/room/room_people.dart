import 'dart:async';

import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/room/room_permissions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// How well someone's sound is aligned, in words.
String roomSyncWords(AppLocalizations l10n, RoomSyncState sync) =>
    switch (sync) {
      RoomSyncState.inSync => l10n.roomSyncIn,
      RoomSyncState.aligning => l10n.roomSyncAligning,
      RoomSyncState.unknown => l10n.roomSyncArriving,
    };

/// The people of a room, the host first: a row each, of one height, its
/// space opening as they arrive.
class RoomPeople extends StatelessWidget {
  final List<RoomMember> members;

  /// This device's own row.
  final String? me;

  /// The room's music is on, and this device is connected to it.
  final bool playing;

  /// Paused on this device alone.
  final bool held;

  /// What a tap on a guest does; null: the rows only say who is here.
  final ValueChanged<RoomMember>? onTap;

  /// Under the rows (nobody yet).
  final String? note;

  const RoomPeople({
    super.key,
    required this.members,
    required this.me,
    required this.playing,
    this.held = false,
    this.onTap,
    this.note,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.roomPeopleTitle),
        const SizedBox(height: FlumaelTokens.inlineGap),
        HeightFollow(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RowGroup(
                children: [
                  for (final m in [
                    ...members.where((m) => m.isHost),
                    ...members.where((m) => !m.isHost),
                  ])
                    _PersonInRoom(
                      key: ValueKey(m.id),
                      member: m,
                      isMe: m.id == me,
                      playing: playing && !(held && m.id == me),
                      onTap: onTap == null || m.isHost ? null : () => onTap!(m),
                    ),
                ],
              ),
              if (note != null) ...[
                const SizedBox(height: FlumaelTokens.controlGap),
                Text(note!, style: FlumaelTokens.body(color: t.inkMuted)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Who, from which device and how well aligned, and what they may do: at
/// the end of the row, or under the name where there is no room for both.
///
/// Whose sound is aligned is a petal, as whoever listens is everywhere else: on
/// a phone the words then say what they may do, and until then how they are
/// coming in.
class _PersonInRoom extends StatefulWidget implements SegmentRow {
  final RoomMember member;
  final bool isMe;

  /// The room's music is on.
  final bool playing;
  final VoidCallback? onTap;

  const _PersonInRoom({
    super.key,
    required this.member,
    required this.isMe,
    required this.playing,
    required this.onTap,
  });

  /// From this width (at text scale 1) a row says both.
  static const double wideFrom = 440;

  /// How long a guest may be off before the petal closes: until its next report,
  /// and a little. A seek or a new track realigns everyone in less.
  static final Duration patience =
      RoomGuest.reportEvery + const Duration(seconds: 1);

  @override
  State<_PersonInRoom> createState() => _PersonInRoomState();
}

class _PersonInRoomState extends State<_PersonInRoom> {
  late bool _aligned = _now;
  Timer? _closing;

  bool get _now =>
      widget.member.isHost || widget.member.sync == RoomSyncState.inSync;

  @override
  void didUpdateWidget(_PersonInRoom old) {
    super.didUpdateWidget(old);
    if (_now) {
      _closing?.cancel();
      _closing = null;
      _aligned = true;
    } else if (widget.member.sync == RoomSyncState.unknown) {
      // Back from a dropped connection, and not heard from yet.
      _closing?.cancel();
      _closing = null;
      _aligned = false;
    } else if (_aligned) {
      _closing ??= Timer(_PersonInRoom.patience, () {
        _closing = null;
        if (mounted) setState(() => _aligned = _now);
      });
    }
  }

  @override
  void dispose() {
    _closing?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final _PersonInRoom(member: m, :isMe, :playing, :onTap) = widget;
    final may = roomMayWords(l10n, m.permissions);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= _PersonInRoom.wideFrom * scale;
        final end = m.isHost
            // On the host's own device the first row is plainly the host.
            ? (isMe ? null : l10n.roomHostBadge)
            : (wide ? may : null);
        return PersonRow(
          onTap: onTap,
          avatar: RoomAvatar(
            name: m.name,
            color: m.color,
            pictureKey: m.avatarKey,
            live: playing && _aligned,
          ),
          title: isMe ? l10n.roomYou(m.name) : m.name,
          subtitle: m.isHost
              ? l10n.roomHostSource
              : wide || !_aligned
              ? '${m.device}, ${roomSyncWords(l10n, m.sync)}'
              : may,
          end: [
            if (end != null)
              Text(end, style: FlumaelTokens.meta(color: t.inkMuted)),
            if (onTap != null)
              Icon(AppIcons.chevron_right, size: 22, color: t.inkMuted),
          ],
        );
      },
    );
  }
}

/// What the host decides about [member]: what they may do, whether they
/// come in without asking, whether they stay. It closes when they leave.
Future<void> showRoomPersonSheet(BuildContext context, RoomMember member) =>
    showFlumaelSheet<void>(context, builder: (_) => _PersonSheet(member));

class _PersonSheet extends ConsumerStatefulWidget {
  final RoomMember member;
  const _PersonSheet(this.member);

  @override
  ConsumerState<_PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends ConsumerState<_PersonSheet> {
  /// As last seen in the room: what the sheet still says while it closes
  /// after they left.
  late RoomMember _member = widget.member;

  Future<void> _remove({required bool ban}) async {
    final l10n = AppLocalizations.of(context);
    final host = ref.read(roomHostProvider.notifier);
    final m = _member;
    final ok = await showDestructiveConfirm(
      context,
      title: ban
          ? l10n.roomRemoveAndBlockConfirmTitle(m.name)
          : l10n.roomRemoveConfirmTitle(m.name),
      message: ban
          ? l10n.roomRemoveAndBlockConfirmBody(m.name)
          : l10n.roomRemoveConfirmBody(m.name),
      confirmLabel: ban ? l10n.roomRemoveAndBlock : l10n.roomRemove,
    );
    if (ok) await host.kick(m.id, ban: ban);
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(
      roomHostProvider.select(
        (s) => s?.members.where((m) => m.id == widget.member.id).firstOrNull,
      ),
    );
    final m = _member = now ?? _member;
    final remembered = ref.watch(
      roomSettingsControllerProvider.select(
        (s) => s.rememberedDevice(m.id) != null,
      ),
    );
    final settings = ref.read(roomSettingsControllerProvider.notifier);
    return ClosesWhen(
      now == null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              RoomAvatar(
                name: m.name,
                color: m.color,
                size: 48,
                pictureKey: m.avatarKey,
              ),
              const SizedBox(width: FlumaelTokens.itemGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      namesRoute: true,
                      child: TitleText(
                        m.name,
                        role: TitleRole.section,
                        maxLines: 1,
                      ),
                    ),
                    Text(
                      '${m.device}, ${roomSyncWords(l10n, m.sync)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FlumaelTokens.meta(color: t.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: FlumaelTokens.titleGap),
          RowGroup(
            children: [
              ...roomPermissionSwitches(
                l10n,
                m.permissions,
                (p) =>
                    ref.read(roomHostProvider.notifier).setPermissions(m.id, p),
              ),
              SwitchRow(
                key: const ValueKey('room_person_remember'),
                title: l10n.roomRememberDevice,
                description: l10n.roomRememberDeviceHelp,
                value: remembered,
                onChanged: (v) => v
                    ? settings.remember(
                        RememberedDevice(
                          id: m.id,
                          name: m.name,
                          color: m.color,
                          permissions: m.permissions,
                        ),
                      )
                    : settings.forget(m.id),
              ),
              HoverRow(
                onTap: () => _remove(ban: false),
                child: Text(
                  l10n.roomRemove,
                  style: FlumaelTokens.titleM(color: t.ink),
                ),
              ),
              HoverRow(
                onTap: () => _remove(ban: true),
                child: Text(
                  l10n.roomRemoveAndBlock,
                  style: FlumaelTokens.titleM(color: t.danger),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Closes the sheet it is in once what the sheet is about is gone
/// ([when]): the sheet's own route, whatever opened over it since, and
/// never another in its place.
class ClosesWhen extends StatelessWidget {
  final bool when;
  final Widget child;

  const ClosesWhen(this.when, {super.key, required this.child});

  static void _close(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    if (route.isCurrent) {
      route.navigator?.pop();
    } else {
      route.navigator?.removeRoute(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (when) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) _close(context);
      });
    }
    return child;
  }
}
