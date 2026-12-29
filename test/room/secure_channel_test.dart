// The channel rooms and friends run on, attacked over real sockets: a third
// device relaying two handshakes, a pipe that edits or replays, and someone
// answering at a room's address.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/secure_channel.dart';
import 'package:flutter_test/flutter_test.dart';

const _version = 7;

/// A WebSocket server handing each socket to [onSocket].
Future<HttpServer> _serve(void Function(WebSocket ws) onSocket) async {
  final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  http.listen((req) async => onSocket(await WebSocketTransformer.upgrade(req)));
  addTearDown(() => http.close(force: true));
  return http;
}

Future<WebSocket> _dial(HttpServer http) =>
    WebSocket.connect('ws://127.0.0.1:${http.port}/');

Future<SecureChannel> _open(
  WebSocket ws,
  RoomIdentity id, {
  required bool initiator,
  String? expectedPeerId,
  Map<String, dynamic> extra = const {},
  int version = _version,
}) => SecureChannel.establish(
  ws,
  identity: id,
  initiator: initiator,
  version: version,
  extra: extra,
  expectedPeerId: expectedPeerId,
  timeout: const Duration(seconds: 2),
);

/// A responder on a real server; its outcome, channel or failure.
Future<(HttpServer, Completer<SecureChannel>)> _responder(
  RoomIdentity id, {
  String? expectedPeerId,
  int version = _version,
}) async {
  final result = Completer<SecureChannel>();
  result.future.ignore();
  final http = await _serve((ws) {
    _open(
      ws,
      id,
      initiator: false,
      expectedPeerId: expectedPeerId,
      version: version,
    ).then(result.complete, onError: result.completeError);
  });
  return (http, result);
}

Matcher _fails(SecureChannelFailure reason) => throwsA(
  isA<SecureChannelFailed>().having((e) => e.reason, 'reason', reason),
);

/// A pipe between a client and [target]: every frame passes through [edit],
/// which may change it or (returning null) drop it. Binary frames too.
Future<HttpServer> _pipe(
  HttpServer target, {
  required Object? Function(Object? frame, {required bool toTarget}) edit,
}) => _serve((client) async {
  final server = await _dial(target);
  void relay(WebSocket from, WebSocket to, {required bool toTarget}) {
    from.listen((frame) {
      final out = edit(frame, toTarget: toTarget);
      if (out != null) to.add(out);
    }, onDone: to.close);
  }

  relay(client, server, toTarget: true);
  relay(server, client, toTarget: false);
});

void main() {
  late RoomIdentity a;
  late RoomIdentity b;

  setUp(() async {
    a = await RoomIdentity.ephemeral();
    b = await RoomIdentity.ephemeral();
  });

  test('two devices prove their keys and talk, both ways', () async {
    final (http, responder) = await _responder(b);
    final mine = await _open(
      await _dial(http),
      a,
      initiator: true,
      extra: {'port': 4242},
    );
    final theirs = await responder.future;
    expect(mine.peerKey, b.publicKey);
    expect(theirs.peerKey, a.publicKey);
    expect(theirs.peerHello['port'], 4242);

    final toThem = StreamIterator(theirs.messages);
    final toMe = StreamIterator(mine.messages);
    for (var i = 0; i < 3; i++) {
      mine.send('ping', {'n': i});
      expect(await toThem.moveNext(), isTrue);
      expect(toThem.current.body['n'], i);
      theirs.send('pong', {'n': i});
      expect(await toMe.moveNext(), isTrue);
      expect(toMe.current.type, 'pong');
    }
  });

  test('what follows the handshake cannot be read on the way', () async {
    const secret = 'K7Q2M9-the-room-code';
    final seen = <Object?>[];
    final (http, responder) = await _responder(b);
    final pipe = await _pipe(
      http,
      edit: (frame, {required toTarget}) {
        seen.add(frame);
        return frame;
      },
    );
    final mine = await _open(await _dial(pipe), a, initiator: true);
    final theirs = await responder.future;
    final got = StreamIterator(theirs.messages);
    mine.send('join', {'code': secret});
    expect(await got.moveNext(), isTrue);
    expect(got.current.body['code'], secret);

    final binary = seen.whereType<List<int>>().toList();
    expect(binary, isNotEmpty);
    for (final frame in seen) {
      final text = frame is String
          ? frame
          : latin1.decode(frame! as List<int>, allowInvalid: true);
      expect(text, isNot(contains(secret)));
    }
  });

  test('a third device cannot stitch two handshakes into one', () async {
    // Mallory dials both and hands each what the other said, so that A would
    // take the connection for B.
    final (httpA, resultA) = await _responder(a);
    final (httpB, resultB) = await _responder(b);
    final toA = await _dial(httpA);
    final toB = await _dial(httpB);
    toA.listen(toB.add, onDone: toB.close, onError: (_) {});
    toB.listen(toA.add, onDone: toA.close, onError: (_) {});

    await expectLater(resultA.future, _fails(SecureChannelFailure.proof));
    await expectLater(resultB.future, _fails(SecureChannelFailure.proof));
  });

  test('a signature is worth nothing on another connection', () async {
    // Mallory runs a real handshake with B, then replays B's signature to A
    // while claiming B's key.
    final mallory = await RoomIdentity.ephemeral();
    final (httpB, _) = await _responder(b);
    String? helloOfB;
    String? authOfB;
    final fromB = Completer<void>();
    final toB = await _dial(httpB);
    toB.listen((raw) {
      final frame = jsonDecode(raw as String) as Map<String, dynamic>;
      if (frame['t'] == 'hello') {
        helloOfB = raw;
        toB.add(
          jsonEncode({
            't': 'hello',
            'v': _version,
            'key': a.publicKeyBase64,
            'eph': base64Encode(Uint8List(32)..[0] = 9),
          }),
        );
      } else if (frame['t'] == 'auth') {
        authOfB = raw;
        fromB.complete();
      }
    });
    await fromB.future.timeout(const Duration(seconds: 2));

    final (httpA, resultA) = await _responder(a);
    final toA = await _dial(httpA);
    toA.listen((_) {}, onError: (_) {});
    toA.add(helloOfB!);
    toA.add(authOfB!);
    await expectLater(resultA.future, _fails(SecureChannelFailure.proof));
    expect(mallory.id, isNot(b.id));
  });

  test('a claimed key without its signature proves nothing', () async {
    final (http, responder) = await _responder(a);
    final ws = await _dial(http);
    ws.listen((_) {}, onError: (_) {});
    ws.add(
      jsonEncode({
        't': 'hello',
        'v': _version,
        'key': b.publicKeyBase64,
        'eph': base64Encode(Uint8List(32)..[0] = 9),
      }),
    );
    ws.add(jsonEncode({'t': 'auth', 'sig': base64Encode(Uint8List(64))}));
    await expectLater(responder.future, _fails(SecureChannelFailure.proof));
  });

  test('someone else answering at the address is refused', () async {
    final impostor = await RoomIdentity.ephemeral();
    final (http, _) = await _responder(impostor);
    await expectLater(
      _open(await _dial(http), a, initiator: true, expectedPeerId: b.id),
      _fails(SecureChannelFailure.proof),
    );
  });

  test('a hello edited on the way fails the signatures', () async {
    final (http, responder) = await _responder(b);
    final pipe = await _pipe(
      http,
      edit: (frame, {required toTarget}) {
        if (toTarget && frame is String && frame.contains('"port":1')) {
          return frame.replaceFirst('"port":1', '"port":2');
        }
        return frame;
      },
    );
    await expectLater(
      _open(await _dial(pipe), a, initiator: true, extra: {'port': 1}),
      _fails(SecureChannelFailure.proof),
    );
    await expectLater(responder.future, _fails(SecureChannelFailure.proof));
  });

  group('after the handshake', () {
    Future<(SecureChannel, StreamIterator<ChannelFrame>)> through(
      Object? Function(Object? frame, int index) edit,
    ) async {
      final (http, responder) = await _responder(b);
      var index = 0;
      final pipe = await _pipe(
        http,
        edit: (frame, {required toTarget}) =>
            toTarget && frame is List<int> ? edit(frame, index++) : frame,
      );
      final mine = await _open(await _dial(pipe), a, initiator: true);
      final theirs = await responder.future;
      return (mine, StreamIterator(theirs.messages));
    }

    test('a changed bit ends the connection', () async {
      final (mine, got) = await through((frame, _) {
        final bytes = Uint8List.fromList(frame! as List<int>);
        bytes[0] ^= 1;
        return bytes;
      });
      mine.send('do', {'a': 1});
      expect(await got.moveNext(), isFalse);
    });

    test('a replayed frame ends the connection', () async {
      Object? first;
      final (mine, got) = await through((frame, index) {
        if (index == 0) first = frame;
        return index == 1 ? first : frame;
      });
      mine.send('do', {'a': 1});
      expect(await got.moveNext(), isTrue);
      mine.send('do', {'a': 2});
      expect(await got.moveNext(), isFalse);
    });

    test('a dropped frame ends the connection at the next one', () async {
      final (mine, got) = await through(
        (frame, index) => index == 0 ? null : frame,
      );
      mine.send('do', {'a': 1});
      mine.send('do', {'a': 2});
      expect(await got.moveNext(), isFalse);
    });

    test('plain text is not accepted any more', () async {
      final (http, responder) = await _responder(b);
      WebSocket? raw;
      final pipe = await _serve((client) async {
        final server = await _dial(http);
        raw = server;
        client.listen(server.add, onDone: server.close);
        server.listen(client.add, onDone: client.close);
      });
      await _open(await _dial(pipe), a, initiator: true);
      final theirs = await responder.future;
      final got = StreamIterator(theirs.messages);
      raw!.add('{"t":"do","a":1}');
      expect(await got.moveNext(), isFalse);
    });
  });

  test('another protocol version says so', () async {
    final (http, _) = await _responder(b, version: _version + 1);
    await expectLater(
      _open(await _dial(http), a, initiator: true),
      _fails(SecureChannelFailure.version),
    );
  });

  test('a frame instead of a hello reaches the caller', () async {
    final http = await _serve((ws) => ws.add('{"t":"reject","reason":"x"}'));
    await expectLater(
      _open(await _dial(http), a, initiator: true),
      throwsA(
        isA<SecureChannelFailed>().having(
          (e) => e.frame?.type,
          'frame',
          'reject',
        ),
      ),
    );
  });

  test('silence times out', () async {
    final http = await _serve((_) {});
    await expectLater(
      _open(await _dial(http), a, initiator: true),
      _fails(SecureChannelFailure.closed),
    );
  });
}
