import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/room/bind_any.dart';
import 'package:flumael/infrastructure/room/growing_wait.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/secure_channel.dart';
import 'package:flumael/infrastructure/room/whole_messages.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// An authenticated connection to another device: both ends proved they
/// hold their keys. Whether that device is a *friend* is the caller's
/// business — a stranger's link may carry a friend request and nothing
/// else.
class FriendLink {
  FriendLink._(
    this._channel, {
    required this.peerNodePort,
    required this.remote,
    required this.outgoing,
  }) : peerKey = _channel.peerKey,
       peerId = roomMemberId(_channel.peerKey);

  final SecureChannel _channel;

  /// The peer's device id ([roomMemberId] of [peerKey]).
  final String peerId;
  final Uint8List peerKey;

  /// The port the peer's own node listens on (to reach it back later).
  final int peerNodePort;

  /// The peer's address as this end saw it.
  final InternetAddress? remote;

  /// This end opened the connection.
  final bool outgoing;

  final _messages =
      StreamController<({String type, Map<String, dynamic> body})>.broadcast();
  final _closed = Completer<void>();

  Stream<({String type, Map<String, dynamic> body})> get messages =>
      _messages.stream;
  Future<void> get closed => _closed.future;
  bool get isOpen => !_closed.isCompleted;

  /// Where the peer's node can be reached again.
  RoomAddress? get peerAddress {
    final r = remote;
    if (r == null) return null;
    var host = r.address;
    if (host.startsWith('::ffff:')) host = host.substring(7);
    return RoomAddress(host, peerNodePort);
  }

  void send(String type, [Map<String, dynamic>? body]) {
    if (isOpen) _channel.send(type, body);
  }

  void _listen() {
    unawaited(() async {
      try {
        await for (final f in _channel.messages) {
          if (!_messages.isClosed) _messages.add(f);
        }
      } catch (_) {
        // A socket error is a close.
      }
      _finish();
    }());
  }

  void _finish() {
    if (!_closed.isCompleted) _closed.complete();
    if (!_messages.isClosed) unawaited(_messages.close());
    unawaited(_channel.close());
  }

  Future<void> close() async {
    _finish();
  }
}

/// This device's friends node: an HTTP server whose `/f` upgrades to a
/// WebSocket, and the client side that connects to other nodes. Every
/// connection is a [SecureChannel]: both ends proved their keys, and nothing
/// after that can be read or changed on the way. The node knows nothing of
/// friendship: it hands every authenticated [FriendLink] to [onLink].
class FriendNode {
  FriendNode({required this.identity, required this.onLink});

  final RoomIdentity identity;
  final void Function(FriendLink link) onLink;

  HttpServer? _http;
  int get port => _http?.port ?? 0;

  /// Incoming sockets still in the handshake, from one address and in all.
  /// Each handshake is short (two frames, 8 s each at most), but a loop could
  /// hold any number at once; past either limit the upgrade is refused (429).
  /// Links themselves are capped by `FriendsController` (strangers).
  static const maxHandshakesPerAddress = 4;
  static const maxHandshakes = 32;
  final Map<String, int> _handshakes = {};

  /// Each handshake is a signature made and one checked, on this isolate.
  static const maxHandshakesPerMinute = 60;
  final _rate = RateLimit(
    most: maxHandshakesPerMinute,
    window: const Duration(minutes: 1),
  );

  /// Incoming handshakes in progress. For tests.
  @visibleForTesting
  int get debugHandshakes => _handshakes.values.fold(0, (a, b) => a + b);

  Future<void> start({int port = friendDefaultPort}) async {
    if (_http != null) return;
    // Any free port when the default is taken; IPv4 on a host without
    // IPv6 (see bindAnyAddress).
    _http = await bindAnyAddress(port);
    // A connection that never upgrades holds nothing for long.
    _http!.idleTimeout = const Duration(seconds: 30);
    _http!.listen(
      (req) => unawaited(_handle(req)),
      onError: (Object e, StackTrace s) =>
          ErrorReporter.report(e, s, source: 'friends', context: 'server'),
    );
  }

  Future<void> stop() async {
    await _http?.close(force: true);
    _http = null;
  }

  Future<void> _handle(HttpRequest req) async {
    try {
      if (req.uri.path == '/f' && WebSocketTransformer.isUpgradeRequest(req)) {
        final remote = req.connectionInfo?.remoteAddress;
        final address = remote?.address ?? '?';
        if ((_handshakes[address] ?? 0) >= maxHandshakesPerAddress ||
            _handshakes.values.fold(0, (a, b) => a + b) >= maxHandshakes ||
            !_rate.take(address)) {
          req.response.statusCode = HttpStatus.tooManyRequests;
          await req.response.close();
          return;
        }
        _handshakes[address] = (_handshakes[address] ?? 0) + 1;
        try {
          final ws = await acceptWebSocket(
            req,
            maxFrameLength: friendMaxFrameLength,
          );
          final link = await _handshake(ws, remote: remote, outgoing: false);
          if (link != null) onLink(link);
        } finally {
          final n = (_handshakes[address] ?? 1) - 1;
          if (n <= 0) {
            _handshakes.remove(address);
          } else {
            _handshakes[address] = n;
          }
        }
        return;
      }
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'friends', context: 'accept');
    }
  }

  /// Connects to the node at [address]; null when it cannot be reached or
  /// does not prove its key.
  Future<FriendLink?> connect(
    RoomAddress address, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final WebSocket ws;
    try {
      ws = await connectWebSocket(
        address.http.replace(path: '/f'),
        timeout: timeout,
        maxFrameLength: friendMaxFrameLength,
      );
    } catch (_) {
      return null;
    }
    InternetAddress? remote;
    try {
      remote = (await InternetAddress.lookup(address.host)).firstOrNull;
    } catch (_) {
      remote = InternetAddress.tryParse(address.host);
    }
    final link = await _handshake(ws, remote: remote, outgoing: true);
    if (link != null) onLink(link);
    return link;
  }

  Future<FriendLink?> _handshake(
    WebSocket ws, {
    required InternetAddress? remote,
    required bool outgoing,
  }) async {
    ws.pingInterval = const Duration(seconds: 15);
    final SecureChannel channel;
    try {
      channel = await SecureChannel.establish(
        ws,
        identity: identity,
        initiator: outgoing,
        version: friendProtocolVersion,
        extra: {'port': port},
      );
    } on SecureChannelFailed {
      await ws.close().catchError((_) {});
      return null;
    }
    final peerPort = channel.peerHello['port'];
    final link = FriendLink._(
      channel,
      peerNodePort: peerPort is int && peerPort > 0 && peerPort < 65536
          ? peerPort
          : friendDefaultPort,
      remote: remote,
      outgoing: outgoing,
    );
    link._listen();
    return link;
  }
}
