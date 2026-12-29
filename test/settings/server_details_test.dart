// What of a server's settings is kept:
//
// - Saving a server's details with the password field left empty keeps the
//   stored password. The form cannot show the stored one, so it always starts
//   empty and sends ''.
// - When a Samba or local library was last indexed survives a restart: the
//   server page shows it.

import 'dart:convert';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_path_provider.dart';

const _a = 'aaaaaaaa-1111-4222-8333-444444444444';
const _b = 'bbbbbbbb-1111-4222-8333-444444444444';
const _password = 'zzsentinel-password-Albachiara-71c2';

/// The service factory makes nothing for a type it does not know: no client,
/// no indexer, no network.
const _inertType = 'offline';

const _channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

void _installKeychain(Map<String, String> values) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (call) async {
        final args = (call.arguments as Map<Object?, Object?>?) ?? const {};
        final key = args['key'] as String?;
        switch (call.method) {
          case 'read':
            return values[key];
          case 'write':
            values[key!] = args['value']! as String;
            return null;
          case 'delete':
            values.remove(key);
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('updateServer', () {
    late ProviderContainer container;
    final keychain = <String, String>{};

    setUp(() {
      installMemoryPathProvider(prefix: 'flumael_update_server_test_');
      keychain.clear();
      _installKeychain(keychain);
      // B is in use, so editing A does not reconnect anything.
      SharedPreferences.setMockInitialValues(<String, Object>{
        'music_service_config': jsonEncode(<String, dynamic>{
          'deviceId': 'device-1',
          'servers': [
            {
              'id': _a,
              'name': 'Casa',
              'url': 'http://example.invalid',
              'type': _inertType,
              'username': 'alex',
              // Plaintext from an old blob: migrated into the keychain on
              // load, which is the simplest way to seed a stored password.
              'password': _password,
            },
            {
              'id': _b,
              'name': 'Altro',
              'url': 'http://other.invalid',
              'type': _inertType,
            },
          ],
          'currentServerId': _b,
        }),
      });
      container = ProviderContainer();
    });

    tearDown(() async {
      await pumpEventQueue();
      container.dispose();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, null);
    });

    Future<MusicServiceController> boot() async {
      await container.read(musicServiceControllerProvider.future);
      return container.read(musicServiceControllerProvider.notifier);
    }

    List<MusicServer> servers() =>
        container.read(musicServiceControllerProvider).value?.servers ??
        const [];

    String? passwordOf(MusicServiceController _) =>
        servers().firstWhere((s) => s.id == _a).password;

    test('after Disconnect no server is in use, next launch too', () async {
      final controller = await boot();
      await controller.logout();
      container.dispose();
      container = ProviderContainer();
      await boot();
      final state = container.read(musicServiceControllerProvider).value!;
      expect(state.currentServer, isNull);
      expect(state.servers, hasLength(2));
    });

    test('an empty password keeps the stored one', () async {
      final controller = await boot();
      expect(passwordOf(controller), _password);

      await controller.updateServer(id: _a, name: 'Casa nuova', password: '');

      expect(passwordOf(controller), _password);
      expect(servers().firstWhere((s) => s.id == _a).name, 'Casa nuova');
    });

    test('a typed password replaces it', () async {
      final controller = await boot();
      await controller.updateServer(id: _a, password: 'nuova');
      expect(passwordOf(controller), 'nuova');
    });
  });

  group('last indexing run', () {
    test('survives a restart', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final first = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      first.read(localIndexingProvider.notifier).finishIndexing(_a);
      final at = first.read(localIndexingProvider).lastIndexedAt[_a];
      expect(at, isNotNull);
      first.dispose();

      final second = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(second.dispose);
      final restored = second.read(localIndexingProvider).lastIndexedAt[_a];
      expect(restored, isNotNull);
      expect(restored!.difference(at!).inSeconds, 0);
    });

    test('starts clean without preferences to read', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(localIndexingProvider).lastIndexedAt, isEmpty);
      // And finishing a run does not throw for want of somewhere to save.
      c.read(localIndexingProvider.notifier).finishIndexing(_a);
      expect(c.read(localIndexingProvider).lastIndexedAt[_a], isNotNull);
    });
  });
}
