import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/friends/friend_images.dart';
import 'package:flumael/infrastructure/room/room_audio.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_server.dart';
import 'package:flumael/infrastructure/room/secure_channel.dart';
import 'package:flutter_test/flutter_test.dart';

/// Room members' pictures over the room protocol, on a real server and
/// real clients on localhost: a guest announces its key in `hello`, the
/// host asks for the bytes only when it lacks them and checks them, and
/// guests fetch each other's (and the host's) from `/avatar`.

final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

/// A distinct picture per [n] (a PNG with a trailing byte: still a PNG to
/// every check, and a different hash).
Uint8List picture(int n) => Uint8List.fromList([..._png, n]);

class _Door implements RoomHostDelegate {
  final requests = <RoomJoinRequest>[];
  @override
  Future<RoomAdmission> admit(RoomJoinRequest request) async {
    requests.add(request);
    return const RoomAdmit(RoomPermissions.listenOnly);
  }

  @override
  void onIntent(String memberId, RoomIntent intent) {}
  @override
  Future<Object?> onRequest(
    String memberId,
    String op,
    Map<String, dynamic> args,
  ) async => null;
  @override
  Future<RoomAudio?> openAudio(String itemId) async => null;
  @override
  Future<Uint8List?> artwork(String itemId, String? albumId) async => null;
  @override
  void onMembersChanged() {}
}

/// The host's avatars "on disk".
class _Store {
  final Map<String, Uint8List> files = {};
  final reads = <String>[];
  final kept = <String>[];
  Future<Uint8List?> read(String key) async {
    reads.add(key);
    return files[key];
  }

  Future<void> keep(String key, Uint8List bytes) async {
    kept.add(key);
    files[key] = bytes;
  }
}

/// A peer that speaks the protocol by hand after the handshake, so a test
/// can send what [RoomClient] never would (an older guest, a lying one).
class _RawGuest {
  _RawGuest(this.channel);
  final SecureChannel channel;
  final frames = StreamController<Map<String, dynamic>>.broadcast();
  final seen = <String>[];

  static Future<_RawGuest> join(
    int port,
    RoomIdentity id, {
    Map<String, dynamic> extra = const {},
    Map<String, dynamic>? Function(Map<String, dynamic> avatarReq)? answer,
  }) async {
    final ws = await WebSocket.connect('ws://127.0.0.1:$port/ws');
    final channel = await SecureChannel.establish(
      ws,
      identity: id,
      initiator: true,
      version: roomProtocolVersion,
    );
    final g = _RawGuest(channel);
    channel.messages.listen((f) {
      g.seen.add(f.type);
      if (f.type == 'avatarReq' && answer != null) {
        final a = answer({'t': f.type, ...f.body});
        if (a != null) channel.send('avatar', a);
      }
      g.frames.add(f.body);
    });
    channel.send('join', {'name': 'Raw', 'col': 1, 'dev': 'Test', ...extra});
    return g;
  }

  Future<Map<String, dynamic>> welcome() => frames.stream
      .firstWhere((f) => f['t'] == 'welcome')
      .timeout(const Duration(seconds: 10));

  Future<void> close() => channel.close();
}

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  expect(done(), isTrue);
}

void main() {
  late RoomIdentity hostId;
  late _Door door;
  late _Store store;
  late Set<String> blocked;
  late RoomServer server;
  final hostPicture = picture(1);
  final hostKey = friendImageKeyOfBytes(hostPicture);

  setUp(() async {
    hostId = await RoomIdentity.ephemeral();
    door = _Door();
    store = _Store()..files[hostKey] = hostPicture;
    blocked = {};
    server = RoomServer(
      identity: hostId,
      delegate: door,
      host: RoomMember(
        id: hostId.id,
        name: 'Filip',
        color: 0,
        device: 'PC',
        isHost: true,
        avatarKey: hostKey,
      ),
      name: 'Serata',
      code: 'K7Q2M9',
      readAvatar: store.read,
      keepAvatar: store.keep,
      isBlocked: blocked.contains,
      avatarTimeout: const Duration(milliseconds: 500),
    );
    await server.start(port: 0);
  });

  tearDown(() => server.close());

  RoomAddress at() => RoomAddress('127.0.0.1', server.port);

  Future<RoomClient> joinAs(String name, {Uint8List? avatar}) async {
    final outcome = await RoomClient.join(
      at(),
      identity: await RoomIdentity.ephemeral(),
      profile: RoomProfile(name: name, color: 2, device: 'Mac', avatar: avatar),
    );
    return (outcome as RoomJoined).client;
  }

  test('a member round trips its key; a bad or missing one is none', () {
    const m = RoomMember(
      id: 'a',
      name: 'Marco',
      color: 1,
      device: 'Mac',
      avatarKey: '0123456789abcdef',
    );
    expect(RoomMember.fromJson(m.toJson()), m);
    expect(m.toJson()['av'], '0123456789abcdef');
    // An older peer's member: no field, initials.
    final old = Map<String, dynamic>.from(m.toJson())..remove('av');
    expect(RoomMember.fromJson(old).avatarKey, isNull);
    for (final bad in ['../../etc', 'ABCDEF0123456789', '0123', 42]) {
      final j = Map<String, dynamic>.from(m.toJson())..['av'] = bad;
      expect(RoomMember.fromJson(j).avatarKey, isNull, reason: '$bad');
    }
    // And a member without one sends no field at all.
    expect(m.copyWith(clearAvatar: true).toJson().containsKey('av'), isFalse);
  });

  test('a guest announces, the host fetches it once, keeps it and '
      'announces it; another guest fetches it and the host\'s', () async {
    final marcoPicture = picture(2);
    final marcoKey = friendImageKeyOfBytes(marcoPicture);
    final marco = await joinAs('Marco', avatar: marcoPicture);

    // Asked for (the host did not hold it), checked, on the request.
    final request = door.requests.single;
    expect(request.avatarKey, marcoKey);
    expect(request.avatar, marcoPicture);
    // Kept on disk once let in, and in the member's state.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(store.kept, [marcoKey]);
    expect(marco.state.member(marco.memberId)!.avatarKey, marcoKey);
    expect(marco.state.host!.avatarKey, hostKey);

    // A second guest with no picture of its own.
    final giulia = await joinAs('Giulia');
    expect(door.requests.last.avatarKey, isNull);
    expect(giulia.state.member(giulia.memberId)!.avatarKey, isNull);
    expect(await giulia.fetchAvatar(marcoKey), marcoPicture);
    expect(await giulia.fetchAvatar(hostKey), hostPicture);

    // The host's own /info carries the key (not the bytes).
    final info = await RoomInfo.fetch(at());
    expect(info!.hostAvatarKey, hostKey);

    await marco.leave();
    await giulia.leave();
  });

  test('a picture the host holds is not asked for again', () async {
    final p = picture(3);
    final key = friendImageKeyOfBytes(p);
    store.files[key] = p;
    final raw = await _RawGuest.join(
      server.port,
      await RoomIdentity.ephemeral(),
      extra: {'av': key},
      answer: (_) => fail('asked for a picture it holds'),
    );
    final welcome = await raw.welcome();
    expect(raw.seen, isNot(contains('avatarReq')));
    expect(store.kept, isEmpty);
    final state = RoomState.fromJson(
      Map<String, dynamic>.from(welcome['state'] as Map),
    );
    expect(state.member(welcome['you'] as String)!.avatarKey, key);
    await raw.close();
  });

  test('a kept picture is not shown for a device it is not of', () async {
    final p = picture(4);
    final key = friendImageKeyOfBytes(p);
    store.files[key] = p;
    final strict = RoomServer(
      identity: hostId,
      delegate: door,
      host: RoomMember(
        id: hostId.id,
        name: 'Filip',
        color: 0,
        device: 'PC',
        isHost: true,
      ),
      name: 'Serata',
      code: 'K7Q2M9',
      readAvatar: store.read,
      ownsAvatar: (_, _) => false,
      avatarTimeout: const Duration(milliseconds: 200),
    );
    await strict.start(port: 0);
    addTearDown(strict.close);
    final raw = await _RawGuest.join(
      strict.port,
      await RoomIdentity.ephemeral(),
      extra: {'av': key},
    );
    await raw.welcome();
    expect(raw.seen, contains('avatarReq'));
    expect(door.requests.last.avatar, isNull);
    await raw.close();
  });

  test('an older guest (no key) is asked nothing and shows initials', () async {
    final raw = await _RawGuest.join(
      server.port,
      await RoomIdentity.ephemeral(),
    );
    final welcome = await raw.welcome();
    expect(raw.seen, isNot(contains('avatarReq')));
    final state = RoomState.fromJson(
      Map<String, dynamic>.from(welcome['state'] as Map),
    );
    expect(state.member(welcome['you'] as String)!.avatarKey, isNull);
    await raw.close();
  });

  group('refused pictures', () {
    Future<String?> announced(
      Map<String, dynamic> extra,
      Map<String, dynamic>? Function(Map<String, dynamic>) answer, {
      List<String>? seen,
    }) async {
      final raw = await _RawGuest.join(
        server.port,
        await RoomIdentity.ephemeral(),
        extra: extra,
        answer: answer,
      );
      final welcome = await raw.welcome();
      seen?.addAll(raw.seen);
      final state = RoomState.fromJson(
        Map<String, dynamic>.from(welcome['state'] as Map),
      );
      await raw.close();
      return state.member(welcome['you'] as String)!.avatarKey;
    }

    test('bytes that do not hash to the key', () async {
      final key = friendImageKeyOfBytes(picture(4));
      final got = await announced({
        'av': key,
      }, (_) => {'key': key, 'b64': base64Encode(picture(5))});
      expect(got, isNull);
      expect(door.requests.last.avatar, isNull);
      expect(store.kept, isEmpty);
    });

    test('too large', () async {
      final big = Uint8List.fromList([
        ..._png,
        ...List<int>.filled(friendImageMaxBytes, 7),
      ]);
      final key = friendImageKeyOfBytes(big);
      final got = await announced({
        'av': key,
      }, (_) => {'key': key, 'b64': base64Encode(big)});
      expect(got, isNull);
      expect(store.kept, isEmpty);
    });

    test('not a JPEG or PNG', () async {
      final text = Uint8List.fromList(utf8.encode('<svg>not a picture</svg>'));
      final key = friendImageKeyOfBytes(text);
      final got = await announced({
        'av': key,
      }, (_) => {'key': key, 'b64': base64Encode(text)});
      expect(got, isNull);
      expect(store.kept, isEmpty);
    });

    test('another key than the one announced', () async {
      final key = friendImageKeyOfBytes(picture(6));
      final other = picture(7);
      final got = await announced(
        {'av': key},
        (_) => {
          'key': friendImageKeyOfBytes(other),
          'b64': base64Encode(other),
        },
      );
      expect(got, isNull);
      expect(store.kept, isEmpty);
    });

    test('no answer: the guest comes in without one', () async {
      final key = friendImageKeyOfBytes(picture(8));
      final got = await announced({'av': key}, (_) => null);
      expect(got, isNull);
    });

    test('a key that is not one is never asked for', () async {
      final seen = <String>[];
      final got = await announced(
        {'av': '../../../x'},
        (_) => fail('asked for a bad key'),
        seen: seen,
      );
      expect(got, isNull);
      expect(seen, isNot(contains('avatarReq')));
      expect(store.reads, isNot(contains('../../../x')));
    });
  });

  test('/avatar serves only announced keys to a member', () async {
    final guest = await joinAs('Marco');
    final http = HttpClient();
    Future<int> status(List<String> segs) async {
      final req = await http.getUrl(at().http.replace(pathSegments: segs));
      final res = await req.close();
      await res.drain<void>();
      return res.statusCode;
    }

    expect(await status(['avatar', guest.token, hostKey]), HttpStatus.ok);
    expect(await status(['avatar', 'nope', hostKey]), HttpStatus.forbidden);
    // A key the host holds but nobody in the room announced.
    final other = picture(9);
    final otherKey = friendImageKeyOfBytes(other);
    store.files[otherKey] = other;
    expect(
      await status(['avatar', guest.token, otherKey]),
      HttpStatus.forbidden,
    );
    expect(await guest.fetchAvatar(otherKey), isNull);
    http.close(force: true);
    await guest.leave();
  });

  test('fetchAvatar refuses bytes that are not the key\'s picture', () async {
    // The host's store answers other bytes under its own key.
    store.files[hostKey] = picture(10);
    final guest = await joinAs('Marco');
    expect(await guest.fetchAvatar(hostKey), isNull);
    await guest.leave();
  });

  test('the host changes its picture mid-room', () async {
    final guest = await joinAs('Marco');
    final next = picture(11);
    final nextKey = friendImageKeyOfBytes(next);
    store.files[nextKey] = next;
    final changed = guest.states.firstWhere(
      (s) => s.host?.avatarKey == nextKey,
    );
    server.setRoom(host: server.state.host!.copyWith(avatarKey: nextKey));
    await changed.timeout(const Duration(seconds: 5));
    expect(await guest.fetchAvatar(nextKey), next);
    await guest.leave();
  });

  group('while a guest let in before says it has a picture', () {
    late RoomIdentity id;
    late _RawGuest back;

    /// In once, and now again, waited for.
    setUp(() async {
      id = await RoomIdentity.ephemeral();
      final first = await _RawGuest.join(server.port, id);
      await _until(() => server.guests.isNotEmpty);
      await first.close();
      await _until(() => server.guests.isEmpty);
      back = await _RawGuest.join(
        server.port,
        id,
        extra: {'av': friendImageKeyOfBytes(picture(20))},
      );
      await _until(() => back.seen.contains('avatarReq'));
    });
    tearDown(() => back.close());

    test('blocked, it is told no like anybody', () async {
      blocked.add(id.id);
      final knock = await _RawGuest.join(server.port, id);
      addTearDown(knock.close);
      await _until(() => knock.seen.contains('reject'));
      expect(knock.seen, ['pending', 'reject']);
    });

    test('blocked meanwhile, it stays out', () async {
      blocked.add(id.id);
      await server.kick(id.id);
      await _until(() => back.seen.contains('reject'));
      expect(back.seen, isNot(contains('welcome')));
      expect(server.guests, isEmpty);
    });

    test('sent away, it is asked about again', () async {
      await server.kick(id.id);
      await _until(() => back.seen.contains('reject'));
      expect(server.guests, isEmpty);
      final again = await _RawGuest.join(server.port, id);
      await _until(() => server.guests.isNotEmpty);
      expect(door.requests, hasLength(2));
      await again.close();
    });

    test('a room that closes lets nobody in', () async {
      await server.close();
      await _until(() => back.channel.closeCode != null);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(back.seen, isNot(contains('welcome')));
      expect(server.guests, isEmpty);
    });
  });

  test('what a guest may do does not come back with it', () async {
    final id = await RoomIdentity.ephemeral();
    final first = await _RawGuest.join(server.port, id);
    await _until(() => server.guests.isNotEmpty);
    server.setPermissions(id.id, RoomPermissions.all);
    final again = await _RawGuest.join(
      server.port,
      id,
      extra: {'av': friendImageKeyOfBytes(picture(21))},
    );
    await _until(() => again.seen.contains('avatarReq'));
    server.setPermissions(id.id, RoomPermissions.listenOnly);
    await _until(() => again.seen.contains('welcome'));
    expect(server.guests.single.permissions, RoomPermissions.listenOnly);
    await first.close();
    await again.close();
  });
}
