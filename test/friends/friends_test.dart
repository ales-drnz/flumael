import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/friends/friend_node.dart';
import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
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
  Duration get position => const Duration(seconds: 42);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Me extends RoomSettingsController {
  _Me(this.name, this.color);
  final String name;
  final int color;
  @override
  RoomSettings build() => RoomSettings(displayName: name, color: color);
}

Future<void> _until(bool Function() ok, {String? what}) async {
  for (var i = 0; i < 200; i++) {
    if (ok()) return;
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  fail('timed out waiting for ${what ?? 'condition'}');
}

void main() {
  group('names match across libraries', () {
    test('editions and spelling do not split an album', () {
      expect(
        friendMatchKey('Neon Harbour', 'Il lungo inverno (Remastered 2011)'),
        friendMatchKey('neon harbour', 'Il Lungo Inverno'),
      );
      expect(
        friendMatchKey('The Velvet Orchard', 'Midnight Radio [Deluxe Edition]'),
        friendMatchKey('Velvet Orchard', 'Midnight Radio'),
      );
      expect(
        friendMatchKey('Björsk', 'Dépôt'),
        isNot(friendMatchKey('Bjorsk', 'Post')),
      );
      expect(friendMatchKey('X', null), isNull);
    });

    test('history keeps the window and the newest first', () {
      const day = Duration.millisecondsPerDay;
      const now = 100 * day;
      final kept = trimHistory([
        const FriendPlay(title: 'old', atMs: now - 31 * day),
        const FriendPlay(title: 'a', atMs: now - day),
        const FriendPlay(title: 'b', atMs: now - 10),
      ], nowMs: now);
      expect(kept.map((p) => p.title), ['b', 'a']);
      expect(
        trimHistory([
          for (var i = 0; i < 600; i++) FriendPlay(title: '$i', atMs: now - i),
        ], nowMs: now),
        hasLength(500),
      );
    });
  });

  test('what a friend sends is cut to what a page can show', () {
    final long = 'x' * 300000;
    final play = FriendPlay.fromJson({
      't': long,
      'ar': long,
      'al': long,
      'at': 1,
    })!;
    expect([play.title, play.artist, play.album], everyElement(hasLength(200)));
    final now = FriendNowPlaying.fromJson({'t': long, 'ar': long, 'al': long})!;
    expect([now.title, now.artist, now.album], everyElement(hasLength(200)));
    final room = FriendRoom.fromJson({'n': long, 'p': 1, 'code': long})!;
    expect(room.code, hasLength(32));
  });

  test('a store that cannot be read is set aside, never replaced', () async {
    final dir = await Directory.systemTemp.createTemp('friends');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/friends.json');
    await file.writeAsString('{"friends":[{"na');
    final store = FriendStore(file);
    expect((await store.load()).friends, isEmpty);
    await store.save(
      const FriendData(myHistory: [FriendPlay(title: 'New', atMs: 1)]),
    );
    expect(await store.unreadable.readAsString(), '{"friends":[{"na');
    expect((await store.load()).myHistory.single.title, 'New');
  });

  test('the store keeps friends, requests and histories', () async {
    final dir = await Directory.systemTemp.createTemp('friends');
    addTearDown(() => dir.delete(recursive: true));
    final id = await RoomIdentity.ephemeral();
    final store = FriendStore(File('${dir.path}/friends.json'));
    final data = FriendData(
      friends: [
        Friend(
          publicKey: id.publicKey,
          name: 'Marco',
          color: 4,
          addresses: const [RoomAddress('100.64.0.2', 47322)],
          canJoinWithoutAsking: true,
          history: const [FriendPlay(title: 'Undertow', atMs: 5, artist: 'L')],
        ),
      ],
      myHistory: const [FriendPlay(title: 'Mine', atMs: 9)],
      ended: const ['who was a friend'],
      blocked: const [
        BlockedPerson(
          id: 'them',
          name: 'Ada',
          color: 2,
          device: 'Pixel',
          atMs: 7,
        ),
      ],
    );
    await store.save(data);
    final back = await store.load();
    expect(back.friends.single.id, id.id);
    expect(
      back.friends.single.addresses.single,
      const RoomAddress('100.64.0.2', 47322),
    );
    expect(back.friends.single.canJoinWithoutAsking, isTrue);
    expect(back.friends.single.history.single.title, 'Undertow');
    expect(back.myHistory.single.title, 'Mine');
    expect(back.ended, ['who was a friend']);
    expect(back.blocked, data.blocked);
    expect(back.isBlocked('them'), isTrue);
  });

  test('two nodes prove their keys to each other', () async {
    final a = await RoomIdentity.ephemeral();
    final b = await RoomIdentity.ephemeral();
    final atA = <FriendLink>[];
    final atB = <FriendLink>[];
    final na = FriendNode(identity: a, onLink: atA.add);
    final nb = FriendNode(identity: b, onLink: atB.add);
    await na.start(port: 0);
    await nb.start(port: 0);
    addTearDown(na.stop);
    addTearDown(nb.stop);
    final link = await na.connect(RoomAddress('127.0.0.1', nb.port));
    expect(link, isNotNull);
    await _until(() => atB.isNotEmpty);
    expect(link!.peerId, b.id);
    expect(atB.single.peerId, a.id);
    expect(atB.single.peerNodePort, na.port);
    // Each side can talk to the other.
    final got = atB.single.messages.first;
    link.send('ping', {'x': 1});
    expect((await got).type, 'ping');
  });

  test('two devices become friends and see what the other plays', () async {
    SharedPreferences.setMockInitialValues(friendsOnPrefs);
    final prefs = await SharedPreferences.getInstance();
    final dir = await Directory.systemTemp.createTemp('friends_e2e');
    addTearDown(() => dir.delete(recursive: true));

    Future<(ProviderContainer, _FakePlayback, RoomIdentity)> device(
      String name,
      int color,
    ) async {
      final id = await RoomIdentity.ephemeral();
      final playback = _FakePlayback();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          playbackServiceProvider.overrideWithValue(playback),
          roomIdentityProvider.overrideWith((ref) async => id),
          roomSettingsControllerProvider.overrideWith(() => _Me(name, color)),
          currentServerIdProvider.overrideWithValue('srv'),
          ownServerIdProvider.overrideWithValue('srv'),
          friendsStoreFileProvider.overrideWith(
            (ref) async => File('${dir.path}/$name.json'),
          ),
        ],
      );
      c.listen(friendsControllerProvider, (_, _) {});
      final controller = c.read(friendsControllerProvider.notifier);
      addTearDown(() async {
        c.dispose();
        // The last save is still being written: the folder goes after it.
        await controller.flush();
      });
      return (c, playback, id);
    }

    final (alex, _, alexId) = await device('Alex', 0);
    final (sara, saraPlayer, saraId) = await device('Sara', 1);
    FriendsController ctl(ProviderContainer c) =>
        c.read(friendsControllerProvider.notifier);
    FriendsState st(ProviderContainer c) => c.read(friendsControllerProvider);

    await _until(() => ctl(alex).nodePort > 0 && ctl(sara).nodePort > 0);

    // With nobody to find, the network is searched only for a page in sight.
    expect(ctl(alex).searches, isFalse);
    final rest = ctl(alex).lookAround();
    expect(ctl(alex).searches, isTrue);
    rest();
    expect(ctl(alex).searches, isFalse);

    // Alex asks; Sara sees the request with Alex's key.
    final link = await ctl(
      alex,
    ).sendRequest(RoomAddress('127.0.0.1', ctl(sara).nodePort), name: 'Sara');
    expect(link?.peerId, saraId.id);
    await _until(() => st(sara).data.incoming.isNotEmpty, what: 'request');
    final req = st(sara).data.incoming.single;
    expect(req.id, alexId.id);
    expect(req.name, 'Alex');

    // Sara says yes: both count the other as a friend, and they are linked.
    await ctl(sara).accept(alexId.id);
    await _until(
      () =>
          st(alex).data.friend(saraId.id) != null &&
          st(alex).online.containsKey(saraId.id) &&
          st(sara).online.containsKey(alexId.id),
      what: 'friendship',
    );
    expect(st(alex).data.outgoing, isEmpty);
    expect(st(alex).online[saraId.id]!.name, 'Sara');
    expect(ctl(alex).searches, isTrue);

    // Sara plays something; Alex sees it (live) and, after she moves on,
    // in her history.
    saraPlayer.current.add(
      const PlayableTrack(
        track: MediaEntity(
          id: 't1',
          name: 'Undertow',
          type: MediaItemType.song,
          artist: 'Luca Brandi',
          album: 'Sale',
        ),
        mediaId: 'x',
        playSessionId: 's',
        playbackSource: 'Streaming',
      ),
    );
    await _until(
      () => st(alex).online[saraId.id]?.nowPlaying?.title == 'Undertow',
      what: 'now playing',
    );
    expect(st(alex).online[saraId.id]!.nowPlaying!.album, 'Sale');

    // A private session hides it.
    setPrivateSession(sara, true);
    await _until(
      () => st(alex).online[saraId.id]?.nowPlaying == null,
      what: 'private session',
    );

    setPrivateSession(sara, false);

    // On repeat, each lap is a listen; a seek back from the middle is not.
    FriendsController.listenAfter = Duration.zero;
    addTearDown(
      () => FriendsController.listenAfter = const Duration(seconds: 30),
    );
    saraPlayer.current.add(
      PlayableTrack(
        track: MediaEntity(
          id: 't2',
          name: 'Tides',
          type: MediaItemType.song,
          durationTicks: const Duration(minutes: 4).inMicroseconds * 10,
        ),
        mediaId: 'y',
        playSessionId: 's2',
        playbackSource: 'Streaming',
      ),
    );
    int tides() =>
        st(sara).data.myHistory.where((p) => p.title == 'Tides').length;
    for (final at in [1, 100, 2, 239, 0, 120, 238, 1, 2]) {
      saraPlayer.positions.add(Duration(seconds: at));
    }
    await _until(() => tides() == 2, what: 'two laps');

    // The next file's start can come before the word that it is the next.
    saraPlayer.positions
      ..add(const Duration(seconds: 239))
      ..add(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(tides(), 2);
    saraPlayer.current.add(null);
    await _until(() => tides() == 3, what: 'the last lap');

    // Removing the friendship removes it on both sides.
    ctl(alex).remove(saraId.id);
    await _until(
      () => st(sara).data.friend(alexId.id) == null,
      what: 'unfriend',
    );
    expect(st(alex).data.friends, isEmpty);
    expect(ctl(alex).searches, isFalse);
  });

  group('request limits', () {
    FriendRequest req(int seed, String host) => FriendRequest(
      publicKey: Uint8List.fromList([for (var i = 0; i < 32; i++) seed]),
      name: 'P$seed',
      color: 0,
      device: '',
      atMs: 0,
      address: RoomAddress(host),
    );

    test('at most three from one address, twenty in all', () {
      var list = <FriendRequest>[];
      for (var i = 0; i < 3; i++) {
        list = admitFriendRequest(list, req(i, '10.0.0.1'))!;
      }
      expect(admitFriendRequest(list, req(9, '10.0.0.1')), isNull);
      // The same key asking again replaces its request, even at the limit.
      expect(admitFriendRequest(list, req(1, '10.0.0.1'))!.length, 3);
      for (var i = 0; i < 17; i++) {
        list = admitFriendRequest(list, req(100 + i, '10.0.1.$i'))!;
      }
      expect(list.length, friendMaxIncoming);
      expect(admitFriendRequest(list, req(200, '10.0.2.1')), isNull);
    });

    test('a flood from one device keeps three requests', () async {
      SharedPreferences.setMockInitialValues(friendsOnPrefs);
      final prefs = await SharedPreferences.getInstance();
      final dir = await Directory.systemTemp.createTemp('friends_flood');
      addTearDown(() => dir.delete(recursive: true));
      final id = await RoomIdentity.ephemeral();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          playbackServiceProvider.overrideWithValue(_FakePlayback()),
          roomIdentityProvider.overrideWith((ref) async => id),
          roomSettingsControllerProvider.overrideWith(() => _Me('Sara', 1)),
          currentServerIdProvider.overrideWithValue('srv'),
          ownServerIdProvider.overrideWithValue('srv'),
          friendsStoreFileProvider.overrideWith(
            (ref) async => File('${dir.path}/sara.json'),
          ),
        ],
      );
      c.listen(friendsControllerProvider, (_, _) {});
      final sara = c.read(friendsControllerProvider.notifier);
      addTearDown(() async {
        c.dispose();
        await sara.flush();
      });
      await _until(() => sara.nodePort > 0);

      // Eight devices with fresh keys, all on one address.
      for (var i = 0; i < 8; i++) {
        final node = FriendNode(
          identity: await RoomIdentity.ephemeral(),
          onLink: (_) {},
        );
        await node.start(port: 0);
        addTearDown(node.stop);
        final link = await node.connect(
          RoomAddress('127.0.0.1', sara.nodePort),
        );
        link!.send('friendReq', {'n': 'Spam $i'});
      }
      await _until(
        () => c.read(friendsControllerProvider).data.incoming.length >= 3,
        what: 'requests',
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(
        c.read(friendsControllerProvider).data.incoming.length,
        friendMaxIncomingPerHost,
      );
    });
  });
}
