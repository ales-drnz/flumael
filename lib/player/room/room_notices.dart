import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'room_notices.g.dart';

/// How to go back in a room this device was in.
@immutable
class RoomWayBack {
  final String roomName;

  /// Every address of the invite, the one that answered first.
  final List<RoomAddress> addresses;
  final String? code;
  final String hostId;

  const RoomWayBack({
    required this.roomName,
    required this.addresses,
    required this.hostId,
    this.code,
  });
}

/// Something about a room the user has to be told once.
@immutable
class RoomNotice {
  final RoomNoticeKind kind;
  final String roomName;
  final RoomRejection? reason;

  /// [RoomNoticeKind.addedToRoom]: how many tracks, and where.
  final int count;
  final bool next;

  /// [RoomNoticeKind.notAllowed]: it was "play now" (control) rather than
  /// an add.
  final bool control;

  /// The connection was lost: the way in again.
  final RoomWayBack? back;

  const RoomNotice(
    this.kind, {
    this.roomName = '',
    this.reason,
    this.count = 0,
    this.next = false,
    this.control = false,
    this.back,
  });
}

enum RoomNoticeKind {
  /// The host closed the room.
  ended,

  /// The host removed this guest.
  removed,

  /// The connection was lost and did not come back.
  dropped,

  /// The host said no, or the code was wrong, …
  refused,

  /// Nobody answered at that address.
  unreachable,

  /// The guest played something of its own, which left the room.
  leftToPlay,

  /// The guest tried to queue a track of its own library — the host
  /// cannot play it.
  ownTracksInRoom,

  /// The track the host plays cannot be opened from its device.
  trackRefused,

  /// The room's track does not arrive in time to be heard.
  trackLate,

  /// Room mode: tracks of the host's library went into the room's queue
  /// ([RoomNotice.count] of them; [RoomNotice.next]: after the one
  /// playing).
  addedToRoom,

  /// Room mode: the guest may not add (or, for "play now", control).
  notAllowed,
}

/// The latest [RoomNotice], for a listener in the shell to show.
@Riverpod(keepAlive: true)
class RoomNotices extends _$RoomNotices {
  @override
  RoomNotice? build() => null;

  void show(RoomNotice n) => state = n;
  void clear() => state = null;
}

/// The room the user asked to go back in, for the player's room page to knock
/// at.
@Riverpod(keepAlive: true)
class RoomRejoin extends _$RoomRejoin {
  @override
  RoomWayBack? build() => null;

  void ask(RoomWayBack way) => state = way;

  /// The room asked for, once.
  RoomWayBack? take() {
    final way = state;
    if (way != null) state = null;
    return way;
  }
}

/// The invite link the app was opened with, for the player's room page to put
/// in its field.
@Riverpod(keepAlive: true)
class RoomLink extends _$RoomLink {
  @override
  String? build() => null;

  void ask(String link) => state = link;

  /// The link, once.
  String? take() {
    final link = state;
    if (link != null) state = null;
    return link;
  }
}
