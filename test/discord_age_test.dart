// Who may turn Discord on: what the system says of the age, and the date given.

import 'dart:async';

import 'package:flumael/shared/providers/age_signal_provider.dart';
import 'package:flumael/shared/providers/discord_presence.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/age_signal.dart';
import 'package:flumael/shared/services/discord/discord_account.dart';
import 'package:flumael/shared/services/discord/discord_presence_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _System extends AgeSignalReader {
  final answer = Completer<AgeSignal>();
  int asked = 0;

  @override
  bool get available => true;

  @override
  Future<AgeSignal> read() {
    asked++;
    return answer.future;
  }
}

class _Service extends DiscordPresenceService {
  _Service(SharedPreferences prefs)
    : super(account: DiscordAccount(prefs), supported: true);

  bool on = false;

  @override
  void enable() => on = true;

  @override
  Future<void> disable() async => on = false;
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  group('the range', () {
    test('counts only when it is all on one side of sixteen', () {
      expect(AgeSignal.of(16, 17), AgeSignal.oldEnough);
      expect(AgeSignal.of(18, null), AgeSignal.oldEnough);
      expect(AgeSignal.of(13, 15), AgeSignal.tooYoung);
      expect(AgeSignal.of(0, 12), AgeSignal.tooYoung);
      expect(AgeSignal.of(null, 15), AgeSignal.tooYoung);
      expect(AgeSignal.of(13, 17), AgeSignal.unknown);
      expect(AgeSignal.of(13, null), AgeSignal.unknown);
      expect(AgeSignal.of(null, null), AgeSignal.unknown);
    });

    test('is read from the system, and an error is no answer', () async {
      const channel = MethodChannel('flumael/age_range');
      final messenger = binding.defaultBinaryMessenger;
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      Object? answer;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'read');
        expect(call.arguments, 16);
        if (answer == 'error') throw PlatformException(code: 'x');
        return answer;
      });
      const reader = AgeSignalReader();
      expect(await reader.read(), AgeSignal.unknown);
      answer = [13, 15];
      expect(await reader.read(), AgeSignal.tooYoung);
      answer = [18, null];
      expect(await reader.read(), AgeSignal.oldEnough);
      answer = 'error';
      expect(await reader.read(), AgeSignal.unknown);
      messenger.setMockMethodCallHandler(channel, null);
      expect(await reader.read(), AgeSignal.unknown);
    });

    test('is asked for only on a phone or a tablet', () {
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      for (final p in TargetPlatform.values) {
        debugDefaultTargetPlatformOverride = p;
        expect(
          const AgeSignalReader().available,
          p == TargetPlatform.iOS || p == TargetPlatform.android,
        );
      }
    });
  });

  test('sixteen is reached for sure only after the month of the birthday', () {
    bool old(int year, int month) => DiscordSettingsController.isOldEnough(
      year: year,
      month: month,
      now: DateTime(2027, 3, 20),
    );
    expect(old(2011, 2), isTrue);
    expect(old(2011, 3), isFalse);
    expect(old(2011, 4), isFalse);
    expect(old(2010, 12), isTrue);
    expect(old(2012, 1), isFalse);
  });

  group('the switch', () {
    late _System system;
    late _Service service;
    late SharedPreferences prefs;
    late ProviderContainer container;

    Future<void> open(Map<String, Object> kept) async {
      SharedPreferences.setMockInitialValues(kept);
      prefs = await SharedPreferences.getInstance();
      system = _System();
      service = _Service(prefs);
      container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          discordPresenceServiceProvider.overrideWithValue(service),
          ageSignalReaderProvider.overrideWithValue(system),
        ],
      );
      addTearDown(container.dispose);
      container.read(discordSettingsControllerProvider);
    }

    DiscordSettings now() => container.read(discordSettingsControllerProvider);
    DiscordSettingsController settings() =>
        container.read(discordSettingsControllerProvider.notifier);
    void inSight() {
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        binding.handleAppLifecycleStateChanged(s);
      }
    }

    setUp(() {
      binding.resetInternalState();
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    });

    test('the system is asked once, with the app in sight', () async {
      await open({});
      await pumpEventQueue();
      expect(system.asked, 0);
      inSight();
      inSight();
      await pumpEventQueue();
      expect(system.asked, 1);
    });

    test('goes off when the system says that they are too young', () async {
      await open({
        DiscordPresenceService.enabledPrefKey: true,
        DiscordPresenceService.agePrefKey: true,
      });
      expect(now().enabled, isTrue);
      service.on = true;
      inSight();
      system.answer.complete(AgeSignal.tooYoung);
      await pumpEventQueue();
      expect(now().enabled, isFalse);
      expect(service.on, isFalse);
      expect(prefs.getBool(DiscordPresenceService.enabledPrefKey), isFalse);
      expect(prefs.getBool(DiscordPresenceService.agePrefKey), isNull);
      // Nor does a date change it.
      expect(
        await settings().giveBirth(year: 1990, month: 1),
        DiscordAge.tooYoung,
      );
      await settings().setEnabled(true);
      expect(now().enabled, isFalse);
    });

    test('needs no date where the system says it', () async {
      await open({});
      inSight();
      system.answer.complete(AgeSignal.oldEnough);
      await pumpEventQueue();
      expect(settings().checkAge(), DiscordAge.oldEnough);
      await settings().setEnabled(true);
      expect(now().enabled, isTrue);
      expect(service.on, isTrue);
      expect(prefs.getBool(DiscordPresenceService.agePrefKey), isTrue);
    });

    test('a date that was too recent keeps others away for a month', () async {
      int ago(int days) =>
          DateTime.now().subtract(Duration(days: days)).millisecondsSinceEpoch;
      await open({DiscordPresenceService.ageRefusedPrefKey: ago(29)});
      expect(now().age, DiscordAge.tooYoung);
      await open({DiscordPresenceService.ageRefusedPrefKey: ago(31)});
      expect(now().age, DiscordAge.unknown);
    });

    test('never turns on without an answer', () async {
      await open({});
      await settings().setEnabled(true);
      expect(now().enabled, isFalse);
      expect(service.on, isFalse);
    });
  });
}
