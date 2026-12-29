import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the player's own controls may do right now.
///
/// Outside a room, everything. As a room's guest, only what the host
/// allowed: the transport needs `control`, editing the queue `queue`, and
/// shuffle and repeat are the host's alone (the guest's flags would
/// describe a playlist it does not own). A guest without `control` has one
/// button in the place of the transport, the pause of this device alone. What
/// else may not be used is shown disabled: the guest sees that the host decides.
@immutable
class RoomControls {
  /// This device is a guest in a room.
  final bool guest;

  /// This device hosts a room.
  final bool hosting;
  final RoomPermissions permissions;

  /// Paused on this device alone, the room going on.
  final bool held;

  /// The host's name, for "only {host} can…".
  final String hostName;

  const RoomControls({
    this.guest = false,
    this.hosting = false,
    this.permissions = RoomPermissions.all,
    this.held = false,
    this.hostName = '',
  });

  bool get inRoom => guest || hosting;
  bool get canControl => !guest || permissions.control;

  /// Play and pause act on this device alone: a guest who may not pause the
  /// room can still stop hearing it, and come back.
  bool get pausesHere => held || !canControl;
  bool get canEditQueue => !guest || permissions.queue;
  bool get canAdd => !guest || permissions.add;
  bool get canShuffleRepeat => !guest;

  @override
  bool operator ==(Object other) =>
      other is RoomControls &&
      other.guest == guest &&
      other.hosting == hosting &&
      other.permissions == permissions &&
      other.held == held &&
      other.hostName == hostName;

  @override
  int get hashCode => Object.hash(guest, hosting, permissions, held, hostName);
}

final roomControlsProvider = Provider<RoomControls>((ref) {
  final guest = ref.watch(
    roomGuestProvider.select(
      (s) => s == null || !s.joined
          ? null
          : (s.permissions, s.held, s.host?.name ?? ''),
    ),
  );
  final hosting = ref.watch(roomHostProvider.select((s) => s != null));
  if (guest != null) {
    return RoomControls(
      guest: true,
      permissions: guest.$1,
      held: guest.$2,
      hostName: guest.$3,
    );
  }
  return RoomControls(hosting: hosting);
});
