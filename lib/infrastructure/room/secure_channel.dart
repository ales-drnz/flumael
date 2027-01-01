import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';

/// One frame of a room or friends connection.
typedef ChannelFrame = ({String type, Map<String, dynamic> body});

/// Why a [SecureChannel] could not be set up.
enum SecureChannelFailure {
  /// The socket closed or timed out, or the peer speaks something else.
  closed,

  /// The peer speaks another version of the protocol.
  version,

  /// The peer did not prove the key it claims, or it is not the one
  /// expected.
  proof,
}

class SecureChannelFailed implements Exception {
  final SecureChannelFailure reason;

  /// What the peer sent instead of a `hello` (a host's `reject`).
  final ChannelFrame? frame;

  const SecureChannelFailed(this.reason, [this.frame]);

  @override
  String toString() => 'SecureChannelFailed(${reason.name})';
}

/// A WebSocket both ends of which proved who they are, and that nobody else
/// can read or write. Rooms and friends both run on it.
///
///   both → hello {v, key, eph, …}          (plain: an identity key, a fresh
///                                           X25519 key, the caller's extras)
///   both → auth  {sig}                     (plain)
///   both → one binary message per frame    (ChaCha20-Poly1305)
///
/// `sig` is the sender's Ed25519 signature over the hash of both hellos and
/// its own role. Signing only the nonce and key the peer names, before
/// knowing who the peer is, would let a third device ask B for the answer A
/// wants and be taken for B. Here a
/// signature names both keys, both fresh keys and which side made it, so it
/// is worth nothing on any other connection. The keys come from the X25519
/// exchange of those fresh keys, one per direction: a pipe in the middle
/// relays what it cannot read, and a captured session stays closed if an
/// identity key leaks later. Each direction counts its frames into the
/// nonce, so a frame replayed, dropped or reordered fails to decrypt, and a
/// frame that fails ends the connection.
class SecureChannel {
  SecureChannel._(
    this._ws,
    this._frames,
    this.peerKey,
    this.peerHello,
    this._sendKey,
    this._receiveKey,
    this._maxFrameLength,
  );

  final WebSocket _ws;
  final StreamIterator<dynamic> _frames;

  /// The Ed25519 key the peer proved it holds.
  final Uint8List peerKey;

  /// The peer's `hello`, extras included. Sent in the clear, but covered by
  /// the signatures: nobody changed it on the way.
  final Map<String, dynamic> peerHello;

  final SecretKeyData _sendKey;
  final SecretKeyData _receiveKey;
  final int _maxFrameLength;
  int _sent = 0;
  int _received = 0;

  static const _aead = DartChacha20.poly1305Aead();
  static const _macLength = 16;
  static const _label = 'flumael-channel-v2';

  /// The frames that arrive, decrypted. One listener. It ends when the
  /// socket closes or a frame does not decrypt, which also closes it.
  late final Stream<ChannelFrame> messages = _read();

  int? get closeCode => _ws.closeCode;

  /// Proves this device to the peer on [ws] and the peer to it. [initiator]
  /// is the side that opened the connection. With [expectedPeerId] any other
  /// device is refused, whatever it proves: that is what tells a room from
  /// someone pretending to be it. Throws [SecureChannelFailed], leaving [ws]
  /// open for the caller to say why and close.
  static Future<SecureChannel> establish(
    WebSocket ws, {
    required RoomIdentity identity,
    required bool initiator,
    required int version,
    Map<String, dynamic> extra = const {},
    String? expectedPeerId,
    Duration timeout = const Duration(seconds: 8),
    int maxFrameLength = roomMaxFrameLength,
  }) async {
    final frames = StreamIterator<dynamic>(ws);
    try {
      return await _establish(
        ws,
        frames,
        identity: identity,
        initiator: initiator,
        version: version,
        extra: extra,
        expectedPeerId: expectedPeerId,
        timeout: timeout,
        maxFrameLength: maxFrameLength,
      );
    } on SecureChannelFailed {
      unawaited(frames.cancel().catchError((_) {}));
      rethrow;
    }
  }

  static Future<SecureChannel> _establish(
    WebSocket ws,
    StreamIterator<dynamic> frames, {
    required RoomIdentity identity,
    required bool initiator,
    required int version,
    required Map<String, dynamic> extra,
    required String? expectedPeerId,
    required Duration timeout,
    required int maxFrameLength,
  }) async {
    Future<String> next() async {
      try {
        final more = await frames.moveNext().timeout(
          timeout,
          onTimeout: () => false,
        );
        if (more && frames.current is String) return frames.current as String;
      } catch (_) {
        // A socket error, an oversized frame among them: nobody to talk to.
      }
      throw const SecureChannelFailed(SecureChannelFailure.closed);
    }

    final x25519 = X25519();
    final ephemeral = await x25519.newKeyPair();
    final ephemeralPublic = await ephemeral.extractPublicKey();
    final myHello = encodeRoomFrame('hello', {
      ...extra,
      'v': version,
      'key': identity.publicKeyBase64,
      'eph': base64Encode(ephemeralPublic.bytes),
    });
    ws.add(myHello);

    final theirHello = await next();
    final hello = decodeRoomFrame(theirHello);
    if (hello == null) {
      throw const SecureChannelFailed(SecureChannelFailure.closed);
    }
    if (hello.type != 'hello') {
      throw SecureChannelFailed(SecureChannelFailure.closed, hello);
    }
    if (hello.body['v'] != version) {
      throw const SecureChannelFailed(SecureChannelFailure.version);
    }
    final Uint8List peerKey;
    final Uint8List peerEphemeral;
    try {
      peerKey = base64Decode(hello.body['key'] as String);
      peerEphemeral = base64Decode(hello.body['eph'] as String);
    } catch (_) {
      throw const SecureChannelFailed(SecureChannelFailure.proof);
    }
    final peerId = roomMemberId(peerKey);
    if (peerKey.length != 32 ||
        peerEphemeral.length != 32 ||
        peerId == identity.id ||
        (expectedPeerId != null && peerId != expectedPeerId)) {
      throw const SecureChannelFailed(SecureChannelFailure.proof);
    }

    final transcript = _transcript(
      initiator ? myHello : theirHello,
      initiator ? theirHello : myHello,
    );
    final sig = await identity.sign(_toSign(transcript, initiator: initiator));
    ws.add(encodeRoomFrame('auth', {'sig': base64Encode(sig)}));

    final auth = decodeRoomFrame(await next());
    final List<int> peerSig;
    try {
      if (auth?.type != 'auth') throw const FormatException();
      peerSig = base64Decode(auth!.body['sig'] as String);
    } catch (_) {
      throw const SecureChannelFailed(SecureChannelFailure.proof);
    }
    final proved = await RoomIdentity.verify(
      publicKey: peerKey,
      message: _toSign(transcript, initiator: !initiator),
      signature: peerSig,
    );
    if (!proved) throw const SecureChannelFailed(SecureChannelFailure.proof);

    final shared = await x25519.sharedSecretKey(
      keyPair: ephemeral,
      remotePublicKey: SimplePublicKey(peerEphemeral, type: KeyPairType.x25519),
    );
    final sharedBytes = await shared.extractBytes();
    // A low-order point from the peer: the secret is zero, whoever computes.
    if (sharedBytes.every((b) => b == 0)) {
      throw const SecureChannelFailed(SecureChannelFailure.proof);
    }
    final derived = await Hkdf(hmac: Hmac.sha256(), outputLength: 64).deriveKey(
      secretKey: SecretKey(sharedBytes),
      nonce: transcript,
      info: utf8.encode('$_label keys'),
    );
    final keys = await derived.extractBytes();
    final toResponder = SecretKeyData(keys.sublist(0, 32));
    final toInitiator = SecretKeyData(keys.sublist(32));
    return SecureChannel._(
      ws,
      frames,
      peerKey,
      hello.body,
      initiator ? toResponder : toInitiator,
      initiator ? toInitiator : toResponder,
      maxFrameLength,
    );
  }

  /// The hash of both hellos, as sent, each with its length, so nothing can
  /// move from one to the other.
  static List<int> _transcript(String initiator, String responder) {
    final a = utf8.encode(initiator);
    final b = utf8.encode(responder);
    return crypto.sha256.convert([
      ...utf8.encode(_label),
      ...(ByteData(8)
            ..setUint32(0, a.length)
            ..setUint32(4, b.length))
          .buffer
          .asUint8List(),
      ...a,
      ...b,
    ]).bytes;
  }

  static List<int> _toSign(List<int> transcript, {required bool initiator}) => [
    ...utf8.encode('$_label auth ${initiator ? 'initiator' : 'responder'}'),
    ...transcript,
  ];

  /// The 96-bit nonce of frame number [counter] of one direction. The keys
  /// are this connection's alone, so a counter never repeats under a key.
  static List<int> _nonce(int counter) {
    final nonce = ByteData(12)..setInt64(4, counter);
    return nonce.buffer.asUint8List();
  }

  /// Sends one frame. Nothing happens on a closed socket: the listener sees
  /// the close.
  void send(String type, [Map<String, dynamic>? body]) {
    if (_ws.closeCode != null) return;
    try {
      final box = _aead.encryptSync(
        utf8.encode(encodeRoomFrame(type, body)),
        secretKey: _sendKey,
        nonce: _nonce(_sent++),
      );
      _ws.add(box.concatenation(nonce: false));
    } catch (_) {
      // Closed under us.
    }
  }

  Stream<ChannelFrame> _read() async* {
    try {
      while (await _frames.moveNext()) {
        final raw = _frames.current;
        if (raw is! List<int> || raw.length < _macLength) return;
        final split = raw.length - _macLength;
        final clear = _aead.decryptSync(
          SecretBox(
            raw.sublist(0, split),
            nonce: _nonce(_received++),
            mac: Mac(raw.sublist(split)),
          ),
          secretKey: _receiveKey,
        );
        final frame = decodeRoomFrame(
          utf8.decode(clear),
          maxLength: _maxFrameLength,
        );
        if (frame != null) yield frame;
      }
    } catch (_) {
      // A socket error, or a frame that is not what was sent: both a close.
    } finally {
      unawaited(close());
    }
  }

  Future<void> close([int? code]) =>
      _ws.close(code).then<void>((_) {}).catchError((Object _) {});
}
