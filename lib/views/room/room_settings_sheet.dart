import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/room/room_people.dart';
import 'package:flumael/views/room/room_permissions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The open room's settings, from the ⋯ of its page: who comes in without
/// asking, what guests may do and browse, the devices remembered. The next room
/// starts from them. It
/// closes with the room.
Future<void> showRoomSettings(BuildContext context) =>
    showFlumaelSheet<void>(context, builder: (_) => const _RoomSettingsSheet());

class _RoomSettingsSheet extends ConsumerStatefulWidget {
  const _RoomSettingsSheet();

  @override
  ConsumerState<_RoomSettingsSheet> createState() => _RoomSettingsSheetState();
}

class _RoomSettingsSheetState extends ConsumerState<_RoomSettingsSheet> {
  /// The room as last seen: what the sheet still says while it closes
  /// after the room ended.
  RoomHostState? _last;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(roomHostProvider);
    final room = _last = now ?? _last;
    if (room == null) {
      return const ClosesWhen(true, child: SizedBox.shrink());
    }
    final host = ref.read(roomHostProvider.notifier);
    final (share, playlists) = ref.watch(
      roomSettingsControllerProvider.select(
        (s) => (s.shareLibrary, s.sharePlaylists),
      ),
    );
    final settings = ref.read(roomSettingsControllerProvider.notifier);
    return ClosesWhen(
      now == null,
      child: FlumaelSheetBody(
        title: l10n.roomSettingsTitle,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RowGroup(
              children: [
                SwitchRow(
                  key: const ValueKey('room_this_ask'),
                  title: l10n.roomAskBeforeJoin,
                  description: l10n.roomAskBeforeJoinHelp,
                  value: room.askBeforeJoin,
                  onChanged: host.setAskBeforeJoin,
                ),
                SwitchRow(
                  key: const ValueKey('room_this_remembered'),
                  title: l10n.roomRememberedComeIn,
                  description: l10n.roomRememberedComeInHelp,
                  value: room.rememberedComeIn,
                  onChanged: host.setRememberedComeIn,
                ),
                SettingRow(
                  title: l10n.roomJoinPermissions,
                  control: RoomPermissionChoice(
                    selected: roomPermissionPreset(room.joinPermissions),
                    onSelected: (p) => host.setJoinPermissions(p.permissions),
                  ),
                ),
                SwitchRow(
                  key: const ValueKey('room_this_share_library'),
                  title: l10n.roomShareLibrary,
                  description: l10n.roomShareLibraryHelp,
                  value: share,
                  onChanged: settings.setShareLibrary,
                ),
                // Shared only while the library is.
                SwitchRow(
                  key: const ValueKey('room_this_share_playlists'),
                  title: l10n.roomSharePlaylists,
                  value: share && playlists,
                  onChanged: share ? settings.setSharePlaylists : null,
                ),
                // The way in for someone the link cannot be sent to.
                if (room.addresses.isNotEmpty)
                  FactRow(
                    l10n.roomTabAddress,
                    [...room.addresses, l10n.roomPort(room.port)].join(', '),
                  ),
              ],
            ),
            const _Remembered(),
          ],
        ),
      ),
    );
  }
}

/// Those who join without asking, and with what permissions: nothing while
/// there is nobody.
class _Remembered extends ConsumerWidget {
  const _Remembered();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final remembered = ref.watch(
      roomSettingsControllerProvider.select((s) => s.remembered),
    );
    if (remembered.isEmpty) return const SizedBox.shrink();
    final c = ref.read(roomSettingsControllerProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: FlumaelTokens.sectionGapDense),
        TitleText(l10n.roomRememberedDevices, role: TitleRole.group),
        const SizedBox(height: FlumaelTokens.inlineGap),
        RowGroup(
          children: [
            for (final d in remembered)
              PersonRow(
                key: ValueKey('room_remembered_${d.id}'),
                avatar: RoomAvatar(name: d.name, color: d.color),
                title: d.name,
                subtitle: roomPermissionLabel(l10n, d.permissions),
                end: [
                  FlumaelButton(
                    label: l10n.roomForgetDevice,
                    style: FlumaelButtonStyle.soft,
                    size: ControlSize.s,
                    onTap: () => c.forget(d.id),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
