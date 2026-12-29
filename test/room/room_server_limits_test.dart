// The room server and the friends node against strangers: sockets held in
// the handshake, join requests nobody answers, failed attempts piling up —
// and a host with no IPv6.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha1;
import 'package:flumael/infrastructure/friends/friend_node.dart';
import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/room/bind_any.dart';
import 'package:flumael/infrastructure/room/room_audio.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_server.dart';
import 'package:flumael/infrastructure/room/secure_channel.dart';
import 'package:flumael/infrastructure/room/whole_messages.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_test/flutter_test.dart';

class _Delegate implements RoomHostDelegate {
  final requests = <RoomJoinRequest>[];

  @override
  Future<RoomAdmission> admit(RoomJoinRequest request) {
    requests.add(request);
    return Completer<RoomAdmission>().future; // the host never answers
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

/// The first frame the server sends, and the socket.
Future<(WebSocket, Map<String, dynamic>)> _raw(int port) async {
  final ws = await WebSocket.connect('ws://127.0.0.1:$port/ws');
  final first = Completer<Map<String, dynamic>>();
  ws.listen((raw) {
    if (!first.isCompleted) {
      first.complete(jsonDecode(raw as String) as Map<String, dynamic>);
    }
  }, onError: (_) {});
  return (ws, await first.future.timeout(const Duration(seconds: 5)));
}

String _typeOf(Map<String, dynamic> frame) => frame['t'] as String;

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// A frame that says its message goes on, with [length] bytes of it.
Uint8List _fragment(int length, {required bool first, required bool masked}) {
  final head = ByteData(masked ? 14 : 10)
    ..setUint8(0, first ? 0x01 : 0x00)
    ..setUint8(1, (masked ? 0x80 : 0) | 127)
    ..setUint64(2, length);
  // Masked with zeros: the text stays as it is.
  return Uint8List(head.lengthInBytes + length)
    ..fillRange(head.lengthInBytes, head.lengthInBytes + length, 0x78)
    ..setAll(0, head.buffer.asUint8List());
}

/// Sends the server at [port] a message that never ends. How many bytes of it
/// went out before the server hung up; past [limit], more than it may take.
Future<int> _endless(int port, String path, {required int limit}) async {
  final socket = await Socket.connect('127.0.0.1', port);
  var open = true;
  socket.listen(
    (_) {},
    onDone: () => open = false,
    onError: (_) => open = false,
  );
  unawaited(socket.done.then((_) {}, onError: (_) => open = false));
  socket.write(
    'GET $path HTTP/1.1\r\nHost: x\r\nConnection: Upgrade\r\n'
    'Upgrade: websocket\r\nSec-WebSocket-Version: 13\r\n'
    'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n\r\n',
  );
  await Future<void>.delayed(const Duration(milliseconds: 100));
  const piece = 64 * 1024;
  var sent = 0;
  while (open && sent <= limit * 2) {
    socket.add(_fragment(piece, first: sent == 0, masked: true));
    sent += piece;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  socket.destroy();
  return sent;
}

void main() {
  late RoomIdentity hostId;
  late _Delegate delegate;
  RoomServer? server;

  setUp(() async {
    hostId = await RoomIdentity.ephemeral();
    delegate = _Delegate();
  });
  tearDown(() async => server?.close());

  Future<RoomServer> open({
    Duration admitTimeout = const Duration(minutes: 3),
    Duration helloTimeout = const Duration(seconds: 15),
  }) async {
    final s = RoomServer(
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
      admitTimeout: admitTimeout,
      helloTimeout: helloTimeout,
    );
    await s.start(port: 0);
    return server = s;
  }

  test('sockets in the handshake are capped per address', () async {
    final s = await open();
    final held = <WebSocket>[];
    for (var i = 0; i < RoomServer.maxHandshakesPerAddress; i++) {
      final (ws, frame) = await _raw(s.port);
      expect(_typeOf(frame), 'hello');
      held.add(ws);
    }
    final (extra, refused) = await _raw(s.port);
    expect(_typeOf(refused), 'reject');
    expect(refused['reason'], RoomRejection.tooMany.name);
    await extra.close();

    // One hangs up: there is room for one again.
    await held.removeAt(0).close();
    await _until(
      () => s.debugCounts.handshakes < RoomServer.maxHandshakesPerAddress,
    );
    final (again, frame) = await _raw(s.port);
    expect(_typeOf(frame), 'hello');
    for (final ws in [...held, again]) {
      await ws.close();
    }
  });

  test('a socket that never says hello is dropped', () async {
    final s = await open(helloTimeout: const Duration(milliseconds: 200));
    final (ws, _) = await _raw(s.port);
    expect(s.debugCounts.handshakes, 1);
    await _until(() => ws.closeCode != null);
    expect(ws.closeCode, isNotNull);
    expect(s.debugCounts.handshakes, 0);
  });

  test('join requests are capped, and expire unanswered', () async {
    final s = await open(admitTimeout: const Duration(milliseconds: 600));
    const profile = RoomProfile(name: 'G', color: 1, device: 'D');
    final address = RoomAddress('127.0.0.1', s.port);
    final outcomes = [
      for (var i = 0; i < RoomServer.maxJoinRequestsPerAddress + 1; i++)
        RoomClient.join(
          address,
          identity: await RoomIdentity.ephemeral(),
          profile: profile,
        ),
    ];
    final all = await Future.wait(outcomes);

    // Two reached the host's screen; the third was turned away at once.
    expect(delegate.requests, hasLength(RoomServer.maxJoinRequestsPerAddress));
    final reasons = [
      for (final o in all) o is RoomRefused ? o.reason : o.runtimeType,
    ];
    expect(
      reasons.where((r) => r == RoomRejection.tooMany),
      hasLength(1),
      reason: '$reasons',
    );
    // The two that waited were declined when the time ran out, and their
    // requests were taken off the host's screen.
    expect(
      reasons.where((r) => r == RoomRejection.declined),
      hasLength(2),
      reason: '$reasons',
    );
    for (final r in delegate.requests) {
      await r.withdrawn.timeout(const Duration(seconds: 1));
    }
    expect(s.debugCounts.joinRequests, 0);
  });

  test('a join of another shape leaves no socket behind', () async {
    final s = await open(admitTimeout: const Duration(milliseconds: 300));
    final ws = await WebSocket.connect('ws://127.0.0.1:${s.port}/ws');
    final channel = await SecureChannel.establish(
      ws,
      identity: await RoomIdentity.ephemeral(),
      initiator: true,
      version: roomProtocolVersion,
    );
    channel.messages.listen((_) {}, onError: (_) {});
    channel.send('join', {
      'name': 5,
      'col': 'red',
      'dev': <String>[],
      'code': 1,
    });
    await _until(() => ws.closeCode != null);
    expect(ws.closeCode, isNotNull);
    expect(s.debugCounts.handshakes, 0);
    expect(s.debugCounts.joinRequests, 0);
  });

  test('a path that is no address is refused, and not reported', () async {
    ErrorReporter.resetForTest();
    final s = await open();
    for (var i = 0; i < 3; i++) {
      final socket = await Socket.connect('127.0.0.1', s.port);
      socket.write('GET /%FF HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n');
      final answer = await utf8.decodeStream(socket);
      expect(answer, startsWith('HTTP/1.1 400'));
      socket.destroy();
    }
    expect(ErrorReporter.recent, isEmpty);
  });

  test('failed attempts are pruned and bounded', () async {
    final s = await open();
    for (var i = 0; i < RoomServer.maxFailureAddresses + 50; i++) {
      s.debugFail('10.0.${i ~/ 256}.${i % 256}');
    }
    expect(s.debugCounts.failureAddresses, RoomServer.maxFailureAddresses);
    s.debugPruneFailures();
    expect(s.debugCounts.failureAddresses, RoomServer.maxFailureAddresses);
    s.debugPruneFailures(age: const Duration(minutes: 2));
    expect(s.debugCounts.failureAddresses, 0);
  });

  group('bindAnyAddress', () {
    test('a host with no IPv6 binds IPv4, on the port asked for', () async {
      final asked = <(InternetAddressType, int)>[];
      final http = await bindAnyAddress(
        0,
        bind: (address, port) async {
          asked.add((address.type, port));
          if (address.type == InternetAddressType.IPv6) {
            throw const SocketException('Address family not supported');
          }
          return HttpServer.bind(address, port);
        },
      );
      addTearDown(() => http.close(force: true));
      expect(http.address.type, InternetAddressType.IPv4);
      expect(asked.first.$1, InternetAddressType.IPv6);
    });

    test('a port taken: any free one, still on IPv6 first', () async {
      final asked = <(InternetAddressType, int)>[];
      final http = await bindAnyAddress(
        47999,
        bind: (address, port) async {
          asked.add((address.type, port));
          if (port == 47999) throw const SocketException('in use');
          return HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        },
      );
      addTearDown(() => http.close(force: true));
      expect(asked, [
        (InternetAddressType.IPv6, 47999),
        (InternetAddressType.IPv6, 0),
      ]);
    });

    test('nothing binds: the error says so', () async {
      await expectLater(
        bindAnyAddress(
          1,
          bind: (_, _) async => throw const SocketException('no'),
        ),
        throwsA(isA<SocketException>()),
      );
    });
  });

  test('a room refuses an oversized frame before any hello', () async {
    final s = await open();
    final (ws, first) = await _raw(s.port);
    expect(_typeOf(first), 'hello');
    expect(ws.extensions, isEmpty, reason: 'no compression');
    ws.add('x' * (roomMaxFrameLength + 1));
    await ws.done.timeout(const Duration(seconds: 5));
    expect(delegate.requests, isEmpty);
  });

  test(
    'the friends node refuses an oversized frame before any hello',
    () async {
      final node = FriendNode(
        identity: await RoomIdentity.ephemeral(),
        onLink: (_) {},
      );
      await node.start(port: 0);
      addTearDown(node.stop);

      final ws = await WebSocket.connect('ws://127.0.0.1:${node.port}/f');
      expect(ws.extensions, isEmpty, reason: 'no compression');
      final closed = Completer<void>();
      ws.listen((_) {}, onDone: closed.complete, onError: (_) {});
      ws.add('x' * (friendMaxFrameLength + 1));
      await closed.future.timeout(const Duration(seconds: 5));
      await _until(() => node.debugHandshakes == 0);

      // A frame up to the bound still reaches the handshake, and the node
      // keeps answering.
      final next = await WebSocket.connect('ws://127.0.0.1:${node.port}/f');
      final frames = StreamIterator(next);
      expect(await frames.moveNext(), isTrue);
      next.add('x' * friendMaxFrameLength);
      await next.close();
      await frames.cancel();
    },
  );

  test('the friends node caps handshakes per address', () async {
    final node = FriendNode(
      identity: await RoomIdentity.ephemeral(),
      onLink: (_) {},
    );
    await node.start(port: 0);
    addTearDown(node.stop);
    final held = <WebSocket>[];
    for (var i = 0; i < FriendNode.maxHandshakesPerAddress; i++) {
      held.add(await WebSocket.connect('ws://127.0.0.1:${node.port}/f'));
    }
    await _until(
      () => node.debugHandshakes == FriendNode.maxHandshakesPerAddress,
    );
    await expectLater(
      WebSocket.connect('ws://127.0.0.1:${node.port}/f'),
      throwsA(isA<WebSocketException>()),
    );
    for (final ws in held) {
      await ws.close();
    }
    await _until(() => node.debugHandshakes == 0);
    expect(node.debugHandshakes, 0);
  });

  group('a message that never ends', () {
    test('closes the socket of a room', () async {
      final s = await open();
      final sent = await _endless(s.port, '/ws', limit: roomMaxFrameLength);
      expect(sent, lessThan(roomMaxFrameLength));
      await _until(() => s.debugCounts.handshakes == 0);
      expect(s.debugCounts.handshakes, 0);
    });

    test('closes the socket of the friends node', () async {
      final node = FriendNode(
        identity: await RoomIdentity.ephemeral(),
        onLink: (_) {},
      );
      await node.start(port: 0);
      addTearDown(node.stop);
      final sent = await _endless(node.port, '/f', limit: friendMaxFrameLength);
      expect(sent, lessThan(friendMaxFrameLength));
      await _until(() => node.debugHandshakes == 0);
      expect(node.debugHandshakes, 0);
    });

    test('closes the socket of who connected to it', () async {
      final http = await HttpServer.bind('127.0.0.1', 0);
      addTearDown(() => http.close(force: true));
      http.listen((req) async {
        final key = req.headers.value('Sec-WebSocket-Key')!;
        final accept = sha1.convert(
          ascii.encode('${key}258EAFA5-E914-47DA-95CA-C5AB0DC85B11'),
        );
        req.response
          ..statusCode = HttpStatus.switchingProtocols
          ..headers.set('Connection', 'Upgrade')
          ..headers.set('Upgrade', 'websocket')
          ..headers.set('Sec-WebSocket-Accept', base64Encode(accept.bytes))
          ..headers.contentLength = 0;
        final socket = await req.response.detachSocket();
        unawaited(socket.done.then((_) {}, onError: (_) {}));
        socket
          ..listen((_) {}, onError: (_) {})
          ..add(_fragment(1024, first: true, masked: false));
      });
      final ws = await connectWebSocket(
        Uri.parse('http://127.0.0.1:${http.port}/ws'),
        timeout: const Duration(seconds: 3),
        maxFrameLength: roomMaxFrameLength,
      );
      await ws
          .listen((_) => fail('nothing was whole'))
          .asFuture<void>()
          .timeout(const Duration(seconds: 3));
      expect(ws.readyState, isNot(WebSocket.open));
    });
  });

  test('whole messages of any length go both ways', () async {
    final http = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(() => http.close(force: true));
    http.listen((req) async {
      final ws = await acceptWebSocket(req, maxFrameLength: roomMaxFrameLength);
      ws.listen(ws.add);
    });
    final ws = await connectWebSocket(
      Uri.parse('http://127.0.0.1:${http.port}/ws'),
      timeout: const Duration(seconds: 3),
      maxFrameLength: roomMaxFrameLength,
    );
    final back = StreamIterator<dynamic>(ws);
    for (final n in [0, 1, 125, 126, 65535, 65536, roomMaxFrameLength]) {
      ws
        ..add('x' * n)
        ..add(Uint8List(n));
      expect(await back.moveNext(), isTrue);
      expect((back.current as String).length, n);
      expect(await back.moveNext(), isTrue);
      expect((back.current as List<int>).length, n);
    }
    await ws.close();
  });

  test('handshakes from one address are within a rate', () async {
    final s = await open();
    for (var i = 0; i < RoomServer.maxHandshakesPerMinute; i++) {
      final (ws, frame) = await _raw(s.port);
      expect(_typeOf(frame), 'hello');
      await ws.close();
      await _until(() => s.debugCounts.handshakes == 0);
    }
    final (ws, refused) = await _raw(s.port);
    expect(refused['reason'], RoomRejection.tooMany.name);
    await ws.close();
  });
}
