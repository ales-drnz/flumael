import 'dart:typed_data';

import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_host.dart';

import '../friends/friend_fakes.dart';
import 'showcase_library.dart';

/// Invented people: the key each picture is kept under, and their names.
const me = 'Wanda';
const people = ['Renzo', 'Kees', 'Ivana', 'Fatou', 'Benno'];

/// Which of the portraits is whose, in the order of [people].
const peopleFaces = [16, 1, 14, 38, 19];

String avatarKey(int person) => 'a${person.toString().padLeft(15, '0')}';

/// What they listen to is in the showcase's library, so their covers are
/// the ones it draws. [covers] by album id, [portraits] in [people]'s order.
/// The first two hear [inMyRoom] when this device hosts ([showcaseRoom]).
FakeFriends showcaseFriends(
  Map<String, Uint8List> covers,
  List<Uint8List> portraits, {
  MediaEntity? inMyRoom,
}) {
  final now = DateTime.now().millisecondsSinceEpoch;
  FriendPlay heard(int album, int track, int minutes) {
    final t = tracksOf(albums[album])[track];
    return FriendPlay(
      title: t.name,
      artist: t.artist,
      album: t.album,
      atMs: now - minutes * 60000,
      coverKey: t.albumId,
    );
  }

  FriendNowPlaying hearing(int person, int album, int track) {
    final t = person < 2 && inMyRoom != null
        ? inMyRoom
        : tracksOf(albums[album])[track];
    return FriendNowPlaying(
      title: t.name,
      artist: t.artist,
      album: t.album,
      coverKey: t.albumId,
    );
  }

  Friend person(int i, int album, int minutes) => Friend(
    publicKey: friendKey(i + 1),
    name: people[i],
    color: i,
    lastSeenMs: now - minutes * 60000,
    avatarKey: avatarKey(i),
    history: [
      for (var k = 0; k < 9; k++)
        heard(
          (album + k * (k % 3) * 2) % albums.length,
          k,
          minutes + 4 + k * 5,
        ),
    ],
  );
  final friends = [
    person(0, 5, 0),
    person(1, 12, 0),
    person(2, 8, 0),
    person(3, 16, 95),
    person(4, 3, 1300),
  ];
  FriendStatus listening(int i, int album, int track) => FriendStatus(
    name: people[i],
    color: i,
    avatarKey: avatarKey(i),
    nowPlaying: hearing(i, album, track),
  );
  return FakeFriends(
      FriendsState(
        loaded: true,
        settings: friendsOn,
        data: FriendData(friends: friends),
        online: {
          friends[0].id: listening(0, 5, 2),
          friends[1].id: listening(1, 12, 4),
          friends[2].id: listening(2, 8, 1),
        },
      ),
    )
    ..coversOnDisk.addAll(covers)
    ..avatarsOnDisk.addAll({
      for (final (i, p) in portraits.indexed) avatarKey(i): p,
    });
}

/// A room this device hosts, with two of them in it.
RoomHostState showcaseRoom() => RoomHostState(
  name: 'Kitchen radio',
  visibility: RoomVisibility.visible,
  code: 'K7Q2M9',
  port: 47321,
  addresses: const ['music.example'],
  askBeforeJoin: true,
  rememberedComeIn: true,
  joinPermissions: RoomPermissions.listenOnly,
  members: [
    const RoomMember(
      id: 'me',
      name: me,
      color: 4,
      device: 'Desktop',
      isHost: true,
      permissions: RoomPermissions.all,
    ),
    for (final (i, permissions) in [
      (0, RoomPermissions.canAdd),
      (1, RoomPermissions.listenOnly),
    ])
      RoomMember(
        id: Friend(publicKey: friendKey(i + 1), name: people[i]).id,
        sync: RoomSyncState.inSync,
        name: people[i],
        color: i,
        device: i == 0 ? 'Laptop' : 'Phone',
        avatarKey: avatarKey(i),
        permissions: permissions,
      ),
  ],
);

/// [showcaseRoom] on screen: what is given to a guest shows at once.
class ShowcaseRoom extends FakeRoomHost {
  ShowcaseRoom() : super(showcaseRoom());

  @override
  void setPermissions(String memberId, RoomPermissions p) {
    value = state!.copyWith(
      members: [
        for (final m in state!.members)
          m.id == memberId ? m.copyWith(permissions: p) : m,
      ],
    );
  }
}
