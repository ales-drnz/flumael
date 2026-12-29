import 'package:flumael/infrastructure/storage/app_secure_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The secret half of a configured server: the account password and the
/// session access token.
///
/// Everything else about a server (id, name, url, type, username, libraryId,
/// userId) is ordinary configuration and stays in the SharedPreferences blob.
/// These two never do — see [SecureCredentialStore].
@immutable
class ServerSecrets {
  const ServerSecrets({this.password, this.token});

  final String? password;
  final String? token;

  bool get isEmpty => password == null && token == null;

  ServerSecrets merge(ServerSecrets other) => ServerSecrets(
    password: other.password ?? password,
    token: other.token ?? token,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServerSecrets &&
          other.password == password &&
          other.token == token;

  @override
  int get hashCode => Object.hash(password, token);

  /// Deliberately redacted — these objects travel through `debugPrint` and
  /// Riverpod's provider-name formatting.
  @override
  String toString() =>
      'ServerSecrets(password: ${password == null ? 'null' : '<redacted>'}, '
      'token: ${token == null ? 'null' : '<redacted>'})';
}

/// Per-server passwords and access tokens, held in the platform keychain
/// (libsecret on Linux, DPAPI on Windows, Keychain on iOS/macOS,
/// the Keystore on Android).
///
/// ## Failure policy
///
/// Every platform call is wrapped. A failure — libsecret not installed, no
/// D-Bus session, keyring locked, plugin missing under `flutter test` —
/// degrades to **"there is no stored credential"**, never to an exception
/// escaping into app bootstrap and never to a plaintext fallback. The caller
/// then behaves exactly as it does for a server that was never logged in:
/// it asks the user to sign in again.
///
/// ## Non-destructive writes
///
/// [save] only ever *sets* non-null values; a null field leaves whatever is
/// in the keychain alone. Clearing is [delete]'s job alone. This is not
/// fussiness: [save] is called from the controller's save-config choke point
/// with whatever the in-memory model holds, and a transient read failure at
/// startup leaves that model with null secrets. Writing those nulls through
/// would delete the user's only copy of their token on the next unrelated
/// settings change.
class SecureCredentialStore {
  SecureCredentialStore({FlutterSecureStorage? storage})
    : _storage = storage ?? appSecureStorage;

  final FlutterSecureStorage _storage;

  /// What we believe is currently in the keychain, so the many [save] calls
  /// made by unrelated config writes don't spend a platform round trip each.
  /// An entry is dropped whenever a call fails, so the next attempt really
  /// hits the platform.
  final Map<String, ServerSecrets> _mirror = <String, ServerSecrets>{};

  bool _loggedUnavailable = false;

  /// True once any platform call has failed in this session. Later attempts
  /// are made all the same: a locked keyring can be unlocked while the app is
  /// running.
  @visibleForTesting
  bool get backendUnavailable => _loggedUnavailable;

  static const String _prefix = 'flumael_server_';

  static String _passwordKey(String serverId) => '$_prefix${serverId}_password';

  static String _tokenKey(String serverId) => '$_prefix${serverId}_token';

  /// Reads both secrets for [serverId]. Returns an empty [ServerSecrets] if
  /// nothing is stored **or** if the platform backend is unavailable.
  Future<ServerSecrets> read(String serverId) async {
    try {
      final String? password = await _storage.read(key: _passwordKey(serverId));
      final String? token = await _storage.read(key: _tokenKey(serverId));
      final secrets = ServerSecrets(password: password, token: token);
      _mirror[serverId] = secrets;
      return secrets;
    } catch (e) {
      _mirror.remove(serverId);
      _note('read', serverId, e);
      return const ServerSecrets();
    }
  }

  /// Stores the non-null fields of [secrets] for [serverId].
  ///
  /// Returns `true` when the keychain is known to hold them afterwards
  /// (including the no-op case where it already did). Returns `false` when
  /// the backend refused — the caller must treat the secret as *not*
  /// persisted and must not delete any other copy it may still have.
  Future<bool> save(String serverId, ServerSecrets secrets) async {
    final ServerSecrets? known = _mirror[serverId];
    final pending = <String, String>{};
    if (secrets.password != null && known?.password != secrets.password) {
      pending[_passwordKey(serverId)] = secrets.password!;
    }
    if (secrets.token != null && known?.token != secrets.token) {
      pending[_tokenKey(serverId)] = secrets.token!;
    }
    if (pending.isEmpty) {
      // Nothing to do. That is only a success if we actually know the
      // keychain's contents — otherwise a caller with no secrets to write
      // would get an undeserved "yes, it's stored".
      return known != null || secrets.isEmpty;
    }

    try {
      for (final MapEntry<String, String> entry in pending.entries) {
        await _storage.write(key: entry.key, value: entry.value);
      }
      _mirror[serverId] = (known ?? const ServerSecrets()).merge(secrets);
      return true;
    } catch (e) {
      _mirror.remove(serverId);
      _note('write', serverId, e);
      return false;
    }
  }

  /// Removes the token for [serverId] and keeps the password: the account
  /// it belongs to is no longer the one signed in.
  Future<void> deleteToken(String serverId) async {
    final known = _mirror.remove(serverId);
    try {
      await _storage.delete(key: _tokenKey(serverId));
      if (known != null) {
        _mirror[serverId] = ServerSecrets(password: known.password);
      }
    } catch (e) {
      _note('delete', serverId, e);
    }
  }

  /// Removes both secrets for [serverId]. Called when a server is removed
  /// from the configuration.
  Future<void> delete(String serverId) async {
    _mirror.remove(serverId);
    try {
      await _storage.delete(key: _passwordKey(serverId));
      await _storage.delete(key: _tokenKey(serverId));
    } catch (e) {
      _note('delete', serverId, e);
    }
  }

  /// The keychain entries of [serverId].
  static List<String> keysOf(String serverId) => [
    _passwordKey(serverId),
    _tokenKey(serverId),
  ];

  void _note(String op, String serverId, Object error) {
    if (!_loggedUnavailable) {
      _loggedUnavailable = true;
      debugPrint(
        'SecureCredentialStore: secure storage backend unavailable '
        '($op failed for $serverId: $error). Stored server credentials '
        'cannot be read or written this session; affected servers will ask '
        'you to sign in again. Credentials are NOT written in plaintext.',
      );
      return;
    }
    debugPrint('SecureCredentialStore: $op failed for $serverId: $error');
  }
}
