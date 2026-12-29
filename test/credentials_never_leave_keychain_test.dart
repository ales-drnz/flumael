// Server passwords and access tokens must never be written to
// `shared_preferences.json` — a world-readable plaintext file — and must never
// be interpolated into a debug string.
//
// A leak here costs more than a broken screen. The plaintext blob is readable
// by any process running as the user; a `toString` reaches `debugPrint` and,
// more durably, Riverpod's DevTools provider labels, because
// `serverPingProvider` is a family keyed on the whole `MusicServer`.
//
// Four separate mechanisms have to hold, and each fails silently on its own:
//
//   1. `@JsonKey(includeToJson: false)` — the secret never reaches the blob.
//   2. `@JsonKey(includeFromJson: false)` — a stale plaintext value in an
//      un-migrated blob cannot outrank the keychain. Dropping this one leaves
//      the app working perfectly, which is exactly the problem.
//   3. The hand-written, redacted `toString`, kept alive by
//      `@Freezed(toStringOverride: false)`. Delete that annotation argument
//      and freezed regenerates the leaky version on the next build_runner run
//      with no diff in this file at all.
//   4. `MusicServiceController`'s one-time migration, which moves any existing
//      plaintext into the keychain and rewrites the blob without it.
//
// The keychain is faked at the platform-channel boundary rather than by
// injecting a stub store: `MusicServiceController` constructs its
// `SecureCredentialStore` itself, so the channel is the only seam that lets
// the real controller run.

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart' as native;
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/storage/secure_credential_store.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/memory_path_provider.dart';

/// Distinctive enough that `contains` on the whole serialized blob is an
/// unambiguous answer. A value like `'password'` would match the key name.
const _password = 'zzsentinel-password-Sinceramente-9f3a';
const _token = 'zzsentinel-token-Bellissima-4c71';

const _serverId = 'aaaaaaaa-1111-4222-8333-444444444444';

/// The service factory switches on `server.type` and makes nothing for a type
/// it doesn't know — no Plex/Jellyfin client, no Samba/Local indexer. Same
/// trick as `music_service_controller_remove_server_test.dart`.
const _inertType = 'offline';

const _channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

/// In-memory stand-in for the platform keychain, plus a switch that makes
/// every call fail the way a locked keyring or a missing libsecret does.
class _FakeKeychain {
  final Map<String, String> values = <String, String>{};
  bool failing = false;
  int writes = 0;

  void install() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          if (failing) {
            throw PlatformException(
              code: 'Unavailable',
              message: 'no secret service',
            );
          }
          final args = (call.arguments as Map<Object?, Object?>?) ?? const {};
          final key = args['key'] as String?;
          switch (call.method) {
            case 'read':
              return values[key];
            case 'write':
              writes++;
              values[key!] = args['value']! as String;
              return null;
            case 'delete':
              values.remove(key);
              return null;
            case 'deleteAll':
              values.clear();
              return null;
            case 'containsKey':
              return values.containsKey(key);
            case 'readAll':
              return Map<Object?, Object?>.from(values);
            default:
              return null;
          }
        });
  }

  void remove() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  }
}

Map<String, dynamic> _prefsServer({bool withPlaintext = true}) =>
    <String, dynamic>{
      'id': _serverId,
      'name': 'Home',
      'url': 'http://example.invalid',
      'type': _inertType,
      'username': 'alex',
      'userId': 'user-1',
      if (withPlaintext) 'password': _password,
      if (withPlaintext) 'token': _token,
    };

void _seedPrefs({required bool withPlaintext}) {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'music_service_config': jsonEncode(<String, dynamic>{
      'deviceId': 'device-1',
      'servers': <Map<String, dynamic>>[
        _prefsServer(withPlaintext: withPlaintext),
      ],
      'currentServerId': _serverId,
    }),
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MusicServer serialization', () {
    const server = MusicServer(
      id: _serverId,
      name: 'Home',
      url: 'http://example.invalid',
      type: 'jellyfin',
      username: 'alex',
      password: _password,
      token: _token,
      userId: 'user-1',
      libraryId: 'lib-7',
    );

    test('toJson emits no password and no token key', () {
      final json = server.toJson();

      expect(json.containsKey('password'), isFalse);
      expect(json.containsKey('token'), isFalse);
      // Not merely absent as keys — absent as values, so a rename of the key
      // cannot slip the secret back into the blob under another name.
      expect(jsonEncode(json), isNot(contains(_password)));
      expect(jsonEncode(json), isNot(contains(_token)));
    });

    test('toJson still carries everything that is not a secret', () {
      final json = server.toJson();

      expect(json['id'], _serverId);
      expect(json['name'], 'Home');
      expect(json['url'], 'http://example.invalid');
      expect(json['type'], 'jellyfin');
      expect(json['username'], 'alex');
      expect(
        json['userId'],
        'user-1',
        reason:
            'an opaque account id, useless without the token — it stays '
            'in the blob so a keychain outage cannot strand a session',
      );
      expect(json['libraryId'], 'lib-7');
    });

    test('fromJson refuses plaintext secrets even when they are present', () {
      final restored = MusicServer.fromJson(<String, dynamic>{
        'id': _serverId,
        'name': 'Home',
        'url': 'http://example.invalid',
        'type': 'jellyfin',
        'password': _password,
        'token': _token,
      });

      expect(
        restored.password,
        isNull,
        reason:
            'includeFromJson: false is what stops a stale plaintext value in '
            'an un-migrated blob from outranking the keychain',
      );
      expect(restored.token, isNull);
    });

    test('a toJson/fromJson round trip loses the secrets and nothing else', () {
      final restored = MusicServer.fromJson(
        jsonDecode(jsonEncode(server.toJson())) as Map<String, dynamic>,
      );

      expect(restored.password, isNull);
      expect(restored.token, isNull);
      expect(restored, server.copyWith(password: null, token: null));
    });
  });

  group('MusicServer.toString', () {
    const server = MusicServer(
      id: _serverId,
      name: 'Home',
      url: 'http://example.invalid',
      type: 'jellyfin',
      username: 'alex',
      password: _password,
      token: _token,
    );

    test('omits the secret values', () {
      final rendered = server.toString();

      expect(
        rendered,
        isNot(contains(_password)),
        reason:
            'this string reaches debugPrint and Riverpod DevTools provider '
            'labels — serverPingProvider is a family keyed on the whole server',
      );
      expect(rendered, isNot(contains(_token)));
    });

    test('still names the server, so the debug output stays readable', () {
      final rendered = server.toString();

      expect(rendered, contains('Home'));
      expect(rendered, contains('http://example.invalid'));
      expect(rendered, contains(_serverId));
    });

    test('a copyWith result is redacted too', () {
      // freezed's generated `_MusicServer` is what `copyWith` returns; the
      // hand-written toString is only inherited because the class *extends*
      // the private constructor. A regression here shows up on copies first.
      expect(server.copyWith(name: 'Away').toString(), isNot(contains(_token)));
    });

    test('ServerSecrets.toString is redacted as well', () {
      const secrets = ServerSecrets(password: _password, token: _token);

      final rendered = secrets.toString();
      expect(rendered, isNot(contains(_password)));
      expect(rendered, isNot(contains(_token)));
      expect(rendered, contains('<redacted>'));
      expect(
        const ServerSecrets().toString(),
        isNot(contains('<redacted>')),
        reason: 'null is not a secret — showing it aids debugging',
      );
    });
  });

  group('SecureCredentialStore', () {
    late _FakeKeychain keychain;

    setUp(() {
      keychain = _FakeKeychain()..install();
    });

    tearDown(() => keychain.remove());

    test('round-trips both secrets', () async {
      final store = SecureCredentialStore();

      expect(
        await store.save(
          _serverId,
          const ServerSecrets(password: _password, token: _token),
        ),
        isTrue,
      );

      final read = await SecureCredentialStore().read(_serverId);
      expect(read.password, _password);
      expect(read.token, _token);
    });

    test('the stored keys are namespaced per server', () async {
      await SecureCredentialStore().save(
        _serverId,
        const ServerSecrets(password: _password),
      );

      expect(keychain.values.keys.single, contains(_serverId));
    });

    test('a null field never clears an existing value', () async {
      final store = SecureCredentialStore();
      await store.save(
        _serverId,
        const ServerSecrets(password: _password, token: _token),
      );

      // A transient read failure at startup leaves the in-memory model with
      // null secrets; the save-config choke point then calls through with
      // them. Writing those nulls would delete the user's only copy.
      await store.save(_serverId, const ServerSecrets(token: 'rotated'));

      final read = await SecureCredentialStore().read(_serverId);
      expect(read.password, _password);
      expect(read.token, 'rotated');
    });

    test('an unchanged save costs no platform write', () async {
      final store = SecureCredentialStore();
      await store.save(_serverId, const ServerSecrets(password: _password));
      final writesAfterFirst = keychain.writes;

      await store.save(_serverId, const ServerSecrets(password: _password));

      expect(keychain.writes, writesAfterFirst);
    });

    test('delete is the only thing that clears', () async {
      final store = SecureCredentialStore();
      await store.save(
        _serverId,
        const ServerSecrets(password: _password, token: _token),
      );

      await store.delete(_serverId);

      expect(keychain.values, isEmpty);
      expect((await store.read(_serverId)).isEmpty, isTrue);
    });

    group('when the backend is unavailable', () {
      setUp(() => keychain.failing = true);

      test('read degrades to "nothing stored" instead of throwing', () async {
        final store = SecureCredentialStore();

        final read = await store.read(_serverId);

        expect(read.isEmpty, isTrue);
        expect(store.backendUnavailable, isTrue);
      });

      test('save reports failure so the caller keeps its copy', () async {
        final store = SecureCredentialStore();

        expect(
          await store.save(
            _serverId,
            const ServerSecrets(password: _password, token: _token),
          ),
          isFalse,
          reason:
              'a false here is what makes the controller leave the existing '
              'plaintext in place rather than deleting the only copy',
        );
      });

      test('delete does not throw', () async {
        expect(
          () => SecureCredentialStore().delete(_serverId),
          returnsNormally,
        );
      });
    });
  });

  group('the one-time migration off plaintext', () {
    late Directory tmp;
    late LocalMusicDatabase db;
    late _FakeKeychain keychain;
    late ProviderContainer container;

    setUp(() {
      tmp = installMemoryPathProvider(prefix: 'flumael_credentials_test_');
      // `ServerStoragePaths` memoises the shard dirs it has created, and the
      // temp root changes on every setUp — without this the second test in the
      // group skips an `mkdir` for a directory that no longer exists.
      ServerStoragePaths.invalidateKnownDirsForServer(_serverId);
      keychain = _FakeKeychain()..install();
      db = LocalMusicDatabase.forTesting(native.NativeDatabase.memory());
      container = ProviderContainer(
        overrides: [localMusicDatabaseProvider.overrideWithValue(db)],
      );
    });

    tearDown(() async {
      // Same reasoning as the remove-server suite: `DownloadService.build()`
      // starts work it does not await, and disposing out from under it
      // reattributes the failure to whichever test runs next.
      await pumpEventQueue();
      container.dispose();
      await db.close();
      keychain.remove();
      removeMemoryPathProvider(tmp);
    });

    Future<MusicServiceController> boot(ProviderContainer c) async {
      await c.read(musicServiceControllerProvider.future);
      return c.read(musicServiceControllerProvider.notifier);
    }

    /// What is actually on "disk" — the mock SharedPreferences store the
    /// controller writes through. Read back rather than inspected in memory,
    /// because the leak this suite is about is a leak into this exact string.
    Future<String> storedBlob() async {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('music_service_config') ?? '';
    }

    test('the in-memory server still carries the secrets', () async {
      _seedPrefs(withPlaintext: true);

      await boot(container);

      expect(
        container
            .read(musicServiceControllerProvider)
            .value
            ?.currentServer
            ?.password,
        _password,
      );
      expect(
        container
            .read(musicServiceControllerProvider)
            .value
            ?.currentServer
            ?.token,
        _token,
      );
    });

    test('the rewritten prefs blob no longer contains them', () async {
      _seedPrefs(withPlaintext: true);

      await boot(container);

      final blob = await storedBlob();
      expect(
        blob,
        isNot(contains(_password)),
        reason:
            'the blob must be rewritten on the very launch that migrates it — '
            'waiting for the next unrelated config change leaves the plaintext '
            'on disk for an unbounded time',
      );
      expect(blob, isNot(contains(_token)));
      // The rewrite is a rewrite, not a wipe.
      expect(blob, contains(_serverId));
      expect(blob, contains('user-1'));
    });

    test('the secrets end up in the keychain', () async {
      _seedPrefs(withPlaintext: true);

      await boot(container);

      expect(keychain.values.values, containsAll(<String>[_password, _token]));
    });

    test(
      'a second launch with no plaintext does not clobber the keychain',
      () async {
        _seedPrefs(withPlaintext: true);
        await boot(container);
        final migrated = Map<String, String>.from(keychain.values);
        final blobAfterFirst = await storedBlob();

        // A relaunch reads the blob the first launch rewrote — no plaintext in
        // it at all. `_persistSecrets` runs again on every config write with
        // whatever the model holds, so this is the path where a
        // write-nulls-through bug would delete the user's only token.
        final restarted = ProviderContainer(
          overrides: [localMusicDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(restarted.dispose);
        await boot(restarted);

        expect(keychain.values, migrated);
        expect(
          restarted
              .read(musicServiceControllerProvider)
              .value
              ?.currentServer
              ?.password,
          _password,
        );
        expect(
          restarted
              .read(musicServiceControllerProvider)
              .value
              ?.currentServer
              ?.token,
          _token,
        );
        expect(await storedBlob(), blobAfterFirst);
      },
    );

    test(
      'a config write after the migration still emits no plaintext',
      () async {
        _seedPrefs(withPlaintext: true);
        final controller = await boot(container);

        // Any ordinary settings change routes through `_saveConfig`, which
        // rebuilds the blob from `MusicServer.toJson` plus the
        // `_unmigratedSecrets` carve-out.
        await controller.setServerLibraryId(_serverId, 'lib-42');

        final blob = await storedBlob();
        expect(blob, isNot(contains(_password)));
        expect(blob, isNot(contains(_token)));
        expect(blob, contains('lib-42'));
        expect(
          keychain.values.values,
          containsAll(<String>[_password, _token]),
        );
      },
    );

    test('a fresh install writes no secrets at all', () async {
      _seedPrefs(withPlaintext: false);

      await boot(container);

      expect(
        container
            .read(musicServiceControllerProvider)
            .value
            ?.currentServer
            ?.password,
        isNull,
      );
      expect(
        keychain.values,
        isEmpty,
        reason: 'nothing to migrate means nothing to write',
      );
    });

    test(
      'an unavailable keychain leaves the only copy of the plaintext alone',
      () async {
        _seedPrefs(withPlaintext: true);
        keychain.failing = true;

        final controller = await boot(container);
        // The retry path: an ordinary config write must not drop what the
        // keychain refused to take.
        await controller.setServerLibraryId(_serverId, 'lib-42');

        final blob = await storedBlob();
        expect(
          blob,
          contains(_password),
          reason:
              'the prefs blob is the user\'s only copy while the keyring is '
              'locked — dropping it logs every existing user out permanently',
        );
        expect(blob, contains(_token));
        expect(
          container
              .read(musicServiceControllerProvider)
              .value
              ?.currentServer
              ?.password,
          _password,
        );
      },
    );

    test('the plaintext is re-migrated once the keychain comes back', () async {
      _seedPrefs(withPlaintext: true);
      keychain.failing = true;
      final controller = await boot(container);
      expect(await storedBlob(), contains(_password));

      keychain.failing = false;
      await controller.setServerLibraryId(_serverId, 'lib-42');

      final blob = await storedBlob();
      expect(blob, isNot(contains(_password)));
      expect(blob, isNot(contains(_token)));
      expect(keychain.values.values, containsAll(<String>[_password, _token]));
    });
  });
}
