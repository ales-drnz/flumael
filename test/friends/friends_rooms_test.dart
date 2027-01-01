// Two real friend nodes on localhost and the room each device is in: what
// a guest tells its friends about its room (host id and names — never a
// code — and nothing in a private session), and how a "listen with me"
// ask is answered by a device that is already in a room: the room itself
// when the asker is in it, a reasoned no — without a prompt, and without
// leaving — when this device is a guest.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flumael/infrastructure/friends/friend_node.dart';
import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/sharing_rules.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'friend_fakes.dart';

/// Only what the friends controller reads of the player.
class _FakePlayback implements PlaybackService {
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());
  final _seeks = StreamController<void>.broadcast();
  @override
  Stream<void> get seekCompletedStream => _seeks.stream;
  final positions = StreamController<Duration>.broadcast();
  @override
  Stream<Duration> get positionStream => positions.stream;
  @override
  Duration get position => Duration.zero;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Me extends RoomSettingsController {
  _Me(this.name);
  final String name;
  @override
  RoomSettings build() => RoomSettings(displayName: name);
}

Future<void> _until(bool Function() ok, {String? what}) async {
  for (var i = 0; i < 200; i++) {
    if (ok()) return;
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  fail('timed out waiting for ${what ?? 'condition'}');
}

class _Device {
  _Device(this.c, this.id, this.guest);
  final ProviderContainer c;
  final RoomIdentity id;
  final FakeRoomGuest guest;

  FriendsController get ctl => c.read(friendsControllerProvider.notifier);
  FriendsState get st => c.read(friendsControllerProvider);
}

void main() {
  late SharedPreferences prefs;
  late Directory dir;

  setUp(() async {
    SharedPreferences.setMockInitialValues(friendsOnPrefs);
    prefs = await SharedPreferences.getInstance();
    dir = await Directory.systemTemp.createTemp('friends_rooms');
  });
  tearDown(() async {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // A save on its way put a file back while the folder was emptied.
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await dir.delete(recursive: true);
    }
  });

  Future<_Device> device(
    String name, {
    RoomGuestState? Function(RoomIdentity me)? guest,
    RoomHostState? Function(RoomIdentity me)? host,
  }) async {
    final id = await RoomIdentity.ephemeral();
    final g = FakeRoomGuest(guest?.call(id));
    final h = FakeRoomHost(host?.call(id));
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackServiceProvider.overrideWithValue(_FakePlayback()),
        roomIdentityProvider.overrideWith((ref) async => id),
        roomSettingsControllerProvider.overrideWith(() => _Me(name)),
        currentServerIdProvider.overrideWithValue('srv'),
        ownServerIdProvider.overrideWithValue('srv'),
        friendsStoreFileProvider.overrideWith(
          (ref) async => File('${dir.path}/$name.json'),
        ),
        roomGuestProvider.overrideWith(() => g),
        roomHostProvider.overrideWith(() => h),
      ],
    );
    c.listen(friendsControllerProvider, (_, _) {});
    addTearDown(c.dispose);
    return _Device(c, id, g);
  }

  /// Makes [a] and [b] friends and waits until each sees the other online.
  Future<void> befriend(_Device a, _Device b) async {
    await _until(() => a.ctl.nodePort > 0 && b.ctl.nodePort > 0);
    await a.ctl.sendRequest(RoomAddress('127.0.0.1', b.ctl.nodePort));
    await _until(() => b.st.data.incoming.isNotEmpty, what: 'request');
    await b.ctl.accept(a.id.id);
    await _until(
      () =>
          a.st.online.containsKey(b.id.id) && b.st.online.containsKey(a.id.id),
      what: 'friendship',
    );
  }

  test(
    'a link is answered by the device it was made on, or by no one',
    () async {
      final alex = await device('Alex');
      final sara = await device('Sara');
      await _until(() => alex.ctl.nodePort > 0 && sara.ctl.nodePort > 0);
      final at = RoomAddress('127.0.0.1', sara.ctl.nodePort);
      expect(
        await alex.ctl.sendRequest(at, expectedId: 'someone else'),
        isNull,
      );
      expect(alex.st.data.outgoing, isEmpty);
      expect(sara.st.data.incoming, isEmpty);
      expect(await alex.ctl.sendRequest(at, expectedId: sara.id.id), isNotNull);
    },
  );

  test(
    'in a private session a friend who may come in is asked about',
    () async {
      final alex = await device('Alex');
      final sara = await device('Sara');
      await befriend(alex, sara);
      sara.ctl.setCanJoinWithoutAsking(alex.id.id, true);
      await sara.ctl.updateSettings(
        sara.st.settings.copyWith(privateSession: true),
      );
      unawaited(alex.ctl.join(sara.id.id));
      await _until(() => sara.st.joinAsks.isNotEmpty, what: 'the question');
      // Given up: there is nobody to answer any more.
      alex.ctl.cancelJoin(sara.id.id);
      await _until(() => sara.st.joinAsks.isEmpty, what: 'the end of it');
    },
  );

  group('a question to listen together ends', () {
    test('when who asked goes away', () async {
      final alex = await device('Alex');
      final sara = await device('Sara');
      await befriend(alex, sara);
      final joining = alex.ctl.join(sara.id.id);
      await _until(() => sara.st.joinAsks.isNotEmpty, what: 'the question');
      await alex.ctl.updateSettings(alex.st.settings.copyWith(enabled: false));
      expect(await joining, isNot(FriendJoinResult.joined));
      await _until(() => sara.st.joinAsks.isEmpty, what: 'the end of it');
      // A late yes, from a notification, opens no room.
      await sara.ctl.acceptJoinAsk(alex.id.id);
      expect(sara.c.read(roomHostProvider), isNull);
    });

    test('after a time', () async {
      final before = FriendsController.joinAskFor;
      addTearDown(() => FriendsController.joinAskFor = before);
      FriendsController.joinAskFor = const Duration(milliseconds: 400);
      final alex = await device('Alex');
      final sara = await device('Sara');
      await befriend(alex, sara);
      unawaited(alex.ctl.join(sara.id.id));
      await _until(() => sara.st.joinAsks.isNotEmpty, what: 'the question');
      await _until(() => sara.st.joinAsks.isEmpty, what: 'the end of it');
    });
  });

  test('a friendship ended while they were away ends for them too', () async {
    final alex = await device('Alex');
    final sara = await device('Sara');
    await befriend(alex, sara);
    await sara.ctl.updateSettings(sara.st.settings.copyWith(enabled: false));
    await _until(() => alex.st.online.isEmpty, what: 'offline');
    alex.ctl.remove(sara.id.id);
    expect(alex.st.data.ended, [sara.id.id]);
    expect(sara.st.data.friend(alex.id.id), isNotNull);

    await sara.ctl.updateSettings(sara.st.settings.copyWith(enabled: true));
    // Alex's address may be another by now: Sara finds it again by itself.
    await _until(
      () => sara.st.data.friend(alex.id.id) == null,
      what: 'the word that it ended',
    );
    // Friends again: nothing is left of it.
    await _until(() => sara.ctl.nodePort > 0 && alex.ctl.nodePort > 0);
    await befriend(sara, alex);
    expect(alex.st.data.ended, isEmpty);
  });

  group('blocked', () {
    BlockedPerson as(_Device d, String name) => BlockedPerson(
      id: d.id.id,
      name: name,
      color: 1,
      device: 'iPhone',
      atMs: 1000,
    );

    test('a friend is not told until they are unblocked', () async {
      final alex = await device('Alex');
      final sara = await device('Sara');
      await befriend(alex, sara);
      await alex.c
          .read(roomSettingsControllerProvider.notifier)
          .remember(
            RememberedDevice(
              id: sara.id.id,
              name: 'Sara',
              color: 1,
              permissions: RoomPermissions.listenOnly,
            ),
          );
      alex.ctl.setCanJoinWithoutAsking(sara.id.id, true);
      expect(alex.ctl.admitsToRoom(sara.id.id), isTrue);

      alex.ctl.block(as(sara, 'Sara'));
      expect(alex.st.friends, isEmpty);
      expect(alex.ctl.admitsToRoom(sara.id.id), isFalse);
      expect(
        alex.c
            .read(roomSettingsControllerProvider)
            .rememberedDevice(sara.id.id),
        isNull,
      );
      await _until(() => sara.st.online.isEmpty, what: 'the link to close');

      // They come back, and find nobody: still a friend to them.
      final at = RoomAddress('127.0.0.1', alex.ctl.nodePort);
      final node = FriendNode(identity: sara.id, onLink: (_) {});
      await node.start(port: 0);
      addTearDown(node.stop);
      final link = (await node.connect(at))!;
      final heard = <String>[];
      link.messages.listen((m) => heard.add(m.type));
      link.send('hi', {'n': 'Sara', 'friend': true});
      await link.closed.timeout(const Duration(seconds: 3));
      expect(heard, isEmpty);
      expect(sara.st.data.friend(alex.id.id), isNotNull);

      // It is on disk, and holds after a restart.
      await alex.ctl.flush();
      final kept = await FriendStore(File('${dir.path}/Alex.json')).load();
      expect(kept.blocked, [as(sara, 'Sara')]);

      alex.ctl.unblock(sara.id.id);
      expect(alex.st.friends, isEmpty, reason: 'not friends again by itself');
      final again = (await node.connect(at))!;
      final told = <String>[];
      again.messages.listen((m) => told.add(m.type));
      again.send('hi', {'n': 'Sara', 'friend': true});
      await _until(() => told.contains('unfriend'), what: 'the end of it');
    });

    test('whoever asks stays waiting, and asks for nothing', () async {
      final alex = await device('Alex');
      final sara = await device('Sara');
      await _until(() => alex.ctl.nodePort > 0 && sara.ctl.nodePort > 0);
      final at = RoomAddress('127.0.0.1', alex.ctl.nodePort);
      await sara.ctl.sendRequest(at);
      await _until(() => alex.st.data.incoming.isNotEmpty, what: 'the request');

      alex.ctl.block(as(sara, 'Sara'));
      expect(alex.st.data.incoming, isEmpty);
      await sara.ctl.sendRequest(at);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(alex.st.data.incoming, isEmpty);
      expect(sara.st.data.outgoing, hasLength(1), reason: 'no answer came');

      // Nor is somebody blocked asked by mistake.
      final link = await alex.ctl.sendRequest(
        RoomAddress('127.0.0.1', sara.ctl.nodePort),
      );
      expect(link?.peerId, sara.id.id);
      expect(alex.st.data.outgoing, isEmpty);

      alex.ctl.unblock(sara.id.id);
      await sara.ctl.sendRequest(at);
      await _until(() => alex.st.data.incoming.isNotEmpty, what: 'a new one');
    });
  });

  test('until the rules are accepted Friends stays off', () async {
    await prefs.remove(SharingRules.prefKey);
    final alex = await device('Alex');
    await _until(() => alex.st.loaded);
    expect(alex.st.settings.enabled, isFalse);
    await alex.ctl.updateSettings(friendsOn);
    expect(alex.st.settings.enabled, isFalse);
    expect(alex.ctl.nodePort, 0);

    alex.c.read(sharingRulesProvider.notifier).accept();
    await alex.ctl.updateSettings(friendsOn);
    expect(alex.ctl.nodePort, greaterThan(0));
    expect(prefs.getBool(SharingRules.prefKey), isTrue);
  });

  test('a stranger who claims a friendship is told nothing', () async {
    final alex = await device('Alex');
    await _until(() => alex.ctl.nodePort > 0);
    final node = FriendNode(
      identity: await RoomIdentity.ephemeral(),
      onLink: (_) {},
    );
    await node.start(port: 0);
    addTearDown(node.stop);
    final link = (await node.connect(
      RoomAddress('127.0.0.1', alex.ctl.nodePort),
    ))!;
    final heard = <String>[];
    link.messages.listen((m) => heard.add(m.type));
    link.send('hi', {'n': 'Sara', 'friend': true});
    // Shapes that are not the protocol's are no error either.
    link
      ..send('history', {'items': 'none'})
      ..send('hi', {'n': 7, 'col': 'red', 'friend': true});
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(heard, ['hi']);
  });

  test('a declined request cannot come back at once', () async {
    final alex = await device('Alex');
    final sara = await device('Sara');
    await _until(() => alex.ctl.nodePort > 0 && sara.ctl.nodePort > 0);
    final at = RoomAddress('127.0.0.1', sara.ctl.nodePort);
    await alex.ctl.sendRequest(at);
    await _until(() => sara.st.data.incoming.isNotEmpty, what: 'request');
    sara.ctl.decline(alex.id.id);
    await _until(() => alex.st.data.outgoing.isEmpty, what: 'the no');
    await alex.ctl.sendRequest(at);
    await _until(() => alex.st.data.outgoing.isEmpty, what: 'the no again');
    expect(sara.st.data.incoming, isEmpty);
    // Another key from the same address is no way round it.
    final other = await device('Other');
    await _until(() => other.ctl.nodePort > 0);
    await other.ctl.sendRequest(at);
    await _until(() => other.st.data.outgoing.isEmpty, what: 'the same no');
    expect(sara.st.data.incoming, isEmpty);
  });

  test('a request taken back is taken off their list', () async {
    final alex = await device('Alex');
    final sara = await device('Sara');
    await _until(() => alex.ctl.nodePort > 0 && sara.ctl.nodePort > 0);
    await alex.ctl.sendRequest(RoomAddress('127.0.0.1', sara.ctl.nodePort));
    await _until(() => sara.st.data.incoming.isNotEmpty, what: 'request');
    alex.ctl.cancelRequest(sara.id.id);
    expect(alex.st.data.outgoing, isEmpty);
    await _until(() => sara.st.data.incoming.isEmpty, what: 'its end');
    // Asked again, all goes on as ever.
    await befriend(alex, sara);
    expect(alex.st.data.ended, isEmpty);
  });

  test('a yes to a request taken back while away is undone', () async {
    final alex = await device('Alex');
    final sara = await device('Sara');
    await _until(() => alex.ctl.nodePort > 0 && sara.ctl.nodePort > 0);
    final link = await alex.ctl.sendRequest(
      RoomAddress('127.0.0.1', sara.ctl.nodePort),
    );
    await _until(() => sara.st.data.incoming.isNotEmpty, what: 'request');
    await link!.close();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    alex.ctl.cancelRequest(sara.id.id);
    expect(sara.st.data.incoming, isNotEmpty);
    await sara.ctl.accept(alex.id.id);
    expect(sara.st.data.friends, isNotEmpty);
    await _until(() => sara.st.data.friends.isEmpty, what: 'the word of it');
    expect(alex.st.data.friends, isEmpty);
  });

  test('a stranger who goes on talking is let go', () async {
    final alex = await device('Alex');
    await _until(() => alex.ctl.nodePort > 0);
    final node = FriendNode(
      identity: await RoomIdentity.ephemeral(),
      onLink: (_) {},
    );
    await node.start(port: 0);
    addTearDown(node.stop);
    var changes = 0;
    alex.c.listen(friendsControllerProvider, (_, _) => changes++);
    final at = RoomAddress('127.0.0.1', alex.ctl.nodePort);
    // A no to nothing changes nothing.
    final first = (await node.connect(at))!;
    for (var i = 0; i < 10; i++) {
      first.send('friendNo');
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(changes, 0);
    await first.close();

    final link = (await node.connect(at))!;
    for (var i = 0; i < 200; i++) {
      link.send('friendReq', {'n': 'Name $i'});
    }
    await link.closed.timeout(const Duration(seconds: 5));
    expect(changes, lessThanOrEqualTo(friendMaxStrangerMessages));
  });

  test('told no to listening together, a friend waits', () async {
    final alex = await device('Alex');
    final sara = await device('Sara');
    await befriend(alex, sara);
    final first = alex.ctl.join(sara.id.id);
    await _until(() => sara.st.joinAsks.isNotEmpty, what: 'the question');
    sara.ctl.declineJoinAsk(alex.id.id);
    expect(await first, FriendJoinResult.declined);
    var asked = 0;
    sara.c.listen(friendsControllerProvider, (_, now) {
      if (now.joinAsks.isNotEmpty) asked++;
    });
    expect(await alex.ctl.join(sara.id.id), FriendJoinResult.declined);
    expect(asked, 0);
  });

  test('a yes ends with the friendship', () async {
    final alex = await device('Alex');
    final sara = await device(
      'Sara',
      host: (me) =>
          hosting('Stanza di Sara', [member(me.id, 'Sara', host: true)]),
    );
    await befriend(alex, sara);
    sara.ctl.setHideMyActivity(alex.id.id, true);
    await _until(() => alex.st.online[sara.id.id]?.room == null);
    final joining = alex.ctl.join(sara.id.id);
    await _until(() => sara.st.joinAsks.isNotEmpty, what: 'the question');
    await sara.ctl.acceptJoinAsk(alex.id.id);
    await joining;
    expect(sara.ctl.admitsToRoom(alex.id.id), isTrue);
    sara.ctl.remove(alex.id.id);
    expect(sara.ctl.admitsToRoom(alex.id.id), isFalse);
  });

  test('a friend hidden from keeps no last track', () async {
    final alex = await device('Alex');
    final sara = await device('Sara');
    await befriend(alex, sara);
    (sara.c.read(playbackServiceProvider) as _FakePlayback).current.add(
      const PlayableTrack(
        track: MediaEntity(id: 't', name: 'Vetri', type: MediaItemType.song),
        mediaId: 'http://srv/t',
        playSessionId: 's',
        playbackSource: 'Streaming',
      ),
    );
    Friend friend() => alex.st.data.friend(sara.id.id)!;
    await _until(() => friend().lastNowPlaying != null, what: 'the track');
    sara.ctl.setHideMyActivity(alex.id.id, true);
    await _until(() => friend().lastNowPlaying == null, what: 'its end');
    expect(friend().history, isEmpty);
  });

  group('who joined without asking, before each friend alone said it', () {
    for (final (rule, marco, giulia) in [
      ('everyone', true, true),
      ('chosen', true, false),
      ('ask', false, false),
    ]) {
      test('$rule: $marco, $giulia', () async {
        await prefs.setString(
          'friends_settings',
          jsonEncode({...friendsOn.toJson(), 'enabled': false, 'join': rule}),
        );
        await FriendStore(File('${dir.path}/Alex.json')).save(
          FriendData(
            friends: [
              friend(1, 'Marco').copyWith(canJoinWithoutAsking: true),
              friend(2, 'Giulia'),
            ],
          ),
        );
        final alex = await device('Alex');
        bool moved() =>
            !prefs.getString('friends_settings')!.contains('"join"');
        await _until(moved, what: 'the move');
        expect(
          [for (final f in alex.st.data.friends) f.canJoinWithoutAsking],
          [marco, giulia],
        );
        final kept = await FriendStore(File('${dir.path}/Alex.json')).load();
        expect(
          [for (final f in kept.friends) f.canJoinWithoutAsking],
          [marco, giulia],
        );
      });
    }
  });

  test('a guest tells friends whose room it is in, never its code', () async {
    final alex = await device('Alex');
    final sara = await device(
      'Sara',
      guest: (me) => guestIn('Stanza di Zed', [
        member('zed', 'Zed', host: true),
        member(me.id, 'Sara'),
      ]),
    );
    await befriend(alex, sara);
    await _until(
      () => alex.st.online[sara.id.id]?.inRoom != null,
      what: 'inRoom',
    );
    final inRoom = alex.st.online[sara.id.id]!.inRoom!;
    expect(inRoom.hostId, 'zed');
    expect(inRoom.name, 'Stanza di Zed');
    expect(inRoom.hostName, 'Zed');
    expect(alex.st.online[sara.id.id]!.room, isNull);

    // A private session says nothing about it.
    setPrivateSession(sara.c, true);
    await _until(
      () => alex.st.online[sara.id.id]?.inRoom == null,
      what: 'private session',
    );
    setPrivateSession(sara.c, false);
    await _until(() => alex.st.online[sara.id.id]?.inRoom != null);
  });

  test(
    'a guest asked to listen: no prompt, does not leave, says why',
    () async {
      final alex = await device('Alex');
      final sara = await device(
        'Sara',
        guest: (me) => guestIn('Stanza di Zed', [
          member('zed', 'Zed', host: true),
          member(me.id, 'Sara'),
        ]),
      );
      await befriend(alex, sara);
      final result = await alex.ctl.join(sara.id.id);
      expect(result, FriendJoinResult.inRoom);
      expect(sara.st.joinAsks, isEmpty);
      expect(sara.guest.calls, isEmpty, reason: 'Sara must not leave');
      expect(sara.c.read(roomGuestProvider), isNotNull);
      expect(sara.c.read(roomHostProvider), isNull);
    },
  );

  test('asked by someone already in my room: the room, no prompt', () async {
    final alex = await device('Alex');
    final sara = await device(
      'Sara',
      host: (me) => hosting('Stanza di Sara', [
        member(me.id, 'Sara', host: true),
        member(alex.id.id, 'Alex'),
      ], port: 45678),
    );
    await befriend(alex, sara);
    // Sara hides her activity from Alex, so Alex does not see the room and
    // asks instead of walking in.
    sara.ctl.setHideMyActivity(alex.id.id, true);
    await _until(() => alex.st.online[sara.id.id]?.room == null);
    await alex.ctl.join(sara.id.id);
    // Alex was answered with the room (and went to it), Sara asked nothing.
    expect(alex.guest.calls, ['join 45678']);
    expect(sara.st.joinAsks, isEmpty);
  });

  test('a yes that comes after giving up does not enter the room', () async {
    final alex = await device('Alex');
    final sara = await device(
      'Sara',
      host: (me) => hosting('Stanza di Sara', [
        member(me.id, 'Sara', host: true),
      ], port: 45678),
    );
    await befriend(alex, sara);
    sara.ctl.setHideMyActivity(alex.id.id, true);
    await _until(() => alex.st.online[sara.id.id]?.room == null);
    final joining = alex.ctl.join(sara.id.id);
    await _until(() => sara.st.joinAsks.isNotEmpty, what: 'the question');
    alex.ctl.cancelJoin(sara.id.id);
    expect(await joining, FriendJoinResult.cancelled);
    await sara.ctl.acceptJoinAsk(alex.id.id);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(alex.guest.calls, isEmpty);
  });

  test('a status that only moves the playhead saves nothing', () async {
    final alex = await device('Alex');
    final sara = await device('Sara');
    await befriend(alex, sara);
    final player = sara.c.read(playbackServiceProvider) as _FakePlayback;
    player.current.add(
      const PlayableTrack(
        track: MediaEntity(id: 't', name: 'Vetri', type: MediaItemType.song),
        mediaId: 'http://srv/t',
        playSessionId: 's',
        playbackSource: 'Streaming',
      ),
    );
    FriendNowPlaying? now() => alex.st.online[sara.id.id]?.nowPlaying;
    await _until(() => now() != null, what: 'now playing');
    expect(alex.st.data.friend(sara.id.id)!.lastNowPlaying?.title, 'Vetri');
    final before = alex.st.data;
    final at = now()!.atMs;
    player._seeks.add(null);
    await _until(() => now()!.atMs != at, what: 'the next status');
    expect(identical(alex.st.data, before), isTrue);

    // Their going offline is when they were last seen.
    final seen = before.friend(sara.id.id)!.lastSeenMs;
    await sara.ctl.updateSettings(sara.st.settings.copyWith(enabled: false));
    await _until(() => alex.st.online.isEmpty, what: 'offline');
    expect(alex.st.data.friend(sara.id.id)!.lastSeenMs, greaterThan(seen));
  });

  group('turned off while going online', () {
    /// A device whose identity, or whose store, answers when told to.
    ({ProviderContainer c, FriendsController ctl}) slow({
      Future<RoomIdentity>? identity,
      Future<File>? store,
    }) {
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          playbackServiceProvider.overrideWithValue(_FakePlayback()),
          roomIdentityProvider.overrideWith(
            (ref) => identity ?? RoomIdentity.ephemeral(),
          ),
          roomSettingsControllerProvider.overrideWith(() => _Me('Alex')),
          currentServerIdProvider.overrideWithValue('srv'),
          ownServerIdProvider.overrideWithValue('srv'),
          friendsStoreFileProvider.overrideWith(
            (ref) => store ?? Future.value(File('${dir.path}/slow.json')),
          ),
          roomGuestProvider.overrideWith(FakeRoomGuest.new),
          roomHostProvider.overrideWith(FakeRoomHost.new),
        ],
      );
      c.listen(friendsControllerProvider, (_, _) {});
      addTearDown(c.dispose);
      return (c: c, ctl: c.read(friendsControllerProvider.notifier));
    }

    Future<void> turn(FriendsController ctl, ProviderContainer c, bool on) =>
        ctl.updateSettings(
          c.read(friendsControllerProvider).settings.copyWith(enabled: on),
        );

    test('the node does not start', () async {
      final identity = Completer<RoomIdentity>();
      final d = slow(identity: identity.future);
      await _until(() => d.c.read(friendsControllerProvider).loaded);
      await turn(d.ctl, d.c, false);
      identity.complete(await RoomIdentity.ephemeral());
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(d.ctl.nodePort, 0);
    });

    test('nor when the store was still being read', () async {
      final store = Completer<File>();
      final d = slow(store: store.future);
      await turn(d.ctl, d.c, false);
      store.complete(File('${dir.path}/slow.json'));
      await _until(() => d.c.read(friendsControllerProvider).loaded);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(d.ctl.nodePort, 0);
    });

    test('off and on again, it runs', () async {
      final d = slow();
      await _until(() => d.ctl.nodePort > 0);
      final off = turn(d.ctl, d.c, false);
      final on = turn(d.ctl, d.c, true);
      await Future.wait([off, on]);
      expect(d.ctl.nodePort, greaterThan(0));
    });
  });
}
