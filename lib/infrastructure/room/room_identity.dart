import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/storage/app_secure_storage.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Who this installation is, to the rooms it hosts or joins.
///
/// An Ed25519 key pair made on first use and kept in the platform keychain
/// (beside the server credentials, never in the prefs blob). Identity is
/// the key, never the address: the same friend has one IP on the LAN and
/// another over a virtual network, DHCP hands addresses around, and anyone
/// on a shared network can take one. Every connection proves possession of the
/// key (`SecureChannel`).
///
/// The name and colour are labels the user picks; anyone can call
/// themselves "Marco". The fingerprint ([roomFingerprint]) is what tells
/// two Marcos apart.
class RoomIdentity {
  RoomIdentity._(this._keyPair, this.publicKey, {required this.persistent});

  final SimpleKeyPair _keyPair;

  /// The 32-byte Ed25519 public key.
  final Uint8List publicKey;

  /// False when the keychain could not be used: the key lives only until
  /// the app quits, and remembered devices will not recognise it next time.
  final bool persistent;

  static final Ed25519 _algorithm = Ed25519();

  /// The keychain entry holding the 32-byte seed, base64.
  static const String storageKey = 'flumael_room_identity_seed';

  /// This device's id in every room: see [roomMemberId].
  String get id => roomMemberId(publicKey);

  /// The base64 public key as it travels in a `hello`.
  String get publicKeyBase64 => base64Encode(publicKey);

  /// Loads the key from the keychain, making it on first use.
  static Future<RoomIdentity> load({FlutterSecureStorage? storage}) async {
    final store = storage ?? appSecureStorage;
    try {
      final saved = await store.read(key: storageKey);
      if (saved != null) {
        final seed = base64Decode(saved);
        if (seed.length == 32) return await _fromSeed(seed, persistent: true);
      }
      final seed = _randomSeed();
      await store.write(key: storageKey, value: base64Encode(seed));
      return await _fromSeed(seed, persistent: true);
    } catch (e, s) {
      // libsecret locked, no keyring daemon, … A room still works with a
      // key for this run; only "remember this device" will not carry over.
      ErrorReporter.report(e, s, source: 'room', context: 'identity keychain');
      return _fromSeed(_randomSeed(), persistent: false);
    }
  }

  /// A throwaway identity (tests, and the fallback above).
  static Future<RoomIdentity> ephemeral() =>
      _fromSeed(_randomSeed(), persistent: false);

  static Future<RoomIdentity> _fromSeed(
    List<int> seed, {
    required bool persistent,
  }) async {
    final pair = await _algorithm.newKeyPairFromSeed(seed);
    final pub = await pair.extractPublicKey();
    return RoomIdentity._(
      pair,
      Uint8List.fromList(pub.bytes),
      persistent: persistent,
    );
  }

  static List<int> _randomSeed() {
    final rnd = math.Random.secure();
    return List<int>.generate(32, (_) => rnd.nextInt(256));
  }

  /// Signs [message] with this device's key.
  Future<Uint8List> sign(List<int> message) async {
    final sig = await _algorithm.sign(message, keyPair: _keyPair);
    return Uint8List.fromList(sig.bytes);
  }

  /// Whether [signature] over [message] was made by [publicKey].
  static Future<bool> verify({
    required List<int> publicKey,
    required List<int> message,
    required List<int> signature,
  }) async {
    if (publicKey.length != 32 || signature.length != 64) return false;
    try {
      return await _algorithm.verify(
        message,
        signature: Signature(
          signature,
          publicKey: SimplePublicKey(publicKey, type: KeyPairType.ed25519),
        ),
      );
    } catch (_) {
      // A malformed key or signature is simply not a valid one.
      return false;
    }
  }
}

/// A device's id: the first 16 hex digits of the SHA-256 of its public key.
/// Short enough to log and to key maps by, long enough not to collide in
/// anyone's list of remembered devices.
String roomMemberId(List<int> publicKey) =>
    crypto.sha256.convert(publicKey).toString().substring(0, 16);

/// The shapes a fingerprint is drawn with (see `FingerprintSymbols`).
enum FingerprintShape {
  triangle,
  circle,
  wave,
  star,
  square,
  diamond,
  plus,
  moon,
}

/// A fingerprint symbol: a shape on one of the five avatar pastels.
typedef FingerprintSymbol = ({FingerprintShape shape, int color});

/// How many symbols a fingerprint has.
const int roomFingerprintLength = 8;

/// The symbols both screens show when a device asks to join, read off the
/// SHA-256 of its public key: 8 shapes × 5 colours eight times over, about
/// 42 bits. They are compared aloud ("yellow triangle, blue circle…"), which
/// is far easier than hex. A key is known to anyone who connects, so a
/// look-alike can be searched for beforehand: four symbols would take an
/// afternoon, eight millions of times that.
List<FingerprintSymbol> roomFingerprint(List<int> publicKey) {
  final digest = crypto.sha256.convert(publicKey).bytes;
  return [
    for (var i = 0; i < roomFingerprintLength; i++)
      (
        shape: FingerprintShape.values[digest[i * 2] % 8],
        color: digest[i * 2 + 1] % roomFingerprintColors,
      ),
  ];
}

/// A room's join code: six characters from an alphabet without the ones
/// people misread (0/O, 1/I/L). 31⁶ ≈ 890 million; the host also limits
/// attempts per address, so guessing one is not a strategy.
String newRoomCode([math.Random? random]) {
  const alphabet = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
  final rnd = random ?? math.Random.secure();
  return List.generate(6, (_) => alphabet[rnd.nextInt(alphabet.length)]).join();
}

/// [code] as typed — lowercase, spaces, dashes — in the form [newRoomCode]
/// makes.
String normalizeRoomCode(String code) =>
    code.toUpperCase().replaceAll(RegExp(r'[\s\-·]'), '');
