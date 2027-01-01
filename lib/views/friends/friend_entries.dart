import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flutter/foundation.dart';

// What Home's friends row and the Activity tab show: a card per friend,
// except that friends in one room are one card — they are listening to the
// same thing, and the way in is the same door — and friends listening with
// this device are not offered at all (see `friendsTogetherProvider`).

/// One card: a friend on their own, or a room with the friends in it.
@immutable
sealed class FriendEntry {
  const FriendEntry();

  /// Playing, hosting or in a room now.
  bool get live;

  /// Who is on it.
  List<Friend> get friends;
}

/// A friend who is not in a room (live or not).
class FriendSolo extends FriendEntry {
  final Friend friend;
  @override
  final bool live;

  @override
  List<Friend> get friends => [friend];

  const FriendSolo(this.friend, {required this.live});
}

/// A room friends are in, as one card.
class FriendRoomGroup extends FriendEntry {
  final String name;

  /// The friends in it, the host first when it is one.
  @override
  final List<Friend> friends;

  /// The host when it is a friend and online with its room open: the one
  /// to ask to come in ([FriendsController.join]). Null: no way in from
  /// here — the room is somebody else's.
  final Friend? host;

  /// The host's name as a guest reported it, for "In a room hosted by …".
  final String? hostName;

  /// What the room plays: the host's status when the host is a friend,
  /// else any member's.
  final FriendNowPlaying? now;

  /// How many are in it: the host's count when known, else the friends.
  final int count;

  const FriendRoomGroup({
    required this.name,
    required this.friends,
    this.host,
    this.hostName,
    this.now,
    this.count = 1,
  });

  @override
  bool get live => true;
}

/// The cards for [s], [together] left out: rooms and live friends first,
/// then the others by when they were last heard of.
List<FriendEntry> friendEntries(FriendsState s, Set<String> together) {
  final rooms = <String, List<Friend>>{};
  final names = <String, String>{};
  final hostNames = <String, String>{};
  final solos = <FriendSolo>[];
  for (final f in s.friends) {
    if (together.contains(f.id)) continue;
    final st = s.online[f.id];
    final String? key;
    if (st?.room != null) {
      key = f.id;
      names[key] = st!.room!.name;
    } else if (st?.inRoom != null) {
      key = st!.inRoom!.hostId;
      names.putIfAbsent(key, () => st.inRoom!.name);
      final hn = st.inRoom!.hostName;
      if (hn != null) hostNames.putIfAbsent(key, () => hn);
    } else {
      key = null;
    }
    // A room this device is in is never offered, whoever reports it.
    if (key != null && together.contains(key)) continue;
    if (key != null) {
      (rooms[key] ??= []).add(f);
    } else {
      solos.add(FriendSolo(f, live: st?.nowPlaying != null));
    }
  }

  final groups = <FriendRoomGroup>[
    for (final MapEntry(key: id, value: members) in rooms.entries)
      () {
        final host = members.where((f) => f.id == id).firstOrNull;
        final hostStatus = host == null ? null : s.online[host.id];
        return FriendRoomGroup(
          name: names[id] ?? '',
          friends: [?host, ...members.where((f) => f.id != id)],
          host: hostStatus?.room != null ? host : null,
          hostName: host?.name ?? hostNames[id],
          count: hostStatus?.room?.count ?? members.length,
          now:
              hostStatus?.nowPlaying ??
              members
                  .map((f) => s.online[f.id]?.nowPlaying)
                  .nonNulls
                  .firstOrNull,
        );
      }(),
  ];

  final nowMs = DateTime.now().millisecondsSinceEpoch;
  int last(Friend f) {
    if (s.online.containsKey(f.id)) return nowMs;
    final h = f.history.isNotEmpty ? f.history.first.atMs : null;
    return h ?? (f.lastSeenMs > 0 ? f.lastSeenMs : 0);
  }

  final live = [
    for (final e in solos)
      if (e.live) e,
  ];
  final idle = [
    for (final e in solos)
      if (!e.live) e,
  ]..sort((a, b) => last(b.friend).compareTo(last(a.friend)));
  return [...groups, ...live, ...idle];
}

/// The friends in the room this device is in (its "with you" card).
List<Friend> friendsWithMe(FriendsState s, Set<String> together) => [
  for (final f in s.friends)
    if (together.contains(f.id)) f,
];
