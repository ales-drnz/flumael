import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Asks, then blocks. What it says first is what changes now: the friendship,
/// the place in this device's room. True when they were blocked.
Future<bool> blockPerson(
  BuildContext context,
  WidgetRef ref, {
  required String id,
  required String name,
  required int color,
  required String device,
}) async {
  final l10n = AppLocalizations.of(context);
  final friends = ref.read(friendsControllerProvider.notifier);
  final friend = ref.read(friendsControllerProvider).data.friend(id) != null;
  final here =
      ref.read(roomHostProvider)?.members.any((m) => m.id == id) ?? false;
  final theirs = ref.read(roomGuestProvider)?.host?.id == id;
  final now = switch ((friend, here)) {
    (true, true) => l10n.blockEndsBoth(name),
    (true, false) => l10n.blockEndsFriendship,
    (false, true) => l10n.blockEndsRoom(name),
    (false, false) => null,
  };
  final ok = await showDestructiveConfirm(
    context,
    title: l10n.blockConfirmTitle(name),
    message: [
      ?now,
      if (theirs) l10n.blockLeavesRoom,
      l10n.blockConfirmBody(name),
    ].join(' '),
    confirmLabel: l10n.blockPerson,
  );
  if (!ok) return false;
  friends.block(
    BlockedPerson(
      id: id,
      name: name,
      color: color,
      device: device,
      atMs: DateTime.now().millisecondsSinceEpoch,
    ),
  );
  return true;
}

/// The last row of a sheet about somebody: blocks them.
class BlockRow extends StatelessWidget {
  final VoidCallback onTap;
  const BlockRow({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => HoverRow(
    onTap: onTap,
    child: Text(
      AppLocalizations.of(context).blockPerson,
      style: FlumaelTokens.titleM(color: FlumaelTokens.of(context).danger),
    ),
  );
}
