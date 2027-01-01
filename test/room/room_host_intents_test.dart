import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_discovery.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/queued_servers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';

/// What a guest's requests do to the host.
///
/// Intents run one at a time: each reads the queue's indices, awaits mpv and
/// changes them, so two at once would move or remove the wrong entries. An
/// add is cut to its limit, and its ids are looked up a few at a time.

class _Player implements Player {
  @override
  PlayerState get state => const PlayerState();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Playback implements PlaybackService {
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());
  @override
  final Player player = _Player();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<void> get seekCompletedStream => const Stream.empty();
  @override
  Duration position = Duration.zero;
  final normalSpeed = <bool>[];
  @override
  Future<void> holdNormalSpeed(bool on) async => normalSpeed.add(on);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

PlayableTrack _playable(MediaEntity e) => PlayableTrack(
  track: e,
  mediaId: 'http://plex/${e.id}',
  playSessionId: 's-${e.id}',
  playbackSource: 'Streaming',
);

/// Records how many queue edits run at once.
class _Controller extends PlayerController {
  _Controller(this.playback);
  final _Playback playback;
  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  var active = 0;
  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  var maxActive = 0;
  final added = <List<String>>[];

  @override
  Stream<PlaybackSnapshot> build() => const Stream.empty();

  @override
  Future<void> addAllToQueue(
    List<MediaEntity> tracks, {
    bool own = false,
  }) async {
    active++;
    maxActive = math.max(maxActive, active);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    added.add([for (final t in tracks) t.id]);
    playback.queue.add([
      ...playback.queue.value,
      for (final t in tracks) _playable(t),
    ]);
    active--;
  }
}

class _Library extends NullMusicService {
  var lookups = 0;
  var active = 0;
  var maxActive = 0;
  var streams = '';

  @override
  Future<String> getStreamUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
    String? playSessionId,
    String? streamKey,
  }) async => '$streams/$itemId?token=secret';

  @override
  Future<MediaEntity?> getItem(String id) async {
    lookups++;
    active++;
    maxActive = math.max(maxActive, active);
    await Future<void>.delayed(const Duration(milliseconds: 2));
    active--;
    return MediaEntity(id: id, name: 'Song $id', type: MediaItemType.song);
  }
}

class _Settings extends RoomSettingsController {
  @override
  RoomSettings build() => const RoomSettings(
    displayName: 'Filip',
    askBeforeJoin: false,
    defaultPermissions: RoomPermissions.all,
  );

  void share(bool v) => state = state.copyWith(shareLibrary: v);
}

extension on RoomState {
  RoomPermissions me(String id) =>
      members.firstWhere((m) => m.id == id).permissions;
}

/// As the real one: it ends at a change, not when it is let go.
class _Network extends DeviceNetwork {
  final changes = StreamController<void>.broadcast();
  @override
  Stream<void> get connections async* {
    await for (final _ in changes.stream) {
      yield null;
    }
  }
}

void main() {
  late ProviderContainer container;
  late _Playback playback;
  late _Controller controller;
  late _Library library;
  late RoomClient client;
  late _Network network;
  var own = 'plex-1';

  setUp(() async {
    final hostId = await RoomIdentity.ephemeral();
    final guestId = await RoomIdentity.ephemeral();
    own = 'plex-1';
    network = _Network();
    playback = _Playback();
    playback.queue.add([
      _playable(
        const MediaEntity(id: 'p', name: 'p', type: MediaItemType.song),
      ),
    ]);
    controller = _Controller(playback);
    library = _Library();
    container = ProviderContainer(
      overrides: [
        playbackServiceProvider.overrideWithValue(playback),
        playerControllerProvider.overrideWith(() => controller),
        roomIdentityProvider.overrideWith((ref) async => hostId),
        roomSettingsControllerProvider.overrideWith(_Settings.new),
        friendsControllerProvider.overrideWith(FakeFriends.new),
        ownMusicServiceProvider.overrideWith((_) => library),
        ownServerIdProvider.overrideWith((_) => own),
        deviceNetworkProvider.overrideWithValue(network),
      ],
    );
    await container.read(roomHostProvider.notifier).start(name: 'Serata');
    final port = container.read(roomHostProvider)!.port;
    final outcome = await RoomClient.join(
      RoomAddress('127.0.0.1', port),
      identity: guestId,
      profile: const RoomProfile(name: 'Marco', color: 1, device: 'Mac'),
    );
    client = (outcome as RoomJoined).client;
  });

  tearDown(() async {
    await client.leave();
    await container.read(roomHostProvider.notifier).end();
    container.dispose();
  });

  Future<void> until(bool Function() ok) async {
    for (var i = 0; i < 400; i++) {
      if (ok()) return;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('timed out');
  }

  test('a listen-only guest of a private library asks for nothing', () async {
    final host = container.read(roomHostProvider.notifier);
    Future<bool> refused(String op, Map<String, Object> args) async {
      try {
        await client.request(op, args);
        return false;
      } on RoomRequestFailed {
        return true;
      }
    }

    (container.read(roomSettingsControllerProvider.notifier) as _Settings)
        .share(false);
    host.setPermissions(client.memberId, RoomPermissions.listenOnly);
    await until(() => !client.state.me(client.memberId).add);
    expect(await refused('search', {'q': 'x'}), isTrue);
    expect(await refused('album', {'id': 'a'}), isTrue);
    expect(await refused('lyrics', {'id': 'hidden'}), isTrue);
    // The words of what is playing are theirs to see.
    expect(await refused('lyrics', {'id': 'p'}), isFalse);

    host.setPermissions(client.memberId, RoomPermissions.canAdd);
    await until(() => client.state.me(client.memberId).add);
    expect(await refused('search', {'q': 'x'}), isFalse);
  });

  test('the host plays at the normal speed while the room is open', () async {
    expect(playback.normalSpeed, [true]);
    await container.read(roomHostProvider.notifier).end();
    expect(playback.normalSpeed, [true, false]);
  });

  test('the invite follows the network', () async {
    final host = container.read(roomHostProvider.notifier);
    await host.end();
    var addresses = ['192.168.1.4'];
    RoomHost.readAddresses = () async => addresses;
    addTearDown(() => RoomHost.readAddresses = roomHostAddresses);
    await host.start(name: 'Serata');
    String link() => container.read(roomHostProvider)!.inviteLink;
    await until(() => link().contains('192.168.1.4'));
    addresses = ['10.0.0.7'];
    network.changes.add(null);
    await until(() => link().contains('10.0.0.7'));
    expect(link(), isNot(contains('192.168.1.4')));
    // Closing waits for no other change of the network.
    await host.end().timeout(const Duration(seconds: 2));
  });

  test('guests are told which copy of a track plays', () async {
    final song = playback.queue.value.single;
    playback.queue.add([song, song]);
    playback.current.add(song);
    final keys = RoomHost.entryKeys(playback.queue.value);
    playback.snapshot.add(const PlaybackSnapshot());
    await until(() => client.clock.current == keys.first);
    playback.snapshot.add(const PlaybackSnapshot(queueIndex: 1));
    await until(() => client.clock.current == keys.last);
  });

  test(
    'a track queued before a switch of server is sent from its own',
    () async {
      final upstream = await HttpServer.bind('127.0.0.1', 0);
      addTearDown(() => upstream.close(force: true));
      final asked = <Uri>[];
      upstream.listen((r) {
        asked.add(r.uri);
        r.response
          ..add([1, 2, 3])
          ..close();
      });
      library.streams = 'http://127.0.0.1:${upstream.port}/plex';
      playback.queue.add([
        _playable(
          const MediaEntity(id: 'q', name: 'q', type: MediaItemType.song),
        ).copyWith(serverId: 'plex-1'),
      ]);
      await until(() => client.state.queue.singleOrNull?.itemId == 'q');
      container.read(queuedServersProvider);
      own = 'jellyfin-2';
      library = _Library()
        ..streams = 'http://127.0.0.1:${upstream.port}/jellyfin';
      container
        ..invalidate(ownServerIdProvider)
        ..invalidate(ownMusicServiceProvider);
      await container.pump();

      final url = client.streamUrl(client.state.queue.single);
      expect('$url', isNot(contains('secret')), reason: 'no token leaves here');
      final http = HttpClient();
      addTearDown(() => http.close(force: true));
      final response = await (await http.getUrl(url)).close();
      expect(await response.expand((b) => b).toList(), [1, 2, 3]);
      expect(asked.single.path, '/plex/q');
    },
  );

  test('intents run one at a time, in the order they came', () async {
    client.send(const RoomAdd(['a', 'b']));
    client.send(const RoomAdd(['c']));
    client.send(const RoomAdd(['d', 'e']));
    await until(() => controller.added.length == 3);
    expect(controller.maxActive, 1);
    expect(controller.added, [
      ['a', 'b'],
      ['c'],
      ['d', 'e'],
    ]);
    expect(playback.queue.value.map((t) => t.itemId), [
      'p',
      'a',
      'b',
      'c',
      'd',
      'e',
    ]);
    // Who added what is kept, and only for what is queued.
    final addedBy = container.read(roomHostProvider)!.addedBy;
    expect(addedBy, hasLength(5));
    expect(addedBy.values.toSet(), {client.memberId});
  });

  test('an add is cut to its limit and looked up a few at a time', () async {
    client.send(RoomAdd([for (var i = 0; i < 500; i++) 't$i']));
    await until(() => controller.added.length == 1);
    expect(controller.added.single, hasLength(RoomHost.maxAddIds));
    expect(library.lookups, RoomHost.maxAddIds);
    expect(library.maxActive, inInclusiveRange(2, 4));
  });

  test('an id that is an address is never looked up', () async {
    client.send(const RoomAdd(['../../System/Info', 'a?b=c', 'fine']));
    await until(() => controller.added.length == 1);
    expect(controller.added.single, ['fine']);
    expect(library.lookups, 1);
  });

  test('adds are within the rate of any other request', () async {
    for (var i = 0; i < 200; i++) {
      client.send(RoomAdd(['t$i']));
    }
    await until(() => controller.added.length >= 60);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(controller.added.length, lessThan(120));
  });

  test('the entry keys of a queue are worked out once', () {
    final queue = playback.queue.value;
    expect(
      identical(RoomHost.entryKeys(queue), RoomHost.entryKeys(queue)),
      isTrue,
    );
    final twice = [...queue, ...queue];
    expect(RoomHost.entryKeys(twice), hasLength(2));
    expect(RoomHost.entryKeys(twice).toSet(), hasLength(2));
  });

  group('opening', () {
    late ProviderContainer other;
    late List<ServerSocket> bound;

    setUp(() async {
      final id = await RoomIdentity.ephemeral();
      bound = [];
      other = ProviderContainer(
        overrides: [
          playbackServiceProvider.overrideWithValue(_Playback()),
          roomIdentityProvider.overrideWith((ref) async => id),
          roomSettingsControllerProvider.overrideWith(_Settings.new),
          friendsControllerProvider.overrideWith(FakeFriends.new),
          ownMusicServiceProvider.overrideWithValue(_Library()),
          ownServerIdProvider.overrideWithValue('plex-1'),
        ],
      );
      addTearDown(other.dispose);
    });

    /// Runs [body] with every server it binds noted in [bound].
    Future<void> counting(Future<void> Function() body) {
      final root = Zone.current;
      return IOOverrides.runZoned(
        body,
        serverSocketBind:
            (
              address,
              port, {
              backlog = 0,
              v6Only = false,
              shared = false,
            }) async {
              final s = await root.run(
                () => ServerSocket.bind(
                  address,
                  port,
                  backlog: backlog,
                  v6Only: v6Only,
                  shared: shared,
                ),
              );
              bound.add(s);
              return s;
            },
      );
    }

    Future<bool> answers(int port) async {
      try {
        (await Socket.connect('127.0.0.1', port)).destroy();
        return true;
      } on SocketException {
        return false;
      }
    }

    test('two quick starts open one room', () async {
      final host = other.read(roomHostProvider.notifier);
      await counting(
        () => Future.wait([host.start(name: 'A'), host.start(name: 'B')]),
      );
      expect(bound, hasLength(1));
      expect(other.read(roomHostProvider)!.name, 'A');
      final port = other.read(roomHostProvider)!.port;
      expect(await answers(port), isTrue);
      await host.end();
      expect(await answers(port), isFalse);
    });

    test('a room closed while it opens stays closed', () async {
      final host = other.read(roomHostProvider.notifier);
      await counting(() async {
        final opening = host.start(name: 'A');
        await host.end();
        await opening;
      });
      expect(other.read(roomHostProvider), isNull);
      // It can be opened again.
      await host.start(name: 'B');
      expect(other.read(roomHostProvider)!.name, 'B');
      await host.end();
    });
  });

  group('at the door', () {
    late ProviderContainer own;
    late RoomIdentity guest;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final id = await RoomIdentity.ephemeral();
      guest = await RoomIdentity.ephemeral();
      own = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          playbackServiceProvider.overrideWithValue(_Playback()),
          playerControllerProvider.overrideWith(() => _Controller(playback)),
          roomIdentityProvider.overrideWith((ref) async => id),
          friendsControllerProvider.overrideWith(FakeFriends.new),
          ownMusicServiceProvider.overrideWith((_) => library),
          ownServerIdProvider.overrideWith((_) => 'plex-1'),
        ],
      );
    });
    tearDown(() async {
      await own.read(roomHostProvider.notifier).end();
      own.dispose();
    });

    test('a room starts as the last was left', () async {
      final host = own.read(roomHostProvider.notifier);
      await host.start(name: 'A');
      final was = own.read(roomHostProvider)!;
      final other = was.visibility == RoomVisibility.visible
          ? RoomVisibility.codeOnly
          : RoomVisibility.visible;
      host
        ..setVisibility(other)
        ..setAskBeforeJoin(!was.askBeforeJoin)
        ..setRememberedComeIn(!was.rememberedComeIn)
        ..setJoinPermissions(RoomPermissions.all);
      await host.end();
      await host.start(name: 'B');
      final now = own.read(roomHostProvider)!;
      expect(now.visibility, other);
      expect(now.askBeforeJoin, !was.askBeforeJoin);
      expect(now.rememberedComeIn, !was.rememberedComeIn);
      expect(now.joinPermissions, RoomPermissions.all);
    });

    test('who was turned away cannot ask again at once', () async {
      final host = own.read(roomHostProvider.notifier);
      await host.start(name: 'A');
      host
        ..setVisibility(RoomVisibility.visible)
        ..setAskBeforeJoin(true);
      Future<RoomJoinOutcome> knock() => RoomClient.join(
        RoomAddress('127.0.0.1', own.read(roomHostProvider)!.port),
        identity: guest,
        profile: const RoomProfile(name: 'Marco', color: 1, device: 'Mac'),
      );
      var asked = 0;
      own.listen(roomHostProvider, (was, now) {
        if ((now?.requests.length ?? 0) > (was?.requests.length ?? 0)) asked++;
      });
      final first = knock();
      await until(() => own.read(roomHostProvider)!.requests.isNotEmpty);
      host.decide(own.read(roomHostProvider)!.requests.single.id, admit: false);
      expect(((await first) as RoomRefused).reason, RoomRejection.declined);
      final again = await knock().timeout(const Duration(seconds: 5));
      expect((again as RoomRefused).reason, RoomRejection.declined);
      expect(asked, 1);
      // Nor with another key.
      guest = await RoomIdentity.ephemeral();
      final other = await knock().timeout(const Duration(seconds: 5));
      expect((other as RoomRefused).reason, RoomRejection.declined);
      expect(asked, 1);
    });

    test('who is sent away has no yes left', () async {
      final host = own.read(roomHostProvider.notifier);
      await host.start(name: 'A');
      await host.kick(guest.id);
      final friends = own.read(friendsControllerProvider.notifier);
      expect((friends as FakeFriends).calls, ['forget ${guest.id}']);
    });
  });
}
