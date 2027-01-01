// The name a profile starts with is the device's own, on every system.
import 'dart:convert';

import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/device_name.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an iPhone has its name where iOS gives it, else its model', () {
    expect(
      appleMobileName(
        name: 'iPhone Pro di Ale',
        kind: 'iPhone',
        model: 'iPhone 16 Pro',
      ),
      (name: 'iPhone Pro di Ale', kind: 'iPhone'),
    );
    expect(appleMobileName(name: 'iPad', kind: 'iPad', model: 'iPad Air'), (
      name: 'iPad Air',
      kind: 'iPad',
    ));
    // A model too new to have a name here.
    for (final model in ['iPhone99,1', 'Unknown device', 'arm64']) {
      expect(appleMobileName(name: 'iPhone', kind: 'iPhone', model: model), (
        name: 'iPhone',
        kind: 'iPhone',
      ));
    }
  });

  test('what nobody named is called by what it is', () {
    for (final name in ['localhost', 'localhost.localdomain', '', ' ']) {
      expect(deviceNameOf([name], kind: 'Linux').name, 'Linux');
    }
    expect(deviceNameOf(['', 'Pixel 9'], kind: 'Android').name, 'Pixel 9');
    expect(deviceNameOf(['studio.local'], kind: 'Mac').name, 'studio');
  });

  test('Linux has the name as it was written', () {
    expect(
      prettyHostname('ICON_NAME=computer\nPRETTY_HOSTNAME="PC di Ale"\n'),
      'PC di Ale',
    );
    expect(prettyHostname('CHASSIS=laptop\n'), isNull);
  });

  test('a system that does not answer holds nothing back', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect((await readDeviceName()).name, 'Windows');
  });

  group('the profile', () {
    Future<(ProviderContainer, SharedPreferences)> open(String device) async {
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          deviceNameProvider.overrideWithValue((name: device, kind: 'iPhone')),
        ],
      );
      addTearDown(c.dispose);
      return (c, prefs);
    }

    String name(ProviderContainer c) =>
        c.read(roomSettingsControllerProvider).displayName;

    test('follows the device until a name is chosen', () async {
      SharedPreferences.setMockInitialValues({});
      var (c, prefs) = await open('iPhone di Ale');
      expect(name(c), 'iPhone di Ale');
      // Another setting saved does not choose the name.
      await c
          .read(roomSettingsControllerProvider.notifier)
          .setCountListens(true);
      expect(
        jsonDecode(prefs.getString('room_settings')!),
        isNot(contains('name')),
      );
      (c, prefs) = await open('iPhone nuovo');
      expect(name(c), 'iPhone nuovo');
      await c
          .read(roomSettingsControllerProvider.notifier)
          .setDisplayName('Ale');
      (c, prefs) = await open('iPhone di Ale');
      expect(name(c), 'Ale');
    });

    test('a long one is cut between two characters', () async {
      SharedPreferences.setMockInitialValues({});
      final (c, _) = await open('${'a' * 39}👩‍🎤 b');
      expect(name(c), 'a' * 39);
    });
  });
}
