import 'dart:collection';

import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// "Who added it", at the end of a queue row in a room: the adder's
/// avatar, small. Nothing outside a room, or for the host's own entries.
class RoomAdderMark extends StatelessWidget {
  final RoomMember? member;
  const RoomAdderMark({super.key, required this.member});

  @override
  Widget build(BuildContext context) {
    final m = member;
    if (m == null) return const SizedBox.shrink();
    return Tooltip(
      message: AppLocalizations.of(context).roomAddedBy(m.name),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: RoomAvatar(
          name: m.name,
          color: m.color,
          size: 22,
          pictureKey: m.avatarKey,
        ),
      ),
    );
  }
}

/// Queue entry id ([PlayableTrack.id]) → the member who added it, in the
/// room this device is in (as host or guest). Empty outside a room.
///
/// It watches the rooms through signatures of what it shows (entry →
/// adder's id, name, colour, picture), not the whole states, which change
/// with every member's sync report, about once a second. Its value compares
/// by content ([_Adders]), so a rebuild that changes nothing reaches no one.
final roomQueueAddersProvider = Provider<Map<String, RoomMember>>((ref) {
  final guestSig = ref.watch(roomGuestProvider.select(_guestAdders));
  final hostSig = ref.watch(roomHostProvider.select(_hostAdders));
  final queue = ref.watch(playerQueueProvider).value ?? const [];
  if (guestSig != null) {
    final room = ref.read(roomGuestProvider)?.room;
    if (room == null) return const _Adders({});
    final out = <String, RoomMember>{};
    final byKey = {for (final t in room.queue) t.key: t.addedBy};
    for (final t in queue) {
      final by = byKey[t.room?.key];
      final m = by == null ? null : room.member(by);
      if (m != null) out[t.id] = m;
    }
    return _Adders(out);
  }
  if (hostSig != null) {
    final host = ref.read(roomHostProvider);
    if (host == null) return const _Adders({});
    final keys = RoomHost.entryKeys(queue);
    final members = {for (final m in host.members) m.id: m};
    final out = <String, RoomMember>{};
    for (var i = 0; i < queue.length; i++) {
      final m = members[host.addedBy[keys[i]]];
      if (m != null) out[queue[i].id] = m;
    }
    return _Adders(out);
  }
  return const _Adders({});
});

/// What the mark shows of a member.
String _who(RoomMember m) =>
    '${m.id}\u0001${m.name}\u0001${m.color}\u0001${m.avatarKey}';

/// What of a guest's room the adders depend on, or null outside one.
String? _guestAdders(RoomGuestState? g) {
  final room = g?.room;
  if (room == null) return null;
  final b = StringBuffer();
  for (final t in room.queue) {
    final by = t.addedBy;
    final m = by == null ? null : room.member(by);
    if (m != null) b.write('${t.key}=${_who(m)};');
  }
  return b.toString();
}

/// What of a hosted room the adders depend on, or null when there is
/// nobody's add to show.
String? _hostAdders(RoomHostState? h) {
  if (h == null || h.addedBy.isEmpty) return null;
  final members = {for (final m in h.members) m.id: m};
  final keys = h.addedBy.keys.toList()..sort();
  final b = StringBuffer();
  for (final k in keys) {
    final m = members[h.addedBy[k]];
    if (m != null) b.write('$k=${_who(m)};');
  }
  return b.toString();
}

/// The adders map, equal to another with the same entries and people (by
/// id, name, colour and picture: a member's sync state is not what it shows).
class _Adders extends MapView<String, RoomMember> {
  const _Adders(super.map);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! _Adders || other.length != length) return false;
    for (final e in entries) {
      final o = other[e.key];
      if (o == null || _who(o) != _who(e.value)) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAllUnordered(
    entries.map((e) => Object.hash(e.key, _who(e.value))),
  );
}
