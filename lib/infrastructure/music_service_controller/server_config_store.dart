import 'dart:convert';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/storage/secure_credential_store.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The configured servers on disk: a blob in the preferences for what is not
/// secret, the platform keychain for passwords and tokens.
class ServerConfigStore {
  ServerConfigStore(this._prefs);

  final SharedPreferences _prefs;
  final _secrets = SecureCredentialStore();

  /// Plaintext secrets that were already in the prefs blob and that we could
  /// **not** move into the keychain (backend unavailable). Keyed by server id.
  ///
  /// [write] writes these back out verbatim. That is the one thing this
  /// class must not get wrong: the prefs blob is the user's only copy of
  /// those values, so dropping them because the keyring happened to be locked
  /// would log every existing user out permanently. Nothing else can ever put
  /// a secret into this map — a fresh login that can't reach the keychain
  /// lives in memory for the session and is then gone.
  final Map<String, ServerSecrets> _unmigratedSecrets =
      <String, ServerSecrets>{};

  static const prefKey = 'music_service_config';

  /// The configuration as it was saved, secrets included; empty when there
  /// is none.
  Future<MusicServiceControllerState> load() async {
    final configJson = _prefs.getString(prefKey);
    if (configJson != null) {
      final config = jsonDecode(configJson) as Map<String, dynamic>;
      final deviceId = config['deviceId'];

      final List<MusicServer> servers = [];
      bool needsRewrite = false;
      if (config['servers'] != null) {
        final List<dynamic> serversList = config['servers'] as List<dynamic>;
        for (final dynamic raw in serversList) {
          final entry = raw as Map<String, dynamic>;
          final (server, migrated) = await _hydrateServer(entry);
          servers.add(server);
          needsRewrite = needsRewrite || migrated;
        }
      }

      MusicServer? currentServer;
      final currentServerId = config['currentServerId'];
      if (currentServerId != null) {
        currentServer = servers
            .where((s) => s.id == currentServerId)
            .firstOrNull;
      }

      // A saved null is no server in use: it stays so until one is chosen.
      // Without the key, or with one that names nothing, the first is.
      final disconnected =
          currentServerId == null && config.containsKey('currentServerId');
      if (currentServer == null && !disconnected && servers.isNotEmpty) {
        currentServer = servers.first;
      }

      final loaded = MusicServiceControllerState(
        servers: servers,
        currentServer: currentServer,
        deviceId: deviceId as String?,
      );

      // At least one server carried plaintext secrets that are now in the
      // keychain — rewrite the blob without them. Done here rather than
      // waiting for the next config change so the plaintext is gone from
      // disk on the very launch that migrates it.
      if (needsRewrite) {
        await write(() => loaded);
      }

      return loaded;
    }
    return const MusicServiceControllerState();
  }

  /// Builds a [MusicServer] out of one raw prefs entry, hydrating its
  /// password/token from the keychain and migrating any plaintext copy that
  /// is still sitting in [entry].
  ///
  /// Returns the server plus whether the prefs blob now needs rewriting
  /// (i.e. plaintext was found *and* successfully migrated).
  ///
  /// Precedence is keychain-first: after a completed migration the plaintext
  /// is gone, so anything still in [entry] is at best a duplicate and at
  /// worst a token that was rotated after the migration.
  Future<(MusicServer, bool)> _hydrateServer(Map<String, dynamic> entry) async {
    // `MusicServer.fromJson` ignores these two by design, so read them off
    // the raw map. Anything here predates this migration.
    final legacy = ServerSecrets(
      password: entry['password'] as String?,
      token: entry['token'] as String?,
    );

    final bare = MusicServer.fromJson(entry);
    final stored = await _secrets.read(bare.id);
    final effective = legacy.merge(stored);
    final server = bare.copyWith(
      password: effective.password,
      token: effective.token,
    );

    if (legacy.isEmpty) {
      // Fresh install, or any launch after the migration already ran.
      return (server, false);
    }

    if (await _secrets.save(bare.id, effective)) {
      _unmigratedSecrets.remove(bare.id);
      debugPrint(
        'MusicServiceController: migrated plaintext credentials for '
        'server ${bare.id} into secure storage',
      );
      return (server, true);
    }

    // Keychain unavailable. Leave the plaintext exactly where it is — it is
    // the only copy — and try again on the next launch or config write.
    _unmigratedSecrets[bare.id] = legacy;
    debugPrint(
      'MusicServiceController: could not migrate credentials for server '
      '${bare.id} into secure storage; leaving the existing entry in place '
      'and retrying later',
    );
    return (server, false);
  }

  /// Pushes the secrets into the keychain, then writes the blob without them.
  ///
  /// [current] is read again after every wait: a save that started earlier
  /// must not put back what has changed since.
  Future<void> write(MusicServiceControllerState Function() current) =>
      _inTurn(() => _write(current));

  Future<void> _last = Future.value();

  /// One at a time: a secret still on its way to the keychain must not land
  /// after [forget].
  Future<void> _inTurn(Future<void> Function() body) {
    final next = _last.then((_) => body());
    _last = next.then((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> _write(MusicServiceControllerState Function() current) async {
    // Keychain first: a `save` that succeeds here clears the server out of
    // `_unmigratedSecrets`, which is what stops the plaintext from being
    // written back out below.
    for (final id in [for (final s in current().servers) s.id]) {
      final server = current().servers.where((s) => s.id == id).firstOrNull;
      if (server != null) await _persistSecrets(server);
    }

    final state = current();
    final config = {
      'deviceId': state.deviceId,
      'servers': state.servers.map(_serverToPrefsJson).toList(),
      'currentServerId': state.currentServer?.id,
    };
    await _prefs.setString(prefKey, jsonEncode(config));
  }

  /// Writes [server]'s secrets to the keychain if they changed.
  ///
  /// Null fields are never written — see [SecureCredentialStore.save]. This
  /// doubles as the retry path for a migration that failed at startup.
  Future<void> _persistSecrets(MusicServer server) async {
    final secrets = ServerSecrets(
      password: server.password,
      token: server.token,
    );
    if (secrets.isEmpty) return;
    if (await _secrets.save(server.id, secrets)) {
      _unmigratedSecrets.remove(server.id);
    }
  }

  /// `MusicServer.toJson` does not emit `password`/`token`. The only thing
  /// that can put them back is [_unmigratedSecrets] — plaintext that was
  /// already in this file and that the keychain refused to take.
  Map<String, dynamic> _serverToPrefsJson(MusicServer server) {
    final json = server.toJson();
    final stranded = _unmigratedSecrets[server.id];
    if (stranded == null) return json;
    if (stranded.password != null) json['password'] = stranded.password;
    if (stranded.token != null) json['token'] = stranded.token;
    return json;
  }

  /// Drops the stored token of [id], which belongs to an account no longer
  /// signed in there. The password stays.
  Future<void> forgetToken(String id) => _inTurn(() async {
    final stranded = _unmigratedSecrets[id];
    if (stranded != null) {
      _unmigratedSecrets[id] = ServerSecrets(password: stranded.password);
    }
    await _secrets.deleteToken(id);
  });

  /// Drops the password and the token of a server that was removed, with any
  /// un-migrated plaintext copy: the rewritten blob must not bring back a
  /// credential of a server that no longer exists. A locked keyring leaves an
  /// orphan entry rather than blocking the removal; it is inert without the
  /// server's configuration.
  Future<void> forget(String id) => _inTurn(() async {
    _unmigratedSecrets.remove(id);
    await _secrets.delete(id);
  });
}
