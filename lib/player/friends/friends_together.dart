import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'friends_together.g.dart';

/// The ids of everyone in the room this device is in — as host, its
/// members; as a guest, the room's members, host included. A friend whose
/// id is in it is listening *with* this device: nothing offers to join them,
/// and what they play is not news (it is what this device plays).
///
/// A friend's id ([FriendLink.peerId], a hash of their key) is the same as
/// their [RoomMember.id]: both come from the one room identity. So the
/// test is exact.
///
/// Watches the room providers through a string of the sorted ids, so a
/// sync report or a queue edit — the room states change several times a
/// second — does not reach the friends UI; only someone coming or going
/// does.
@Riverpod(keepAlive: true)
Set<String> friendsTogether(Ref ref) {
  final hosted = ref.watch(roomHostProvider.select((h) => _idsKey(h?.members)));
  final guest = ref.watch(
    roomGuestProvider.select(
      (g) => g != null && g.joined ? _idsKey(g.room?.members) : '',
    ),
  );
  return {
    for (final k in [hosted, guest])
      if (k.isNotEmpty) ...k.split('\n'),
  };
}

String _idsKey(List<RoomMember>? members) {
  if (members == null || members.isEmpty) return '';
  return ([for (final m in members) m.id]..sort()).join('\n');
}
