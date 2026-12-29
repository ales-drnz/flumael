import 'dart:async';
import 'dart:typed_data';

import 'package:flumael/infrastructure/friends/friend_images.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_library_service.dart';
import 'package:flumael/player/room/room_notices.dart';
import 'package:flumael/player/room/room_pictures.dart';

/// The virtual server id a fake room's library is browsed under.
const fakeRoomServerId = 'room-ns-0001';

/// A guest's state in Filip's room, with room mode on unless told
/// otherwise.
RoomGuestState fakeGuestState({
  RoomPermissions permissions = RoomPermissions.canAdd,
  RoomLibraryShare? live = const RoomLibraryShare(),
  RoomLibraryCaps? caps = const RoomLibraryCaps(
    version: roomLibraryVersion,
    share: RoomLibraryShare(),
  ),
}) => RoomGuestState(
  phase: RoomGuestPhase.joined,
  address: const RoomAddress('10.0.0.2'),
  memberId: 'me',
  library: caps,
  room: RoomState(
    name: 'Stanza di Filip',
    library: live,
    members: [
      const RoomMember(
        id: 'host',
        name: 'Filip',
        color: 0,
        device: 'PC',
        isHost: true,
      ),
      RoomMember(
        id: 'me',
        name: 'Alex',
        color: 4,
        device: 'Mac',
        permissions: permissions,
      ),
    ],
  ),
);

/// A [RoomGuest] that never touches a socket or the player: its state is
/// set by the test, its intents are recorded.
class RoomModeGuest extends RoomGuest {
  RoomModeGuest([this.initial, RoomLibraryService? service])
    : service =
          service ??
          RoomLibraryService(
            client: () => null,
            serverId: fakeRoomServerId,
            hostName: () => 'Filip',
          );

  final RoomGuestState? initial;

  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  /// Made anew on every join, as `RoomGuest` does.
  RoomLibraryService service;
  final List<RoomIntent> sent = [];
  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  var left = 0;

  @override
  RoomGuestState? build() => initial;

  set value(RoomGuestState? s) {
    if (state == null && s != null) {
      service = RoomLibraryService(
        client: () => null,
        serverId: fakeRoomServerId,
        hostName: () => 'Filip',
      );
    }
    state = s;
  }

  @override
  RoomLibraryService? get libraryService => state == null ? null : service;

  @override
  bool send(RoomIntent intent) {
    final perms = state?.permissions ?? RoomPermissions.listenOnly;
    if (!intent.allowedBy(perms)) return false;
    sent.add(intent);
    return true;
  }

  @override
  Future<void> leave({RoomNotice? notice}) async {
    left++;
    state = null;
    if (notice != null) ref.read(roomNoticesProvider.notifier).show(notice);
  }
}

/// [RoomPictures] in memory: no friends controller (and so no friends
/// node) behind a room that runs for real in a test.
class FakeRoomPictures implements RoomPictures {
  FakeRoomPictures({Uint8List? mine}) {
    if (mine != null) {
      _mine = friendImageKeyOfBytes(mine);
      files[_mine!] = mine;
    }
  }

  String? _mine;
  final Map<String, Uint8List> files = {};
  final List<String> kept = [];

  @override
  String? myKey() => _mine;

  @override
  Future<Uint8List?> read(String key) async => files[key];

  @override
  Future<void> keep(String key, Uint8List bytes) async {
    kept.add(key);
    files[key] = bytes;
  }

  @override
  Stream<void> get myKeyChanges => const Stream.empty();
}
