import 'dart:async';

import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/room/room_add_sheet.dart';
import 'package:flumael/views/room/room_people.dart';
import 'package:flumael/views/settings/widgets/setting_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// "+180", "0", "−120": the audio delay as the slider shows it.
String signedMs(int ms) => ms > 0 ? '+$ms' : (ms < 0 ? '−${-ms}' : '0');

/// What a guest with [p] may do, and what is [host]'s to decide.
String roomGuestMayWords(
  AppLocalizations l10n,
  RoomPermissions p,
  String host,
) => switch ((p.add, p.queue, p.control)) {
  (false, false, false) => l10n.roomGuestListen(host),
  (true, false, false) => l10n.roomGuestAdd(host),
  (false, true, false) => l10n.roomGuestQueue(host),
  (true, true, false) => l10n.roomGuestAddQueue(host),
  (false, false, true) => l10n.roomGuestControl(host),
  (true, false, true) => l10n.roomGuestAddControl(host),
  (false, true, true) => l10n.roomGuestQueueControl(host),
  (true, true, true) => l10n.roomGuestAll(host),
};

/// The room this device is a guest in: how it goes, what it may do there,
/// who is here, and this device's own sound.
class RoomGuestView extends ConsumerWidget {
  const RoomGuestView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final st = ref.watch(roomGuestProvider);
    final settings = ref.watch(roomSettingsControllerProvider);
    final controller = ref.read(roomSettingsControllerProvider.notifier);
    final room = st?.room;
    if (st == null || room == null) return const SizedBox.shrink();
    final p = st.permissions;
    final status = st.phase == RoomGuestPhase.reconnecting
        ? l10n.roomReconnecting
        : [
            l10n.roomPeople(room.members.length),
            st.held
                ? l10n.roomHeldHere
                : st.sync == RoomSyncState.inSync
                ? l10n.roomSyncIn
                : l10n.roomSyncAligning,
          ].join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: TitleText(room.name, role: TitleRole.headline, maxLines: 2),
        ),
        const SizedBox(height: FlumaelTokens.subtitleGap),
        Semantics(
          liveRegion: true,
          child: Text(
            status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FlumaelTokens.meta(color: t.inkMuted),
          ),
        ),
        const SizedBox(height: FlumaelTokens.titleGap),
        HeightFollow(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Wrap(
                  spacing: FlumaelTokens.inlineGap,
                  runSpacing: FlumaelTokens.inlineGap,
                  children: [
                    if (p.add)
                      FlumaelButton(
                        icon: AppIcons.add,
                        label: l10n.roomAddTracks,
                        onTap: () => openRoomAdd(context, ref),
                      ),
                    Tooltip(
                      message: l10n.roomLeaveHelp,
                      child: FlumaelButton(
                        label: l10n.roomLeave,
                        style: FlumaelButtonStyle.soft,
                        onTap: () =>
                            ref.read(roomGuestProvider.notifier).leave(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: FlumaelTokens.inlineGap),
              Text(
                roomGuestMayWords(l10n, p, room.host?.name ?? ''),
                style: FlumaelTokens.meta(color: t.inkMuted, height: 1.35),
              ),
            ],
          ),
        ),
        const SizedBox(height: FlumaelTokens.sectionGapDense),
        RoomPeople(
          members: [
            // This device knows its own sound before the host hears of it.
            for (final m in room.members)
              m.id == st.memberId ? m.copyWith(sync: st.sync) : m,
          ],
          me: st.memberId,
          playing: st.phase == RoomGuestPhase.joined && st.playing,
          held: st.held,
        ),
        const SizedBox(height: FlumaelTokens.sectionGapDense),
        SectionHeader(l10n.roomThisDevice),
        const SizedBox(height: FlumaelTokens.inlineGap),
        RowGroup(
          children: [
            SliderRow(
              title: l10n.roomLatency,
              description: l10n.roomLatencyHelp,
              value: settings.latencyMs.toDouble(),
              min: -500,
              max: 500,
              divisions: 100,
              format: (v) => l10n.roomLatencyValue(signedMs(v.round())),
              onChangeEnd: (v) =>
                  unawaited(controller.setLatency((v / 10).round() * 10)),
            ),
            SwitchRow(
              key: const ValueKey('room_guest_count_listens'),
              title: l10n.roomCountListens,
              description: l10n.roomCountListensHelp,
              value: settings.countListens,
              onChanged: controller.setCountListens,
            ),
          ],
        ),
      ],
    );
  }
}
