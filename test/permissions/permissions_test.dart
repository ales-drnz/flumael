// The system's permissions: asked for before what needs them, once, and what
// was refused is found again when the settings change it.

import 'dart:io';

import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/utils/local_address.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_permissions.dart';

class _Mobile extends WifiOnly {
  const _Mobile();

  @override
  Future<bool> onMobileData() async => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const network = SystemPermission.localNetwork;
  const home = 'http://192.168.1.10:8096';

  (Permissions, ProviderContainer) open(
    FakePermissions backend, {
    DeviceNetwork on = const WifiOnly(),
  }) {
    final c = ProviderContainer(
      overrides: [
        permissionBackendProvider.overrideWithValue(backend),
        deviceNetworkProvider.overrideWithValue(on),
      ],
    );
    addTearDown(c.dispose);
    return (c.read(permissionsProvider.notifier), c);
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('which addresses are on the local network', () async {
    for (final (address, local) in [
      (home, true),
      ('http://10.0.0.4', true),
      ('172.20.1.1/Music', true),
      ('172.32.1.1/Music', false),
      ('nas.local/Music', true),
      ('nas/Music', true),
      ('http://[fd12::1]:8096', true),
      ('http://[fe80::1]:8096', true),
      ('https://192-168-1-5.0123abcd.plex.direct:32400', true),
      ('https://81-2-69-142.0123abcd.plex.direct:32400', false),
      // A virtual network's own.
      ('http://100.101.102.103:8096', false),
      ('http://127.0.0.1:8096', false),
      ('http://localhost:8096', false),
      ('https://8.8.8.8', false),
      ('', false),
    ]) {
      expect(await isOnLocalNetwork(address), local, reason: address);
    }
  });

  test('a system that does not ask is never asked', () async {
    final backend = FakePermissions();
    final (p, _) = open(backend);
    expect(await p.ask(network), PermissionStatus.notNeeded);
    await p.beforeReaching([home], refuse: true);
    expect(backend.asked, isEmpty);
  });

  test('two that ask together wait for one answer', () async {
    final backend = FakePermissions(has: {network});
    final (p, c) = open(backend);
    final both = Future.wait([p.ask(network), p.ask(network)]);
    await pumpEventQueue();
    expect(backend.asked, [true]);
    backend.say(PermissionAnswer.granted);
    expect(await both, everyElement(PermissionStatus.granted));
    expect(c.read(permissionProvider(network)), PermissionStatus.granted);
  });

  test('an answer is kept; no answer is not a refusal', () async {
    final backend = FakePermissions(
      has: {network},
      answer: PermissionAnswer.unknown,
    );
    final (p, _) = open(backend);
    expect(await p.ask(network), PermissionStatus.notAsked);
    backend.answer = PermissionAnswer.blocked;
    expect(await p.ask(network), PermissionStatus.blocked);
    // With no network it says nothing: what was said before stands.
    backend.answer = PermissionAnswer.unknown;
    expect(await p.ask(network), PermissionStatus.blocked);

    final (again, _) = open(backend);
    await again.ready();
    expect(again.of(network), PermissionStatus.blocked);
    // Looked at again: it may have changed while the app was closed.
    await pumpEventQueue();
    expect(backend.asked, [true, true, false, false]);
  });

  test('a server away from home asks for nothing', () async {
    final backend = FakePermissions(has: {network});
    await open(backend).$1.beforeReaching(['https://8.8.8.8'], refuse: true);
    await open(
      backend,
      on: const _Mobile(),
    ).$1.beforeReaching([home], refuse: true);
    expect(backend.asked, isEmpty);
  });

  test(
    'a refusal is an error of its own, where no other way is left',
    () async {
      final backend = FakePermissions(
        has: {network},
        answer: PermissionAnswer.blocked,
      );
      final (p, _) = open(backend);
      await expectLater(
        p.beforeReaching([home], refuse: true),
        throwsA(isA<LocalNetworkRefused>()),
      );
      expect(isNetworkFailure(const LocalNetworkRefused()), isTrue);
      await p.beforeReaching([home]);
      await p.beforeReaching([home, 'https://8.8.8.8'], refuse: true);
      // Allowed in the settings since.
      backend.answer = PermissionAnswer.granted;
      await p.beforeReaching([home], refuse: true);
      expect(p.of(network), PermissionStatus.granted);
    },
  );

  test('back from the settings, what changed is found', () async {
    final backend = FakePermissions(
      has: {network, SystemPermission.audio},
      answer: PermissionAnswer.blocked,
    );
    final (p, _) = open(backend);
    await p.ask(network);
    await p.ask(SystemPermission.audio);
    backend
      ..answer = PermissionAnswer.granted
      ..allowed = true;
    await p.refresh();
    expect(p.of(network), PermissionStatus.granted);
    expect(p.of(SystemPermission.audio), PermissionStatus.granted);

    backend.allowed = false;
    await p.refresh();
    expect(p.of(SystemPermission.audio), PermissionStatus.refused);
  });

  test('looking again never asks for what was not asked', () async {
    final backend = FakePermissions(has: {network});
    await open(backend).$1.refresh();
    expect(backend.asked, isEmpty);
  });

  test('both apps declare the service the question is asked with', () {
    final type = RegExp(
      r'type = "(_[a-z-]+\._tcp)"',
    ).firstMatch(File('ios/Runner/Permissions.swift').readAsStringSync())![1];
    for (final app in ['ios', 'macos']) {
      expect(
        File('$app/Runner/Info.plist').readAsStringSync(),
        contains('<string>$type</string>'),
        reason: app,
      );
    }
  });
}
