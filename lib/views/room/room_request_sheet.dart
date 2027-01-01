import 'dart:async';

import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_server.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/people/fingerprint.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/block_person.dart';
import 'package:flumael/views/room/room_people.dart';
import 'package:flumael/views/room/room_permissions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// "Sara wants to join": who, from which device, the fingerprint to compare
/// aloud, what she may do, whether to remember her. The answer goes to
/// [RoomHost.decide]; closing the sheet decides nothing (the request stays
/// on the Together page).
Future<void> showRoomRequestSheet(
  BuildContext context,
  RoomJoinRequest request,
) => showFlumaelSheet<void>(
  context,
  builder: (_) => _RequestSheet(request: request),
);

/// Who asks to come in. Their picture is shown only if this device knows them,
/// a friend or a device it remembers; anyone else is an initial on their colour
/// until they are let in.
class RequestAvatar extends ConsumerWidget {
  final RoomJoinRequest request;
  final double size;

  const RequestAvatar(this.request, {super.key, this.size = 40});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friend = ref.watch(
      friendsControllerProvider.select(
        (s) => s.data.friend(request.id) != null,
      ),
    );
    final remembered = ref.watch(
      roomSettingsControllerProvider.select(
        (s) => s.rememberedDevice(request.id) != null,
      ),
    );
    return RoomAvatar(
      name: request.name,
      color: request.color,
      size: size,
      image: friend || remembered ? request.avatar : null,
    );
  }
}

class _RequestSheet extends ConsumerStatefulWidget {
  final RoomJoinRequest request;
  const _RequestSheet({required this.request});

  @override
  ConsumerState<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends ConsumerState<_RequestSheet> {
  late RoomPermissions _perms =
      ref.read(roomHostProvider)?.joinPermissions ?? RoomPermissions.listenOnly;
  bool _remember = false;

  void _decide(bool admit) {
    ref
        .read(roomHostProvider.notifier)
        .decide(
          widget.request.id,
          admit: admit,
          permissions: _perms,
          remember: admit && _remember,
        );
  }

  Future<void> _block() async {
    final r = widget.request;
    // The request goes with it, and the sheet with the request.
    await blockPerson(
      context,
      ref,
      id: r.id,
      name: r.name,
      color: r.color,
      device: r.device,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final r = widget.request;
    // Answered, here or elsewhere, or withdrawn: nothing to decide.
    final pending = ref.watch(
      roomHostProvider.select(
        (s) => s?.requests.any((x) => x.id == r.id) ?? false,
      ),
    );

    return ClosesWhen(
      !pending,
      child: FlumaelSheetBody(
        title: l10n.roomWantsToJoin(r.name),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                RequestAvatar(r, size: 48),
                const SizedBox(width: FlumaelTokens.controlGap),
                Expanded(
                  child: Text(
                    r.device,
                    style: FlumaelTokens.bodyL(color: t.inkMuted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: FlumaelTokens.sectionGapDense),
            FingerprintNote(
              title: l10n.roomFingerprint,
              publicKey: r.publicKey,
              help: l10n.roomFingerprintHelp(r.name),
            ),
            const SizedBox(height: FlumaelTokens.sectionGapDense),
            TitleText(l10n.roomBesidesListening, role: TitleRole.group),
            const SizedBox(height: FlumaelTokens.inlineGap),
            RowGroup(
              children: [
                ...roomPermissionSwitches(
                  l10n,
                  _perms,
                  (p) => setState(() => _perms = p),
                ),
                SwitchRow(
                  title: l10n.roomRememberName(r.name),
                  description: l10n.roomRememberHelp,
                  value: _remember,
                  onChanged: (v) => setState(() => _remember = v),
                ),
              ],
            ),
            const SizedBox(height: FlumaelTokens.inlineGap),
            RowGroup(children: [BlockRow(onTap: () => unawaited(_block()))]),
          ],
        ),
        actions: [
          FlumaelButton(
            label: l10n.roomDecline,
            style: FlumaelButtonStyle.soft,
            onTap: () => _decide(false),
          ),
          FlumaelButton(label: l10n.roomLetIn, onTap: () => _decide(true)),
        ],
      ),
    );
  }
}
