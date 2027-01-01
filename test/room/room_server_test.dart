import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/room/room_audio.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_server.dart';
import 'package:flutter_test/flutter_test.dart';

class _Delegate implements RoomHostDelegate {
  _Delegate(this.audioPath);
  final String audioPath;

  final requests = StreamController<RoomJoinRequest>.broadcast();
  final decisions = <String, Completer<RoomAdmission>>{};
  final intents = <(String, RoomIntent)>[];
  var membersChanged = 0;

  @override
  Future<RoomAdmission> admit(RoomJoinRequest request) {
    final c = Completer<RoomAdmission>();
    decisions[request.id] = c;
    requests.add(request);
    return c.future;
  }

  @override
  void onIntent(String memberId, RoomIntent intent) =>
      intents.add((memberId, intent));

  @override
  Future<Object?> onRequest(
    String memberId,
    String op,
    Map<String, dynamic> args,
  ) async => op == 'echo' ? args['x'] : throw StateError('no');

  final audioOpened = <String>[];
  final artAsked = <String>[];

  @override
  Future<RoomAudio?> openAudio(String itemId) async {
    audioOpened.add(itemId);
    return itemId == 'track1' ? FileRoomAudio(audioPath) : null;
  }

  @override
  Future<Uint8List?> artwork(String itemId, String? albumId) async {
    artAsked.add(itemId);
    return null;
  }

  @override
  void onMembersChanged() => membersChanged++;
}

/// The network between two devices. While it is [cut] nothing goes through
/// it, and nobody is told.
class _Net {
  _Net(this._door, int to) {
    _door.listen((guest) async {
      final host = await Socket.connect('127.0.0.1', to);
      _ways
        ..add(guest.listen(host.add, onError: (_) {}, onDone: host.destroy))
        ..add(host.listen(guest.add, onError: (_) {}, onDone: guest.destroy));
    });
  }
  final ServerSocket _door;
  final _ways = <StreamSubscription<Uint8List>>[];
  int get port => _door.port;

  set cut(bool on) {
    for (final way in _ways) {
      on ? way.pause() : way.resume();
    }
  }
}

void main() {
  late Directory dir;
  late File audio;
  late RoomIdentity hostId;
  late RoomIdentity guestId;
  late _Delegate delegate;
  late RoomServer server;

  const profile = RoomProfile(name: 'Marco', color: 2, device: 'Mac');

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('room_test');
    audio = File('${dir.path}/a.flac')
      ..writeAsBytesSync(List<int>.generate(1000, (i) => i % 251));
    hostId = await RoomIdentity.ephemeral();
    guestId = await RoomIdentity.ephemeral();
    delegate = _Delegate(audio.path);
  });

  tearDown(() async {
    await server.close();
    await dir.delete(recursive: true);
  });

  Future<RoomServer> open({RoomVisibility vis = RoomVisibility.visible}) async {
    server = RoomServer(
      identity: hostId,
      delegate: delegate,
      host: RoomMember(
        id: hostId.id,
        name: 'Alex',
        color: 0,
        device: 'PC',
        isHost: true,
      ),
      name: 'Serata',
      code: 'K7Q2M9',
      visibility: vis,
    );
    await server.start(port: 0);
    return server;
  }

  RoomAddress at() => RoomAddress('127.0.0.1', server.port);

  test('a guest asks, the host lets it in, and it hears the file', () async {
    await open();
    var pending = false;
    final joining = RoomClient.join(
      at(),
      identity: guestId,
      profile: profile,
      onPending: () => pending = true,
    );
    final request = await delegate.requests.stream.first;
    expect(request.id, guestId.id);
    expect(request.name, 'Marco');
    expect(request.fingerprint, roomFingerprint(guestId.publicKey));
    delegate.decisions[request.id]!.complete(
      const RoomAdmit(RoomPermissions.canAdd),
    );

    final outcome = await joining;
    expect(pending, isTrue);
    final client = (outcome as RoomJoined).client;
    expect(client.memberId, guestId.id);
    expect(client.state.members.map((m) => m.name), ['Alex', 'Marco']);
    expect(
      client.state.member(guestId.id)!.permissions,
      RoomPermissions.canAdd,
    );

    // A byte range, as mpv asks for one when it seeks.
    final http = HttpClient();
    const track = RoomTrack(key: 'e1', itemId: 'track1', title: 't');
    server.setRoom(queue: const [track]);
    final req = await http.getUrl(client.streamUrl(track));
    req.headers.set(HttpHeaders.rangeHeader, 'bytes=10-19');
    final res = await req.close();
    expect(res.statusCode, HttpStatus.partialContent);
    expect(
      res.headers.value(HttpHeaders.contentRangeHeader),
      'bytes 10-19/1000',
    );
    final bytes = await res.fold<List<int>>([], (a, b) => a..addAll(b));
    expect(bytes, List<int>.generate(10, (i) => (i + 10) % 251));

    // Without a member's token there is nothing to hear.
    final bad = await http.getUrl(
      Uri.parse('http://127.0.0.1:${server.port}/stream/nope/e1/track1'),
    );
    expect((await bad.close()).statusCode, HttpStatus.forbidden);
    http.close(force: true);

    await client.leave();
  });

  test('/stream and /art serve only what the room shows', () async {
    await open();
    final joining = RoomClient.join(at(), identity: guestId, profile: profile);
    final request = await delegate.requests.stream.first;
    delegate.decisions[request.id]!.complete(
      const RoomAdmit(RoomPermissions.listenOnly),
    );
    final client = ((await joining) as RoomJoined).client;
    final http = HttpClient();
    Future<int> status(Uri uri) async {
      final res = await (await http.getUrl(uri)).close();
      await res.drain<void>();
      return res.statusCode;
    }

    // A member's token alone opens nothing: not a track, not a cover.
    const loose = RoomTrack(key: 'e1', itemId: 'track1', title: 't');
    expect(await status(client.streamUrl(loose)), HttpStatus.forbidden);
    expect(await status(client.artUrl('al1')), HttpStatus.forbidden);
    expect(delegate.audioOpened, isEmpty);

    // Queued: its file and its album's cover.
    server.setRoom(
      queue: const [
        RoomTrack(key: 'e1', itemId: 'track1', title: 't', albumId: 'al1'),
      ],
    );
    expect(await status(client.streamUrl(loose)), HttpStatus.ok);
    expect(delegate.artAsked, isEmpty);
    expect(await status(client.artUrl('al1')), HttpStatus.notFound);
    expect(delegate.artAsked, ['al1']);

    // Shown in the library (not queued): streamable too.
    const shown = RoomTrack(key: 'e2', itemId: 'track2', title: 't');
    expect(await status(client.streamUrl(shown)), HttpStatus.forbidden);
    server.exposeAudio(['track2']);
    expect(await status(client.streamUrl(shown)), HttpStatus.notFound);
    expect(delegate.audioOpened, ['track1', 'track2']);

    // Out of the queue, a track stays streamable (a guest may still be
    // reading it); nothing else was ever allowed.
    server.setRoom(queue: const []);
    expect(await status(client.streamUrl(loose)), HttpStatus.ok);
    const other = RoomTrack(key: 'e3', itemId: 'track3', title: 't');
    expect(await status(client.streamUrl(other)), HttpStatus.forbidden);
    http.close(force: true);
    await client.leave();
  });

  test('intents the guest may not send never reach the host', () async {
    await open();
    final joining = RoomClient.join(at(), identity: guestId, profile: profile);
    final request = await delegate.requests.stream.first;
    delegate.decisions[request.id]!.complete(
      const RoomAdmit(RoomPermissions.canAdd),
    );
    final client = ((await joining) as RoomJoined).client;

    client.send(const RoomPause());
    client.send(const RoomAdd(['x']));
    expect(await client.request('echo', {'x': 7}), 7);
    expect(delegate.intents.map((e) => e.$2.runtimeType), [RoomAdd]);

    server.setPermissions(client.memberId, RoomPermissions.all);
    final updated = await client.states.firstWhere(
      (s) => s.member(client.memberId)!.permissions == RoomPermissions.all,
    );
    expect(updated.member(client.memberId)!.permissions.control, isTrue);
    client.send(const RoomPause());
    await client.request('echo', {'x': 1});
    expect(delegate.intents.last.$2, isA<RoomPause>());
    await client.leave();
  });

  test('a locked room wants its code', () async {
    await open(vis: RoomVisibility.codeOnly);
    final wrong = await RoomClient.join(
      at(),
      identity: guestId,
      profile: profile,
      code: 'AAAAAA',
    );
    expect((wrong as RoomRefused).reason, RoomRejection.code);

    final joining = RoomClient.join(
      at(),
      identity: guestId,
      profile: profile,
      code: 'k7q-2m9',
    );
    final request = await delegate.requests.stream.first;
    delegate.decisions[request.id]!.complete(
      const RoomAdmit(RoomPermissions.listenOnly),
    );
    expect(await joining, isA<RoomJoined>());
  });

  test(
    'declining turns the guest away; a reconnect is not asked twice',
    () async {
      await open();
      final first = RoomClient.join(at(), identity: guestId, profile: profile);
      var r = await delegate.requests.stream.first;
      delegate.decisions[r.id]!.complete(
        const RoomTurnAway(RoomRejection.declined),
      );
      expect(((await first) as RoomRefused).reason, RoomRejection.declined);

      final second = RoomClient.join(at(), identity: guestId, profile: profile);
      r = await delegate.requests.stream.first;
      delegate.decisions[r.id]!.complete(
        const RoomAdmit(RoomPermissions.canAdd),
      );
      final client = ((await second) as RoomJoined).client;
      await client.leave();

      // Back again: let in with the same permissions, without a request.
      var asked = false;
      final sub = delegate.requests.stream.listen((_) => asked = true);
      final again = await RoomClient.join(
        at(),
        identity: guestId,
        profile: profile,
      );
      expect(asked, isFalse);
      expect(
        (again as RoomJoined).client.state.member(guestId.id)!.permissions,
        RoomPermissions.canAdd,
      );
      await sub.cancel();
      await again.client.leave();
    },
  );

  test('the guest learns the host clock and hears the room end', () async {
    await open();
    final joining = RoomClient.join(at(), identity: guestId, profile: profile);
    final r = await delegate.requests.stream.first;
    delegate.decisions[r.id]!.complete(
      const RoomAdmit(RoomPermissions.listenOnly),
    );
    final client = ((await joining) as RoomJoined).client;

    // The first ping goes out on join.
    for (var i = 0; i < 50 && client.hostNowMs == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final hostNow = client.hostNowMs!;
    expect((hostNow - server.nowMs).abs(), lessThan(50));

    server.publishClock(
      RoomClock(
        current: 'e1',
        positionMs: 5000,
        hostMs: server.nowMs,
        playing: true,
      ),
    );
    final clock = await client.clocks.first;
    expect(clock.current, 'e1');

    await server.close();
    expect(await client.ended, RoomRejection.ended);
  });

  test('guests hear who is aligned, not how far off everyone is', () async {
    await open();
    Future<RoomClient> join(RoomIdentity who) async {
      final joining = RoomClient.join(at(), identity: who, profile: profile);
      final r = await delegate.requests.stream.first;
      delegate.decisions[r.id]!.complete(
        const RoomAdmit(RoomPermissions.listenOnly),
      );
      return ((await joining) as RoomJoined).client;
    }

    final one = await join(guestId);
    final two = await join(await RoomIdentity.ephemeral());
    // What the two arrivals sent.
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final heard = <RoomState>[];
    final sub = two.states.listen(heard.add);
    // However often it changes its mind, the room is sent once.
    for (var i = 0; i < 20; i++) {
      one.reportSync(
        i.isEven ? RoomSyncState.aligning : RoomSyncState.inSync,
        i,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    expect(heard, hasLength(1));
    expect(heard.single.member(guestId.id)!.sync, RoomSyncState.inSync);

    one.reportSync(RoomSyncState.inSync, 40);
    await Future<void>.delayed(const Duration(milliseconds: 1300));
    expect(heard, hasLength(1));
    expect(
      server.state.member(guestId.id)!.offsetMs,
      40,
      reason: 'the host has it',
    );
    await sub.cancel();
    await one.leave();
    await two.leave();
  });

  Future<RoomJoinOutcome> letIn(RoomAddress address) async {
    final joining = RoomClient.join(
      address,
      identity: guestId,
      profile: profile,
    );
    final request = await delegate.requests.stream.first;
    delegate.decisions[request.id]!.complete(
      const RoomAdmit(RoomPermissions.listenOnly),
    );
    return joining;
  }

  test('a host that vanished is noticed, unless it is only paused', () async {
    RoomClient.pingEvery = const Duration(milliseconds: 50);
    addTearDown(() => RoomClient.pingEvery = const Duration(seconds: 2));
    await open();
    final door = await ServerSocket.bind('127.0.0.1', 0);
    addTearDown(door.close);
    final net = _Net(door, server.port);
    final client =
        ((await letIn(RoomAddress('127.0.0.1', net.port))) as RoomJoined)
            .client;
    var ended = false;
    unawaited(client.ended.then((_) => ended = true));
    Future<void> pause() =>
        Future<void>.delayed(const Duration(milliseconds: 600));

    server.publishClock(const RoomClock(playing: true));
    await pause();
    expect(ended, isFalse, reason: 'it answers');

    server.publishClock(const RoomClock());
    await pause();
    net.cut = true;
    await pause();
    expect(ended, isFalse, reason: 'its device may be asleep');

    net.cut = false;
    server.publishClock(const RoomClock(playing: true));
    await pause();
    expect(ended, isFalse, reason: 'it is back');

    net.cut = true;
    expect(await client.ended.timeout(const Duration(seconds: 2)), isNull);
  });

  test('a room with a very long queue can be entered', () async {
    await open();
    server.setRoom(
      queue: [
        for (var i = 0; i < 20000; i++)
          RoomTrack(
            key: 'a1b2c3d4e5f6',
            itemId: '0123456789abcdef0123456789abc$i',
            title: 'Undertow $i',
            artist: 'Neon Harbour',
            album: 'Il lungo inverno',
            albumId: '0123456789abcdef0123456789abcdef',
            artistId: 'fedcba9876543210fedcba9876543210',
            durationMs: 214000,
          ),
      ],
    );
    expect(
      encodeRoomFrame('state', server.state.toJson()).length,
      greaterThan(roomMaxFrameLength),
    );
    final client = ((await letIn(at())) as RoomJoined).client;
    expect(client.state.queue, hasLength(20000));
    server.setRoom(name: 'Festa');
    await client.states.firstWhere((s) => s.name == 'Festa');
    await client.leave();
  });

  test('a room cannot send who looks for it to another address', () async {
    final asked = <String>[];
    final fake = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(() => fake.close(force: true));
    fake.listen((req) {
      asked.add(req.uri.path);
      req.response
        ..statusCode = HttpStatus.found
        ..headers.set('Location', 'http://127.0.0.1:${fake.port}/elsewhere');
      unawaited(req.response.close());
    });
    expect(await RoomInfo.fetch(RoomAddress('127.0.0.1', fake.port)), isNull);
    expect(asked, ['/info']);
  });
}
