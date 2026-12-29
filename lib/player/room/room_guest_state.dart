part of 'room_guest.dart';

enum RoomGuestPhase {
  /// Reaching the host.
  connecting,

  /// The host is deciding.
  waiting,

  /// In the room.
  joined,

  /// The connection dropped; trying to get back for a while.
  reconnecting,
}

/// Being a guest in someone's room, as the guest's screens show it.
@immutable
class RoomGuestState {
  final RoomGuestPhase phase;
  final RoomAddress address;

  /// Known once the host answered (empty before).
  final RoomState? room;
  final String? memberId;
  final RoomSyncState sync;

  /// Room mode: what the host answered to `caps`. Null until it has, and for
  /// good when it does not know the request (a host of an earlier version: the
  /// add sheet is the way to add, and the app keeps browsing its own library).
  final RoomLibraryCaps? library;

  /// Paused on this device alone, while the room goes on
  /// ([RoomGuest.holdLocally]).
  final bool held;

  /// The room's music is on: the host's word, not this device's player, which
  /// stops for a moment each time it realigns.
  final bool playing;

  const RoomGuestState({
    required this.phase,
    required this.address,
    this.room,
    this.memberId,
    this.sync = RoomSyncState.unknown,
    this.library,
    this.held = false,
    this.playing = false,
  });

  bool get joined =>
      phase == RoomGuestPhase.joined || phase == RoomGuestPhase.reconnecting;

  RoomMember? get me => memberId == null ? null : room?.member(memberId!);
  RoomMember? get host => room?.host;

  RoomPermissions get permissions =>
      me?.permissions ?? RoomPermissions.listenOnly;

  RoomGuestState copyWith({
    RoomGuestPhase? phase,
    RoomAddress? address,
    RoomState? room,
    String? memberId,
    RoomSyncState? sync,
    RoomLibraryCaps? library,
    bool? held,
    bool? playing,
  }) => RoomGuestState(
    phase: phase ?? this.phase,
    address: address ?? this.address,
    room: room ?? this.room,
    memberId: memberId ?? this.memberId,
    sync: sync ?? this.sync,
    library: library ?? this.library,
    held: held ?? this.held,
    playing: playing ?? this.playing,
  );

  @override
  bool operator ==(Object other) =>
      other is RoomGuestState &&
      other.phase == phase &&
      other.address == address &&
      other.room == room &&
      other.memberId == memberId &&
      other.sync == sync &&
      other.library == library &&
      other.held == held &&
      other.playing == playing;

  @override
  int get hashCode =>
      Object.hash(phase, address, room, memberId, sync, library, held, playing);
}
