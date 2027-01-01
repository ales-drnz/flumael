import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/friends/friend_images.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_sync.dart';
import 'package:flumael/infrastructure/room/secure_channel.dart';
import 'package:flumael/infrastructure/room/whole_messages.dart';
import 'package:flutter/foundation.dart';

/// Where a room lives: an address and a port. [host] may be a name
/// (one the network resolves) or an IP.
class RoomAddress {
  final String host;
  final int port;
  const RoomAddress(this.host, [this.port = roomDefaultPort]);

  String get _hostForUri =>
      host.contains(':') && !host.startsWith('[') ? '[$host]' : host;

  Uri get http => Uri.parse('http://$_hostForUri:$port');

  /// [url] as the player takes it. A link-local address carries the name of an
  /// interface after a `%`, which a [Uri] writes `%25`: FFmpeg reads that as
  /// part of the name, and finds no way to the host.
  static String forPlayer(Uri url) =>
      url.toString().replaceFirst(url.host, url.host.replaceFirst('%25', '%'));

  /// Reads what a person typed or pasted: `192.168.1.5`, `pc:47321`,
  /// `[fd7a::1]:47321`, or an invite link
  /// (`flumael://join?h=192.168.1.5,100.64.0.2&p=47321&c=K7Q2M9&i=…`) — for
  /// a link every address it lists is returned, with the code and the id of
  /// the host, whose key the join then insists on.
  static ({List<RoomAddress> addresses, String? code, String? hostId})? parse(
    String input,
  ) {
    final text = input.trim();
    if (text.isEmpty) return null;
    if (text.startsWith('flumael://')) {
      final q = linkParts(text);
      final addresses = ofLink(q, roomDefaultPort);
      if (addresses.isEmpty) return null;
      return (addresses: addresses, code: q['c'], hostId: q['i']);
    }
    // [v6]:port, v6, host:port, host.
    final v6 = RegExp(r'^\[([0-9a-fA-F:.]+)\](?::(\d+))?$').firstMatch(text);
    if (v6 != null) {
      return (
        addresses: [
          RoomAddress(
            v6.group(1)!,
            int.tryParse(v6.group(2) ?? '') ?? roomDefaultPort,
          ),
        ],
        code: null,
        hostId: null,
      );
    }
    if (':'.allMatches(text).length > 1) {
      return (addresses: [RoomAddress(text)], code: null, hostId: null);
    }
    final parts = text.split(':');
    final host = parts.first;
    if (host.isEmpty || host.contains(RegExp(r'[\s/?#]'))) return null;
    final port = parts.length > 1 ? int.tryParse(parts[1]) : roomDefaultPort;
    if (port == null || port <= 0 || port > 65535) return null;
    return (addresses: [RoomAddress(host, port)], code: null, hostId: null);
  }

  /// The parts of a `flumael://` link, none if it cannot be read: it may come
  /// from anyone.
  static Map<String, String> linkParts(String link) {
    try {
      return Uri.tryParse(link)?.queryParameters ?? const {};
    } on FormatException {
      return const {};
    } on ArgumentError {
      return const {};
    }
  }

  /// How many addresses of a link are read: a device has a few, never dozens.
  static const int mostInLink = 16;

  /// The addresses in a link's [parts].
  static List<RoomAddress> ofLink(Map<String, String> parts, int defaultPort) {
    final said = int.tryParse(parts['p'] ?? '') ?? defaultPort;
    final port = said > 0 && said <= 65535 ? said : defaultPort;
    return [
      for (final h
          in (parts['h'] ?? '')
              .split(',')
              .map((h) => h.trim())
              .where((h) => h.isNotEmpty)
              .take(mostInLink))
        RoomAddress(h, port),
    ];
  }

  /// The invite link for a room reachable at [hosts] on [port].
  static String inviteLink(
    List<String> hosts,
    int port, {
    String? code,
    String? hostId,
  }) {
    final q = <String, String>{'h': hosts.join(','), 'p': '$port'};
    if (code != null) q['c'] = code;
    if (hostId != null) q['i'] = hostId;
    return Uri(scheme: 'flumael', host: 'join', queryParameters: q).toString();
  }

  /// What sort of address it is, for the log.
  String get kind => switch (InternetAddress.tryParse(host)) {
    null => 'a name',
    final a when a.isLinkLocal => 'link-local ${a.type.name}',
    final a => a.type.name,
  };

  @override
  bool operator ==(Object other) =>
      other is RoomAddress && other.host == host && other.port == port;

  @override
  int get hashCode => Object.hash(host, port);

  @override
  String toString() => '$_hostForUri:$port';
}

/// The public summary a room answers on `/info`, for the join list.
class RoomInfo {
  final String name;
  final String hostName;
  final int hostColor;
  final String hostId;
  final RoomVisibility visibility;
  final int count;
  final String? track;

  /// The host's picture key — shown only when this device already holds
  /// the picture (a friend's); null from an older host.
  final String? hostAvatarKey;

  const RoomInfo({
    required this.name,
    required this.hostName,
    required this.hostColor,
    required this.hostId,
    required this.visibility,
    required this.count,
    this.track,
    this.hostAvatarKey,
  });

  /// A room's summary is a few hundred bytes; whoever answers is a stranger.
  static const int _maxBytes = 64 * 1024;

  static Future<String> _readBounded(HttpClientResponse res) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in res) {
      bytes.add(chunk);
      if (bytes.length > _maxBytes) throw const FormatException('too large');
    }
    return utf8.decode(bytes.takeBytes());
  }

  static Future<RoomInfo?> fetch(RoomAddress address) async {
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final req = await http.getUrl(address.http.replace(path: '/info'));
      // Whoever announces a room could send this device to any address.
      req.followRedirects = false;
      final res = await req.close().timeout(const Duration(seconds: 3));
      if (res.statusCode != 200) return null;
      final body = await _readBounded(res).timeout(const Duration(seconds: 5));
      final j = jsonDecode(body);
      if (j is! Map || j['v'] != roomProtocolVersion) return null;
      final host = j['host'] is Map ? j['host'] as Map : const {};
      return RoomInfo(
        name: j['name'] as String? ?? '',
        hostName: host['n'] as String? ?? '',
        hostColor: (host['col'] as num?)?.toInt() ?? 0,
        hostId: host['id'] as String? ?? '',
        visibility: RoomVisibility.parse(j['vis']),
        count: (j['count'] as num?)?.toInt() ?? 1,
        track: j['track'] as String?,
        hostAvatarKey: isFriendImageKey(host['av'])
            ? host['av'] as String
            : null,
      );
    } catch (_) {
      // Unreachable, not a Flumael room, or not answering: not listed.
      return null;
    } finally {
      http.close(force: true);
    }
  }
}

/// How a join attempt ended.
sealed class RoomJoinOutcome {
  const RoomJoinOutcome();
}

class RoomJoined extends RoomJoinOutcome {
  final RoomClient client;
  const RoomJoined(this.client);
}

class RoomRefused extends RoomJoinOutcome {
  final RoomRejection reason;
  const RoomRefused(this.reason);
}

/// Could not reach the host, or it is not a Flumael room.
class RoomUnreachable extends RoomJoinOutcome {
  const RoomUnreachable();
}

/// Who the guest says it is: the name, colour and device label the host
/// shows, and its picture when it has one.
class RoomProfile {
  final String name;
  final int color;
  final String device;

  /// This device's picture (the avatar picked in Friends), a small
  /// square JPEG; its key, a hash of the bytes, is announced in `hello`
  /// and the bytes sent only when the host asks (`avatarReq`).
  final Uint8List? avatar;

  const RoomProfile({
    required this.name,
    required this.color,
    required this.device,
    this.avatar,
  });

  /// [avatar]'s key, or null.
  String? get avatarKey {
    final a = avatar;
    if (a == null || a.length > friendImageMaxBytes) return null;
    return friendImageKeyOfBytes(a);
  }
}

/// A guest's connection to a room.
///
/// [join] sets up the [SecureChannel] (both keys proved, everything after
/// it encrypted), asks in with the code for a locked room, and waits while
/// the host decides. Once in,
/// the client keeps the host's clock estimate fresh with a ping every two
/// seconds and hands everything the host sends to its streams.
class RoomClient {
  RoomClient._(this._channel, this.address, this.hostPublicKey);

  final SecureChannel _channel;
  final RoomAddress address;
  final List<int> hostPublicKey;

  late final String memberId;

  /// Goes in every `/stream` and `/art` URL.
  late final String token;

  final RoomClockSync clockSync = RoomClockSync();

  RoomState _state = const RoomState(name: '');
  RoomClock _clock = const RoomClock();
  RoomState get state => _state;
  RoomClock get clock => _clock;

  final _states = StreamController<RoomState>.broadcast();
  final _clocks = StreamController<RoomClock>.broadcast();
  final _ended = Completer<RoomRejection?>();

  Stream<RoomState> get states => _states.stream;
  Stream<RoomClock> get clocks => _clocks.stream;

  /// Completes when the connection is over: with the reason the host gave
  /// (the room ended, the guest was removed), or null when it just dropped.
  Future<RoomRejection?> get ended => _ended.future;

  final Stopwatch _local = Stopwatch()..start();
  Timer? _pinger;

  @visibleForTesting
  static Duration pingEvery = const Duration(seconds: 2);

  /// The pings since the host last said anything. Counted, not timed: a device
  /// that slept has a host that was not asked.
  int _unanswered = 0;
  static const _mostUnanswered = 5;
  int _nextRequest = 1;
  final Map<int, Completer<Object?>> _requests = {};

  /// Guest-side monotonic milliseconds (what pings are stamped with).
  int get localMs => _local.elapsedMilliseconds;

  /// The host's clock now, or null before the first pong.
  int? get hostNowMs => clockSync.hostTimeAt(localMs);

  /// Connects to [address] and asks to join. [onPending] runs when the host
  /// has to decide (the guest's "waiting for…" screen). With [hostId] (from
  /// an invite link, a friend, or the room this guest is back to) a device
  /// holding another key is refused: on a shared network anyone can answer
  /// at the address.
  static Future<RoomJoinOutcome> join(
    RoomAddress address, {
    required RoomIdentity identity,
    required RoomProfile profile,
    String? code,
    String? hostId,
    void Function()? onPending,
    Future<void>? cancelled,
    Duration connectTimeout = const Duration(seconds: 6),
  }) async {
    final WebSocket ws;
    try {
      ws = await connectWebSocket(
        address.http.replace(path: '/ws'),
        timeout: connectTimeout,
        maxFrameLength: roomMaxHostFrameLength,
      );
    } catch (_) {
      return const RoomUnreachable();
    }
    // Giving up at the door closes the socket, which the host sees as the
    // request being withdrawn.
    var joined = false;
    unawaited(
      cancelled?.then((_) {
        if (!joined) unawaited(ws.close().catchError((_) {}));
      }),
    );
    final SecureChannel channel;
    try {
      channel = await SecureChannel.establish(
        ws,
        identity: identity,
        initiator: true,
        version: roomProtocolVersion,
        expectedPeerId: hostId,
        timeout: const Duration(seconds: 6),
        maxFrameLength: roomMaxHostFrameLength,
      );
    } on SecureChannelFailed catch (e) {
      await ws.close().catchError((_) {});
      final frame = e.frame;
      if (frame != null) {
        return frame.type == 'reject'
            ? RoomRefused(RoomRejection.parse(frame.body['reason']))
            : const RoomRefused(RoomRejection.version);
      }
      return switch (e.reason) {
        SecureChannelFailure.closed => const RoomUnreachable(),
        SecureChannelFailure.version => const RoomRefused(
          RoomRejection.version,
        ),
        SecureChannelFailure.proof => const RoomRefused(RoomRejection.identity),
      };
    }
    final frames = StreamIterator(channel.messages);
    Future<ChannelFrame?> next(Duration t) async {
      try {
        if (await frames.moveNext().timeout(t, onTimeout: () => false)) {
          return frames.current;
        }
      } catch (_) {
        // A socket error: the host is gone.
      }
      return null;
    }

    Future<RoomJoinOutcome> fail(RoomJoinOutcome o) async {
      await frames.cancel();
      await channel.close();
      return o;
    }

    final hostKey = channel.peerKey;
    final avatarKey = profile.avatarKey;
    var avatarSent = false;
    channel.send('join', {
      'name': profile.name,
      'col': profile.color,
      'dev': profile.device,
      'code': ?(code == null ? null : normalizeRoomCode(code)),
      'av': ?avatarKey,
    });

    while (true) {
      // The host may take as long as it likes to decide; the socket's own
      // pings keep the connection alive meanwhile.
      final f = await next(const Duration(minutes: 10));
      if (f == null) return fail(const RoomUnreachable());
      switch (f.type) {
        case 'pending':
          onPending?.call();
        case 'avatarReq':
          // The host does not hold this device's picture: send it, once,
          // and only the one announced.
          final a = profile.avatar;
          if (a != null &&
              avatarKey != null &&
              !avatarSent &&
              f.body['key'] == avatarKey) {
            avatarSent = true;
            channel.send('avatar', {'key': avatarKey, 'b64': base64Encode(a)});
          }
        case 'reject':
          return fail(RoomRefused(RoomRejection.parse(f.body['reason'])));
        case 'welcome':
          joined = true;
          final client = RoomClient._(channel, address, hostKey)
            ..memberId = f.body['you'] as String
            ..token = f.body['token'] as String;
          client._state = RoomState.fromJson(
            Map<String, dynamic>.from(f.body['state'] as Map),
          );
          client._clock = RoomClock.fromJson(
            Map<String, dynamic>.from(f.body['clock'] as Map),
          );
          client._listen(frames);
          return RoomJoined(client);
      }
    }
  }

  void _listen(StreamIterator<ChannelFrame> frames) {
    unawaited(() async {
      try {
        while (await frames.moveNext()) {
          final f = frames.current;
          _onFrame(f.type, f.body);
        }
      } catch (_) {
        // A socket error is a drop: handled below like a close.
      }
      _finish(null);
    }());
    _ping();
    _pinger = Timer.periodic(pingEvery, (_) => _ping());
  }

  /// A host that vanished closes nothing, and the system may take minutes to
  /// say so. While its music is paused its device may be asleep: it is waited for.
  void _ping() {
    if (_clock.playing && _unanswered >= _mostUnanswered) return _finish(null);
    _unanswered++;
    _send('ping', {'c': localMs});
  }

  void _onFrame(String type, Map<String, dynamic> body) {
    _unanswered = 0;
    switch (type) {
      case 'pong':
        final c = (body['c'] as num?)?.toInt();
        final h = (body['h'] as num?)?.toInt();
        if (c != null && h != null) {
          clockSync.add(sentMs: c, hostMs: h, receivedMs: localMs);
        }
      case 'state':
        final s = body['state'];
        if (s is Map) {
          _state = RoomState.fromJson(Map<String, dynamic>.from(s));
          _states.add(_state);
        }
      case 'clock':
        final c = body['clock'];
        if (c is Map) {
          _clock = RoomClock.fromJson(Map<String, dynamic>.from(c));
          _clocks.add(_clock);
        }
      case 'res':
        final id = (body['id'] as num?)?.toInt();
        final r = id == null ? null : _requests.remove(id);
        if (r == null) return;
        if (body['ok'] == true) {
          r.complete(body['data']);
        } else {
          r.completeError(
            RoomRequestFailed(RoomRequestError.parse(body['err'])),
          );
        }
      case 'end':
        _finish(RoomRejection.parse(body['reason']));
    }
  }

  void _send(String type, [Map<String, dynamic>? body]) =>
      _channel.send(type, body);

  /// Asks the host to do [intent].
  void send(RoomIntent intent) => _send('do', intent.toJson());

  /// Tells the host how well this guest follows it.
  void reportSync(RoomSyncState state, int? offsetMs) =>
      _send('sync', {'s': state.wire, 'off': ?offsetMs});

  /// Asks the host a question ([op] with [args]); the answer's JSON.
  Future<Object?> request(String op, [Map<String, dynamic> args = const {}]) {
    final id = _nextRequest++;
    final c = Completer<Object?>();
    _requests[id] = c;
    _send('req', {'id': id, 'op': op, 'args': args});
    return c.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        _requests.remove(id);
        throw const RoomRequestFailed();
      },
    );
  }

  /// The URL the guest's player opens for queue entry [track].
  Uri streamUrl(RoomTrack track) => address.http.replace(
    pathSegments: ['stream', token, track.key, track.itemId],
  );

  /// [streamUrl] as the player takes it.
  String playerUrl(RoomTrack track) => RoomAddress.forPlayer(streamUrl(track));

  /// The status the host answers for [track]'s audio, asked without its bytes;
  /// null when it does not answer.
  Future<int?> askAudio(RoomTrack track) async {
    const timeout = Duration(seconds: 5);
    final http = HttpClient()..connectionTimeout = timeout;
    try {
      final req = await http.openUrl('HEAD', streamUrl(track));
      req.followRedirects = false;
      return (await req.close().timeout(timeout)).statusCode;
    } catch (_) {
      return null; // Unreachable, or too slow: that is the answer.
    } finally {
      http.close(force: true);
    }
  }

  /// The cover of [itemId] (an album's, for a track with [albumId]).
  Uri artUrl(String itemId, {String? albumId}) => address.http.replace(
    pathSegments: ['art', token, itemId],
    queryParameters: albumId == null ? null : {'album': albumId},
  );

  /// The picture of a member, by the key it announced
  /// ([RoomMember.avatarKey]), from the host's `/avatar`; null when the host
  /// does not serve it or the bytes are not that picture (too large, not a
  /// JPEG or PNG, not hashing to [key]).
  Future<Uint8List?> fetchAvatar(String key) async {
    if (!isFriendImageKey(key)) return null;
    const timeout = Duration(seconds: 5);
    final http = HttpClient()..connectionTimeout = timeout;
    try {
      final req = await http.getUrl(
        address.http.replace(pathSegments: ['avatar', token, key]),
      );
      req.followRedirects = false;
      final res = await req.close().timeout(timeout);
      if (res.statusCode != HttpStatus.ok ||
          res.contentLength > friendImageMaxBytes) {
        await res.drain<void>().catchError((_) {});
        return null;
      }
      final out = BytesBuilder(copy: false);
      await for (final chunk in res.timeout(timeout)) {
        out.add(chunk);
        // Never read more than a picture may weigh.
        if (out.length > friendImageMaxBytes) return null;
      }
      final bytes = out.takeBytes();
      return isFriendAvatar(key, bytes) ? bytes : null;
    } catch (_) {
      return null; // Unreachable or cut off: initials, asked again later.
    } finally {
      http.close(force: true);
    }
  }

  /// Leaves the room.
  Future<void> leave() async {
    _send('bye');
    await _channel.close(WebSocketStatus.normalClosure);
    _finish(null);
  }

  void _finish(RoomRejection? reason) {
    _pinger?.cancel();
    _pinger = null;
    for (final r in _requests.values) {
      if (!r.isCompleted) r.completeError(const RoomRequestFailed());
    }
    _requests.clear();
    if (!_ended.isCompleted) _ended.complete(reason);
    if (!_states.isClosed) unawaited(_states.close());
    if (!_clocks.isClosed) unawaited(_clocks.close());
    unawaited(_channel.close());
  }
}

/// The host did not answer a request, or answered that it failed (and
/// why, when it said: [error]).
class RoomRequestFailed implements Exception {
  final RoomRequestError error;
  const RoomRequestFailed([this.error = RoomRequestError.failed]);
  @override
  String toString() => 'RoomRequestFailed(${error.name})';
}
