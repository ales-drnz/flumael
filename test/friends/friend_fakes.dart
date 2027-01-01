import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/sharing_rules.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_notices.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Friends turned on: what these suites exercise. The
/// app's own defaults are off (`test/privacy_defaults_test.dart`).
const friendsOn = FriendsSettings(enabled: true);

/// [friendsOn] as stored, for a suite that runs the real controller.
final friendsOnPrefs = <String, Object>{
  'friends_settings': jsonEncode(friendsOn.toJson()),
  SharingRules.prefKey: true,
};

/// A [FriendsController] with no node: it starts from [initial] and records
/// what the UI asks of it instead of talking to anyone.
class FakeFriends extends FriendsController {
  FakeFriends([
    this.initial = const FriendsState(loaded: true, settings: friendsOn),
  ]);
  final FriendsState initial;

  final List<String> calls = [];

  @override
  FriendsState build() => initial;

  set value(FriendsState s) => state = s;

  @override
  Future<void> updateSettings(FriendsSettings next) async {
    calls.add('settings');
    state = state.copyWith(settings: next);
  }

  @override
  Future<void> acceptJoinAsk(String id) async => calls.add('accept $id');

  @override
  void declineJoinAsk(String id) {
    calls.add('decline $id');
    state = state.copyWith(
      joinAsks: [
        for (final a in state.joinAsks)
          if (a.friendId != id) a,
      ],
    );
  }

  @override
  void block(BlockedPerson person) {
    calls.add('block ${person.id}');
    state = state.copyWith(
      data: state.data.copyWith(
        blocked: [person, ...state.data.blocked],
        friends: [
          for (final f in state.data.friends)
            if (f.id != person.id) f,
        ],
        incoming: [
          for (final r in state.data.incoming)
            if (r.id != person.id) r,
        ],
      ),
    );
  }

  @override
  void unblock(String id) {
    calls.add('unblock $id');
    state = state.copyWith(
      data: state.data.copyWith(
        blocked: [
          for (final p in state.data.blocked)
            if (p.id != id) p,
        ],
      ),
    );
  }

  @override
  void forgetLetIn(String id) => calls.add('forget $id');

  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  /// How many pages show who is near.
  int looking = 0;

  @override
  void Function() lookAround() {
    looking++;
    return () => looking--;
  }

  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  String? link;

  @override
  Future<String?> myLink() async => link;

  /// Covers "on disk" (read through [loadCover], never at once).
  final Map<String, Uint8List> coversOnDisk = {};

  /// Avatars "on disk".
  final Map<String, Uint8List> avatarsOnDisk = {};

  @override
  Uint8List? coverNow(String? key) => null;

  @override
  Future<Uint8List?> loadCover(String key) async => coversOnDisk[key];

  @override
  Uint8List? avatarNow(String? key) => null;

  @override
  Future<Uint8List?> loadAvatar(String key) async => avatarsOnDisk[key];

  /// What [setMyAvatar] stores the picked bytes under.
  static const myAvatarKey = '00000000000000aa';

  @override
  Future<void> setMyAvatar(Uint8List picked) async {
    calls.add('avatar ${picked.length}');
    avatarsOnDisk[myAvatarKey] = picked;
    state = state.copyWith(data: state.data.copyWith(myAvatarKey: myAvatarKey));
  }

  @override
  Future<void> removeMyAvatar() async {
    calls.add('remove avatar');
    avatarsOnDisk.remove(myAvatarKey);
    state = state.copyWith(data: state.data.copyWith(clearMyAvatar: true));
  }
}

/// A 1×1 PNG: a real picture for `Image.memory`.
final Uint8List onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

Uint8List friendKey(int seed) =>
    Uint8List.fromList([for (var i = 0; i < 32; i++) (i * 7 + seed) % 256]);

Friend friend(int seed, String name, {List<FriendPlay> history = const []}) =>
    Friend(publicKey: friendKey(seed), name: name, history: history);

FriendStatus playing(String name, {String? artist, String? album}) =>
    FriendStatus(
      name: name,
      nowPlaying: FriendNowPlaying(
        title: 'Paper Ladles',
        artist: artist,
        album: album,
      ),
    );

/// A [RoomHost] that hosts [initial] and does nothing else.
class FakeRoomHost extends RoomHost {
  FakeRoomHost([this.initial]);
  final RoomHostState? initial;

  @override
  RoomHostState? build() => initial;

  set value(RoomHostState? s) => state = s;
}

/// A [RoomGuest] that is in [initial] and records what it is asked.
class FakeRoomGuest extends RoomGuest {
  FakeRoomGuest([this.initial]);
  final RoomGuestState? initial;

  final List<String> calls = [];

  @override
  RoomGuestState? build() => initial;

  set value(RoomGuestState? s) => state = s;

  @override
  Future<RoomJoinOutcome> join(
    List<RoomAddress> addresses, {
    String? code,
    String? hostId,
  }) async {
    calls.add('join ${addresses.map((a) => a.port).join(',')}');
    return const RoomUnreachable();
  }

  @override
  Future<void> leave({RoomNotice? notice}) async {
    calls.add('leave');
    state = null;
  }
}

RoomMember member(String id, String name, {bool host = false}) =>
    RoomMember(id: id, name: name, color: 1, device: '', isHost: host);

/// This device as a guest of a room called [name] with [members].
RoomGuestState guestIn(String name, List<RoomMember> members) => RoomGuestState(
  phase: RoomGuestPhase.joined,
  address: const RoomAddress('127.0.0.1', 1),
  room: RoomState(name: name, members: members),
  memberId: 'me',
);

/// This device hosting a room called [name] with [members] (host first).
RoomHostState hosting(String name, List<RoomMember> members, {int port = 1}) =>
    RoomHostState(
      name: name,
      visibility: RoomVisibility.visible,
      code: '1234',
      port: port,
      addresses: const [],
      askBeforeJoin: true,
      rememberedComeIn: false,
      joinPermissions: RoomPermissions.listenOnly,
      members: members,
    );

/// Turns the private session on or off, as the profile's switch does.
void setPrivateSession(ProviderContainer c, bool on) => unawaited(
  c
      .read(friendsControllerProvider.notifier)
      .updateSettings(
        c.read(friendsControllerProvider).settings.copyWith(privateSession: on),
      ),
);
