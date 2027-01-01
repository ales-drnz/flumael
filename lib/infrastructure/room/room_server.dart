import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flumael/infrastructure/friends/friend_images.dart';
import 'package:flumael/infrastructure/room/bind_any.dart';
import 'package:flumael/infrastructure/room/growing_wait.dart';
import 'package:flumael/infrastructure/room/room_audio.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/secure_channel.dart';
import 'package:flumael/infrastructure/room/whole_messages.dart';
import 'package:flumael/infrastructure/room/wire_values.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// A device asking to join, as the host sees it.
class RoomJoinRequest {
  RoomJoinRequest({
    required this.id,
    required this.publicKey,
    required this.name,
    required this.color,
    required this.device,
    this.address = '',
    this.avatarKey,
    this.avatar,
  });

  /// The device id ([roomMemberId] of [publicKey]).
  final String id;
  final Uint8List publicKey;
  final String name;
  final int color;
  final String device;

  /// Where it asks from, as the host sees it.
  final String address;

  /// The picture the device announced, once the host holds its bytes
  /// ([avatar], checked against the key); both null otherwise. A stranger's
  /// picture stays in memory: it is kept on disk only once let in.
  final String? avatarKey;
  final Uint8List? avatar;

  /// Completes if the device hangs up while the host is still deciding,
  /// so the request can be taken off the screen.
  Future<void> get withdrawn => _withdrawn.future;
  final Completer<void> _withdrawn = Completer<void>();

  List<FingerprintSymbol> get fingerprint => roomFingerprint(publicKey);
}

/// The host's answer to a [RoomJoinRequest].
sealed class RoomAdmission {
  const RoomAdmission();
}

class RoomAdmit extends RoomAdmission {
  final RoomPermissions permissions;
  const RoomAdmit(this.permissions);
}

class RoomTurnAway extends RoomAdmission {
  final RoomRejection reason;
  const RoomTurnAway(this.reason);
}

/// What the room needs from the rest of the app. The server knows sockets
/// and bytes; who may come in, what an intent does and where a track's
/// bytes are is the host controller's business.
abstract interface class RoomHostDelegate {
  /// Decides on a join. May wait for the user (the request sheet).
  Future<RoomAdmission> admit(RoomJoinRequest request);

  /// A guest that is allowed to asked for [intent].
  void onIntent(String memberId, RoomIntent intent);

  /// A guest asked a question (search the host's library, a track's
  /// lyrics). The answer must be JSON-encodable.
  Future<Object?> onRequest(
    String memberId,
    String op,
    Map<String, dynamic> args,
  );

  /// Opens a track's bytes for `/stream`; null when the host cannot.
  Future<RoomAudio?> openAudio(String itemId);

  /// A cover for `/art` (JPEG), or null.
  Future<Uint8List?> artwork(String itemId, String? albumId);

  /// Members joined, left, or reported their sync.
  void onMembersChanged();
}

/// The host's side of a room: an HTTP server with one WebSocket per guest
/// (`/ws`), the audio proxy (`/stream`), covers (`/art`) and a public
/// summary for the join list (`/info`).
///
/// Holds no Riverpod and no player: [RoomHostDelegate] answers for the
/// app, and the host controller pushes the room's state in with
/// [setRoom] and the playhead with [publishClock].
class RoomServer {
  RoomServer({
    required this.identity,
    required this.delegate,
    required RoomMember host,
    required String name,
    required this.code,
    RoomVisibility visibility = RoomVisibility.visible,
    this.admitTimeout = const Duration(minutes: 3),
    this.helloTimeout = const Duration(seconds: 15),
    this.readAvatar,
    this.ownsAvatar,
    this.keepAvatar,
    this.isBlocked,
    this.avatarTimeout = const Duration(seconds: 3),
  }) : _host = host,
       _name = name,
       _visibility = visibility;

  final RoomIdentity identity;
  final RoomHostDelegate delegate;

  /// The join code; required to enter a [RoomVisibility.codeOnly] room.
  final String code;

  /// How long a join request waits for the host's answer before it is
  /// turned away (and taken off the host's screen).
  final Duration admitTimeout;

  /// How long a socket may stay connected without proving who it is.
  final Duration helloTimeout;

  // ── Pictures ─────────────────────────────────────────────────────────
  // A member's picture is a small square JPEG named by a hash of its bytes
  // ([isFriendImageKey]), the friends' avatars. A guest announces its key
  // in `hello`; the host asks for the bytes (`avatarReq` → `avatar`) only
  // when it does not hold them, checks them (a picture, at most
  // [friendImageMaxBytes], hashing to the key) and only then puts the key
  // in the member's state. Guests fetch each other's and the host's from
  // `/avatar/<token>/<key>`, which serves only keys members announced.

  /// The host's avatars on disk (its own, and pictures kept from friends
  /// and earlier rooms), by key; null: none kept.
  final Future<Uint8List?> Function(String key)? readAvatar;

  /// Whether the picture kept under a key is this device's own. Without it a
  /// stranger could announce a friend's key and be shown with their face.
  final bool Function(String memberId, String key)? ownsAvatar;

  /// Keeps a guest's picture, once the guest is let in.
  final Future<void> Function(String key, Uint8List bytes)? keepAvatar;

  /// Whether the host refuses this device, whatever the room's settings say.
  final bool Function(String id)? isBlocked;

  /// How long the host waits for a guest's picture before going on
  /// without it (initials).
  final Duration avatarTimeout;

  // ── Limits on strangers ──────────────────────────────────────────────
  // Anyone on the network can open a socket, and a key costs nothing to
  // mint. Without bounds a loop could hold hundreds of sockets in the
  // handshake and fill the host's screen with join requests.

  /// Sockets still in the handshake (not let in yet), from one address and
  /// in all. Past either, a new socket is refused (`tooMany`) at once.
  static const maxHandshakesPerAddress = 4;
  static const maxHandshakes = 32;

  /// Join requests waiting for the host's answer, from one address and in
  /// all.
  static const maxJoinRequestsPerAddress = 2;
  static const maxJoinRequests = 8;

  /// Addresses whose failed attempts are remembered (oldest out first).
  static const maxFailureAddresses = 256;

  final Map<String, int> _handshakes = {};
  final Map<String, int> _joinRequests = {};

  /// Each handshake is a signature made and one checked, on this isolate.
  static const maxHandshakesPerMinute = 60;
  final _rate = RateLimit(
    most: maxHandshakesPerMinute,
    window: const Duration(minutes: 1),
  );

  static bool _over(
    Map<String, int> counts,
    String address,
    int each,
    int all,
  ) =>
      (counts[address] ?? 0) >= each ||
      counts.values.fold(0, (a, b) => a + b) >= all;

  static void _inc(Map<String, int> counts, String address) =>
      counts[address] = (counts[address] ?? 0) + 1;

  static void _dec(Map<String, int> counts, String address) {
    final n = (counts[address] ?? 0) - 1;
    if (n <= 0) {
      counts.remove(address);
    } else {
      counts[address] = n;
    }
  }

  /// Handshakes and join requests in progress, and addresses with failed
  /// attempts remembered. For tests.
  @visibleForTesting
  ({int handshakes, int joinRequests, int failureAddresses}) get debugCounts =>
      (
        handshakes: _handshakes.values.fold(0, (a, b) => a + b),
        joinRequests: _joinRequests.values.fold(0, (a, b) => a + b),
        failureAddresses: _failures.length,
      );

  RoomMember _host;
  String _name;
  RoomVisibility _visibility;
  List<RoomTrack> _queue = const [];
  RoomLibraryShare? _library;
  RoomClock _clock = const RoomClock();

  HttpServer? _http;
  final Stopwatch _clockWatch = Stopwatch();
  final Map<String, _Guest> _guests = {};
  final Map<String, List<DateTime>> _failures = {};

  /// Everyone let in since the room opened, with their latest permissions
  /// and their stream token: a guest whose connection drops comes back
  /// without being asked about, and the URLs its player already holds keep
  /// working through the gap.
  final Map<String, ({RoomPermissions permissions, String token})> _admitted =
      {};

  /// Item ids a guest may stream beyond the queue's (tracks the guests were
  /// shown: library pages, search results) and ids whose cover it may
  /// fetch. `/stream` and `/art` refuse any other id: with every id served, a
  /// member could pull the host's whole library, file by file, not only what
  /// the room plays. Insertion-ordered and bounded: the oldest go first.
  final Map<String, bool> _audioIds = {};
  final Map<String, bool> _artIds = {};

  /// How many ids each of those keeps.
  static const exposedLimit = 20000;

  /// Lets guests stream [itemIds] (and fetch their covers).
  void exposeAudio(Iterable<String> itemIds) {
    _remember(_audioIds, itemIds);
    _remember(_artIds, itemIds);
  }

  /// Lets guests fetch the covers of [ids] (albums, artists, playlists…).
  void exposeArt(Iterable<String> ids) => _remember(_artIds, ids);

  static void _remember(Map<String, bool> into, Iterable<String> ids) {
    for (final id in ids) {
      if (id.isEmpty) continue;
      into.remove(id);
      into[id] = true;
    }
    while (into.length > exposedLimit) {
      into.remove(into.keys.first);
    }
  }

  bool _mayStream(String itemId) => _audioIds.containsKey(itemId);

  bool _mayShowArt(String id) => _artIds.containsKey(id);

  /// The port actually bound (another one when [roomDefaultPort] is busy).
  int get port => _http?.port ?? 0;

  /// The host's monotonic clock, in milliseconds since the room opened.
  /// Every [RoomClock.hostMs] is on it.
  int get nowMs => _clockWatch.elapsedMilliseconds;

  /// Guests in the room, in the order they came in.
  List<RoomMember> get guests => [for (final g in _guests.values) g.member];

  RoomState get state => RoomState(
    name: _name,
    visibility: _visibility,
    members: [_host, ...guests],
    queue: _queue,
    library: _library,
  );

  Future<void> start({int port = roomDefaultPort}) async {
    _clockWatch.start();
    // Taken (another Flumael, or another app): any free port will do, the
    // invite carries it. No IPv6 on this host: IPv4 (see bindAnyAddress).
    _http = await bindAnyAddress(port);
    _http!.idleTimeout = const Duration(seconds: 30);
    _http!.listen(
      (req) => unawaited(_handle(req)),
      onError: (Object e, StackTrace s) =>
          ErrorReporter.report(e, s, source: 'room', context: 'http server'),
    );
    _heartbeat = Timer.periodic(const Duration(seconds: 10), (_) => _reap());
  }

  Timer? _heartbeat;

  bool _closed = false;

  /// The sockets of who is not in yet.
  final Set<WebSocket> _atTheDoor = {};

  /// Closes the room: every guest is told it ended, then sent away.
  Future<void> close() async {
    _closed = true;
    _heartbeat?.cancel();
    _syncNews?.cancel();
    for (final g in [..._guests.values]) {
      g.send('end', {'reason': RoomRejection.ended.name});
      await g.socket.close(WebSocketStatus.goingAway);
    }
    _guests.clear();
    for (final ws in [..._atTheDoor]) {
      unawaited(ws.close(WebSocketStatus.goingAway).catchError((_) {}));
    }
    await _http?.close(force: true);
    _http = null;
  }

  // ── State in ─────────────────────────────────────────────────────────

  /// The room's name, visibility, queue and the host's own member entry.
  /// Guests get the new state only if something they see changed.
  void setRoom({
    String? name,
    RoomVisibility? visibility,
    List<RoomTrack>? queue,
    RoomMember? host,
    RoomLibraryShare? library,
  }) {
    final before = state;
    if (library != null) _library = library;
    if (name != null) _name = name;
    if (visibility != null) _visibility = visibility;
    if (queue != null) {
      _queue = queue;
      // A track that leaves the queue stays streamable for a while: a
      // guest's player may still be reading the one it was playing.
      exposeAudio([for (final t in queue) t.itemId]);
      exposeArt([
        for (final t in queue) ...[?t.albumId, ?t.artistId],
      ]);
    }
    if (host != null) _host = host;
    if (state != before) _broadcastState();
  }

  /// Where the host's playhead is. Sent at once to everyone: a pause or a
  /// seek must reach the guests now, not at the next tick.
  void publishClock(RoomClock clock) {
    _clock = clock;
    final body = {'clock': clock.toJson()};
    for (final g in _guests.values) {
      g.send('clock', body);
    }
  }

  /// Changes what [memberId] may do.
  RoomPermissions? permissionsOf(String memberId) =>
      _guests[memberId]?.member.permissions;

  void setPermissions(String memberId, RoomPermissions permissions) {
    final g = _guests[memberId];
    if (g == null || g.member.permissions == permissions) return;
    g.member = g.member.copyWith(permissions: permissions);
    _admitted[memberId] = (permissions: permissions, token: g.token);
    _broadcastState();
    delegate.onMembersChanged();
  }

  /// Sends [memberId] away.
  Future<void> kick(String memberId) async {
    // Sent away means asked again next time, not let back in silently.
    _admitted.remove(memberId);
    final g = _guests.remove(memberId);
    if (g == null) return;
    g.send('end', {'reason': RoomRejection.kicked.name});
    await g.socket.close(WebSocketStatus.normalClosure);
    _broadcastState();
    delegate.onMembersChanged();
  }

  /// One state for all the reports that came in the meantime: a guest that
  /// changed its mind at every frame would have the room sent to everyone.
  static const Duration syncNewsEvery = Duration(seconds: 1);
  Timer? _syncNews;

  void _tellSync() {
    _syncNews = null;
    _broadcastState();
  }

  void _broadcastState() {
    final body = {'state': state.toJson()};
    for (final g in _guests.values) {
      g.send('state', body);
    }
  }

  // ── HTTP ─────────────────────────────────────────────────────────────

  Future<void> _handle(HttpRequest req) async {
    try {
      await _route(req);
    } catch (e, s) {
      // Once, and without the path: anybody on the network may ask, and it
      // holds a guest's token.
      ErrorReporter.reportOnce(e, s, source: 'room', key: 'http');
      try {
        req.response.statusCode = HttpStatus.internalServerError;
        await req.response.close();
      } catch (_) {
        // Headers already sent: the connection is what it is.
      }
    }
  }

  Future<void> _route(HttpRequest req) async {
    final List<String> segs;
    try {
      segs = req.uri.pathSegments;
    } catch (_) {
      // Not an address: `%FF` is not text.
      req.response.statusCode = HttpStatus.badRequest;
      await req.response.close();
      return;
    }
    if (segs.isEmpty) return _notFound(req);
    switch (segs.first) {
      case 'ws':
        if (WebSocketTransformer.isUpgradeRequest(req)) {
          final ws = await acceptWebSocket(
            req,
            maxFrameLength: roomMaxFrameLength,
          );
          return _onSocket(ws, req.connectionInfo?.remoteAddress);
        }
        return _notFound(req);
      case 'info':
        return _info(req);
      case 'stream':
        // /stream/<token>/<entry key>/<item id> — the key only makes each
        // queue entry's URL unique for the guest's player.
        if (segs.length < 4) return _notFound(req);
        if (!_validToken(segs[1])) return _forbidden(req);
        if (!_mayStream(segs[3])) return _forbidden(req);
        final audio = await delegate.openAudio(segs[3]);
        if (audio == null) return _notFound(req);
        return audio.serve(req);
      case 'avatar':
        // /avatar/<token>/<key> — a member's picture, by its key.
        if (segs.length < 3) return _notFound(req);
        if (!_validToken(segs[1])) return _forbidden(req);
        final key = segs[2];
        if (!isFriendImageKey(key)) return _notFound(req);
        if (!state.members.any((m) => m.avatarKey == key)) {
          return _forbidden(req);
        }
        final picture = await _avatarBytes(key);
        if (picture == null) return _notFound(req);
        final png = picture.isNotEmpty && picture[0] == 0x89;
        req.response.headers
          ..contentType = ContentType('image', png ? 'png' : 'jpeg')
          ..contentLength = picture.length
          ..set(HttpHeaders.cacheControlHeader, 'max-age=86400');
        req.response.add(picture);
        return req.response.close();
      case 'art':
        if (segs.length < 3) return _notFound(req);
        if (!_validToken(segs[1])) return _forbidden(req);
        // Forbidden, not "not found": a guest's artwork cache memoises a
        // 404 as "no cover" for a week, and a 403 only as a passing miss.
        if (!_mayShowArt(segs[2])) return _forbidden(req);
        final album = req.uri.queryParameters['album'];
        final bytes = await delegate.artwork(
          segs[2],
          album != null && _mayShowArt(album) ? album : null,
        );
        if (bytes == null) return _notFound(req);
        req.response.headers
          ..contentType = ContentType('image', 'jpeg')
          ..set(HttpHeaders.cacheControlHeader, 'max-age=86400');
        req.response.add(bytes);
        return req.response.close();
    }
    return _notFound(req);
  }

  /// [key]'s picture: a guest's from memory, the host's from its store.
  Future<Uint8List?> _avatarBytes(String key) async {
    for (final g in _guests.values) {
      if (g.member.avatarKey == key && g.avatar != null) return g.avatar;
    }
    if (_host.avatarKey != key) return null;
    try {
      return await readAvatar?.call(key);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'room',
        key: 'avatar-read',
        context: 'reading the host picture',
      );
      return null;
    }
  }

  bool _validToken(String token) =>
      _admitted.values.any((a) => a.token == token);

  /// What the join list shows before anyone connects: who hosts, how many
  /// are in, and — for an open room only — what is playing.
  Future<void> _info(HttpRequest req) async {
    String? title;
    if (_visibility == RoomVisibility.visible) {
      for (final t in _queue) {
        if (t.key == _clock.current) title = t.title;
      }
    }
    req.response.headers.contentType = ContentType.json;
    req.response.write(
      jsonEncode({
        'v': roomProtocolVersion,
        'name': _name,
        'host': {
          'n': _host.name,
          'col': _host.color,
          'id': identity.id,
          // The key only: a device that already holds the picture (a
          // friend's) shows it in the join list; no bytes without a token.
          'av': ?_host.avatarKey,
        },
        'vis': _visibility.wire,
        'count': _guests.length + 1,
        'track': ?title,
      }),
    );
    await req.response.close();
  }

  Future<void> _notFound(HttpRequest req) async {
    req.response.statusCode = HttpStatus.notFound;
    await req.response.close();
  }

  Future<void> _forbidden(HttpRequest req) async {
    req.response.statusCode = HttpStatus.forbidden;
    await req.response.close();
  }

  // ── WebSocket ────────────────────────────────────────────────────────

  Future<void> _onSocket(WebSocket ws, InternetAddress? remote) async {
    if (_closed) {
      unawaited(ws.close(WebSocketStatus.goingAway).catchError((_) {}));
      return;
    }
    final address = remote?.address ?? '?';
    if (_over(_handshakes, address, maxHandshakesPerAddress, maxHandshakes) ||
        !_rate.take(address)) {
      ws.add(encodeRoomFrame('reject', {'reason': RoomRejection.tooMany.name}));
      unawaited(ws.close(WebSocketStatus.policyViolation).catchError((_) {}));
      return;
    }
    _inc(_handshakes, address);
    _atTheDoor.add(ws);
    try {
      await _handshake(ws, address);
    } catch (e, s) {
      // Counted no more once this returns, so it must not stay open.
      unawaited(ws.close(WebSocketStatus.policyViolation).catchError((_) {}));
      ErrorReporter.reportOnce(e, s, source: 'room', key: 'handshake');
    } finally {
      _atTheDoor.remove(ws);
      _dec(_handshakes, address);
    }
  }

  Future<void> _handshake(WebSocket ws, String address) async {
    ws.pingInterval = const Duration(seconds: 15);
    void refusePlainly(RoomRejection reason) {
      ws.add(encodeRoomFrame('reject', {'reason': reason.name}));
      unawaited(ws.close(WebSocketStatus.policyViolation).catchError((_) {}));
    }

    if (_tooManyFailures(address)) return refusePlainly(RoomRejection.tooMany);

    final SecureChannel channel;
    try {
      channel = await SecureChannel.establish(
        ws,
        identity: identity,
        initiator: false,
        version: roomProtocolVersion,
        timeout: helloTimeout,
      );
    } on SecureChannelFailed catch (e) {
      switch (e.reason) {
        case SecureChannelFailure.version:
          refusePlainly(RoomRejection.version);
        case SecureChannelFailure.proof:
          _fail(address);
          refusePlainly(RoomRejection.identity);
        case SecureChannelFailure.closed:
          await ws.close().catchError((_) {});
      }
      return;
    }

    final hello = Completer<Map<String, dynamic>?>();
    final avatarReply = Completer<Map<String, dynamic>?>();
    _Guest? guest;
    RoomJoinRequest? pending;

    late final StreamSubscription<dynamic> sub;
    sub = channel.messages.listen(
      (frame) {
        if (guest == null) {
          if (frame.type == 'join' && !hello.isCompleted) {
            hello.complete(frame.body);
          } else if (frame.type == 'avatar' && !avatarReply.isCompleted) {
            // One answer: the first, whatever it holds.
            avatarReply.complete(frame.body);
          }
          return;
        }
        try {
          _onFrame(guest, frame.type, frame.body);
        } catch (e, s) {
          // A frame of another shape than the protocol's: that one is lost.
          ErrorReporter.reportOnce(e, s, source: 'room', key: 'frame');
        }
      },
      onDone: () {
        if (!hello.isCompleted) hello.complete(null);
        if (!avatarReply.isCompleted) avatarReply.complete(null);
        if (pending != null && !pending._withdrawn.isCompleted) {
          pending._withdrawn.complete();
        }
        final g = guest;
        if (g != null && identical(_guests[g.member.id], g)) {
          _guests.remove(g.member.id);
          _broadcastState();
          delegate.onMembersChanged();
        }
      },
      onError: (Object _) {},
      cancelOnError: false,
    );

    void refuse(RoomRejection reason) {
      channel.send('reject', {'reason': reason.name});
      unawaited(channel.close(WebSocketStatus.policyViolation));
    }

    final body = await hello.future.timeout(
      helloTimeout,
      onTimeout: () => null,
    );
    if (body == null) {
      await sub.cancel();
      await channel.close();
      return;
    }

    // A stranger's words: whatever is not text is none.
    String said(String field) =>
        body[field] is String ? body[field] as String : '';

    final key = channel.peerKey;
    final id = roomMemberId(key);
    if (_visibility == RoomVisibility.codeOnly &&
        normalizeRoomCode(said('code')) != code) {
      _fail(address);
      return refuse(RoomRejection.code);
    }

    // Blocked: the same words as for anyone the host says no to.
    if (isBlocked?.call(id) ?? false) {
      channel.send('pending');
      return refuse(RoomRejection.declined);
    }

    final again = _admitted[id];
    if (again == null &&
        _over(
          _joinRequests,
          address,
          maxJoinRequestsPerAddress,
          maxJoinRequests,
        )) {
      return refuse(RoomRejection.tooMany);
    }
    if (again == null) {
      _inc(_joinRequests, address);
      channel.send('pending');
    }
    final RoomJoinRequest request;
    final RoomAdmission decision;
    var freshAvatar = false;
    try {
      final announced = isFriendImageKey(body['av'])
          ? body['av'] as String
          : null;
      final picture = await _avatarOf(
        channel,
        id,
        announced,
        avatarReply.future,
      );
      freshAvatar = picture?.fresh ?? false;
      request = RoomJoinRequest(
        id: id,
        publicKey: key,
        name: clipText(said('name'), 40),
        color:
            (body['col'] is int ? body['col'] as int : 0) %
            roomAvatarPaletteSize,
        device: clipText(said('dev'), 40),
        address: address,
        avatarKey: picture == null ? null : announced,
        avatar: picture?.bytes,
      );
      if (again != null) {
        // Back after a dropped connection: it was let in already, with
        // these permissions — asking the host a second time would be
        // absurd. As it stands now: while its picture was waited for, the
        // host may have sent it away or changed what it may do.
        final now = _admitted[id];
        decision = now == null
            ? const RoomTurnAway(RoomRejection.kicked)
            : RoomAdmit(now.permissions);
      } else {
        pending = request;
        // Unanswered for too long: off the host's screen, and the guest is
        // told no.
        final expiry = Timer(admitTimeout, () {
          if (!request._withdrawn.isCompleted) request._withdrawn.complete();
        });
        try {
          decision = await Future.any([
            delegate.admit(request),
            request.withdrawn.then(
              (_) => const RoomTurnAway(RoomRejection.declined),
            ),
          ]);
        } catch (e, s) {
          ErrorReporter.report(e, s, source: 'room', context: 'admit');
          return refuse(RoomRejection.declined);
        } finally {
          expiry.cancel();
        }
        pending = null;
      }
    } finally {
      if (again == null) _dec(_joinRequests, address);
    }
    if (channel.closeCode != null) return;
    // Withdrawn with the socket still open: the request expired.
    if (request._withdrawn.isCompleted) return refuse(RoomRejection.declined);
    if (_closed) return refuse(RoomRejection.ended);
    if (isBlocked?.call(id) ?? false) return refuse(RoomRejection.declined);
    switch (decision) {
      case RoomTurnAway(:final reason):
        return refuse(reason);
      case RoomAdmit(:final permissions):
        // The same device again (a reconnect): the new socket replaces the
        // old one, which may not have noticed it is gone yet.
        final previous = _guests.remove(id);
        if (previous != null) {
          unawaited(previous.socket.close());
        }
        final g = _Guest(
          socket: channel,
          token: _admitted[id]?.token ?? _hex(_randomBytes(18)),
          member: RoomMember(
            id: id,
            name: request.name,
            color: request.color,
            device: request.device,
            permissions: permissions,
            avatarKey: request.avatarKey,
          ),
          avatar: request.avatar,
        );
        final picture = request.avatar;
        final pictureKey = request.avatarKey;
        if (freshAvatar && picture != null && pictureKey != null) {
          unawaited(_keep(pictureKey, picture));
        }
        guest = g;
        _guests[id] = g;
        _admitted[id] = (permissions: permissions, token: g.token);
        g.send('welcome', {
          'you': id,
          'token': g.token,
          'state': state.toJson(),
          'clock': _clock.toJson(),
          'now': nowMs,
        });
        _broadcastState();
        delegate.onMembersChanged();
    }
  }

  /// [key]'s picture for a guest that announced it: from the host's store if
  /// it is that guest's ([ownsAvatar]),
  /// else asked of the guest once (`avatarReq`) and checked. `fresh`: it
  /// came over the wire (kept on disk if the guest is let in).
  Future<({Uint8List bytes, bool fresh})?> _avatarOf(
    SecureChannel channel,
    String memberId,
    String? key,
    Future<Map<String, dynamic>?> reply,
  ) async {
    if (key == null) return null;
    try {
      final kept = ownsAvatar?.call(memberId, key) ?? true
          ? await readAvatar?.call(key)
          : null;
      if (kept != null) return (bytes: kept, fresh: false);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'room',
        key: 'avatar-read',
        context: 'reading a kept picture',
      );
    }
    if (channel.closeCode != null) return null;
    channel.send('avatarReq', {'key': key});
    final body = await reply.timeout(avatarTimeout, onTimeout: () => null);
    if (body == null || body['key'] != key) return null;
    final bytes = decodeFriendAvatar(key, body['b64']);
    return bytes == null ? null : (bytes: bytes, fresh: true);
  }

  Future<void> _keep(String key, Uint8List bytes) async {
    try {
      await keepAvatar?.call(key, bytes);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'room',
        key: 'avatar-keep',
        context: 'keeping a guest picture',
      );
    }
  }

  void _onFrame(_Guest g, String type, Map<String, dynamic> body) {
    g.lastSeen = DateTime.now();
    switch (type) {
      case 'ping':
        g.send('pong', {'c': body['c'], 'h': nowMs});
      case 'do':
        final intent = RoomIntent.fromJson(body);
        if (intent == null) return;
        // The guest's controls are disabled when it may not; the host
        // checks anyway.
        if (!intent.allowedBy(g.member.permissions)) return;
        delegate.onIntent(g.member.id, intent);
      case 'req':
        final id = body['id'];
        final op = body['op'];
        if (op is! String) return;
        final args = body['args'] is Map
            ? Map<String, dynamic>.from(body['args'] as Map)
            : <String, dynamic>{};
        unawaited(
          // `sync`: a delegate that throws before its first await answers
          // "failed" like any other, instead of escaping into the socket.
          Future<Object?>.sync(
            () => delegate.onRequest(g.member.id, op, args),
          ).then(
            (data) => g.send('res', {'id': id, 'ok': true, 'data': data}),
            onError: (Object e, StackTrace s) {
              // A refusal is an answer, not a failure of the host.
              if (e is! RoomRequestRefused) {
                ErrorReporter.reportOnce(e, s, source: 'room', key: 'request');
              }
              g.send('res', {
                'id': id,
                'ok': false,
                'err': e is RoomRequestRefused
                    ? e.error.name
                    : RoomRequestError.failed.name,
              });
            },
          ),
        );
      case 'sync':
        final s = RoomSyncState.parse(body['s']);
        final off = (body['off'] as num?)?.round();
        if (s == g.member.sync && off == g.member.offsetMs) return;
        final news = s != g.member.sync;
        g.member = g.member.copyWith(sync: s, offsetMs: off);
        // How far off is for the host's screen. The guests hear only of who is
        // aligned and who is not.
        if (news) _syncNews ??= Timer(syncNewsEvery, _tellSync);
        delegate.onMembersChanged();
      case 'bye':
        unawaited(g.socket.close(WebSocketStatus.normalClosure));
    }
  }

  /// Drops guests that stopped talking (a laptop lid closed, a network
  /// gone): a guest pings every couple of seconds while it is connected.
  void _reap() {
    _pruneFailures();
    final cutoff = DateTime.now().subtract(const Duration(seconds: 35));
    for (final g in [..._guests.values]) {
      if (g.lastSeen.isBefore(cutoff)) {
        unawaited(g.socket.close(WebSocketStatus.goingAway));
      }
    }
  }

  // ── Attempts ─────────────────────────────────────────────────────────

  static const _maxFailures = 5;
  static const _failureWindow = Duration(minutes: 1);

  void _fail(String address) {
    // Re-inserted at the end, so the bound drops the address heard from
    // longest ago.
    final list = _failures.remove(address) ?? [];
    _failures[address] = list..add(DateTime.now());
    while (_failures.length > maxFailureAddresses) {
      _failures.remove(_failures.keys.first);
    }
  }

  /// Forgets attempts out of the window — and the addresses left with
  /// none, which would stay in the map for as long as the room is open.
  void _pruneFailures() {
    final cutoff = DateTime.now().subtract(_failureWindow);
    _failures.removeWhere((_, list) {
      list.removeWhere((t) => t.isBefore(cutoff));
      return list.isEmpty;
    });
  }

  @visibleForTesting
  void debugFail(String address) => _fail(address);

  @visibleForTesting
  void debugPruneFailures({Duration age = Duration.zero}) {
    if (age > Duration.zero) {
      for (final list in _failures.values) {
        for (var i = 0; i < list.length; i++) {
          list[i] = list[i].subtract(age);
        }
      }
    }
    _pruneFailures();
  }

  bool _tooManyFailures(String address) {
    final list = _failures[address];
    if (list == null) return false;
    final cutoff = DateTime.now().subtract(_failureWindow);
    list.removeWhere((t) => t.isBefore(cutoff));
    return list.length >= _maxFailures;
  }
}

class _Guest {
  _Guest({
    required this.socket,
    required this.token,
    required this.member,
    this.avatar,
  });
  final SecureChannel socket;
  final String token;
  RoomMember member;

  /// The picture [RoomMember.avatarKey] names, served on `/avatar`.
  final Uint8List? avatar;
  DateTime lastSeen = DateTime.now();

  void send(String type, [Map<String, dynamic>? body]) =>
      socket.send(type, body);
}

Uint8List _randomBytes(int n) {
  final rnd = math.Random.secure();
  return Uint8List.fromList(List<int>.generate(n, (_) => rnd.nextInt(256)));
}

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
