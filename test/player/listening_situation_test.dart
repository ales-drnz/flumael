import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/models/playback_prefs.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Playback implements PlaybackService {
  Map<String, Object?> last = {};

  @override
  dynamic noSuchMethod(Invocation i) {
    if (i.memberName == #updateSettings) {
      last = i.positionalArguments.first as Map<String, Object?>;
    }
    return Future<void>.value();
  }
}

/// Each way of listening keeps its sound: the engine hears all of it at once,
/// and it is there again at the next launch.
void main() {
  late SharedPreferences prefs;
  late _Playback engine;
  late ProviderContainer c;

  void launch() {
    c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackServiceProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(c.dispose);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    engine = _Playback();
    launch();
  });

  PlaybackSettingsController controller() =>
      c.read(playbackSettingsControllerProvider.notifier);
  PlaybackSettings now() => c.read(playbackSettingsControllerProvider);

  test('every default is a setting, and the other way round', () {
    expect(soundOf(now()), soundDefaults);
  });

  test('the engine hears a situation, with nothing left of another', () async {
    await controller().setSituation(ListeningSituation.oneEar);
    expect(engine.last['monoEnabled'], isTrue);
    expect(engine.last['replaygainMode'], ReplayGainMode.auto.value);
    await controller().setSituation(ListeningSituation.asRecorded);
    expect(engine.last['monoEnabled'], isFalse);
    expect(engine.last['replaygainMode'], ReplayGainMode.none.value);
  });

  test('the volume is steadied once, never twice', () async {
    await controller().setSituation(ListeningSituation.noise);
    expect(now().loudnormEnabled, isTrue);
    expect(now().replaygainMode, ReplayGainMode.none);

    await controller().setReplayGainMode(ReplayGainMode.auto);
    expect(now().loudnormEnabled, isFalse);
    await controller().setLoudnormEnabled(true);
    expect(now().replaygainMode, ReplayGainMode.none);
    await controller().setReplayGainMode(ReplayGainMode.none);
    expect(now().loudnormEnabled, isTrue);

    // As the situation was kept when it had both.
    await prefs.setString(PlaybackPrefs.replaygain, 'auto');
    launch();
    expect(now().replaygainMode, ReplayGainMode.none);
    expect(now().loudnormEnabled, isTrue);
  });

  test('strengths and bands come back, also after a launch', () async {
    await controller().setSituation(ListeningSituation.night);
    await controller().setDrcRatio(8);
    await controller().setDrcAttack(45);
    await controller().setEqEnabled(true);
    final bands = [...now().eqGains]..[0] = 4;
    await controller().setEqGains(bands);

    await controller().setSituation(ListeningSituation.noise);
    expect(now().drcRatio, 4);
    expect(now().eqGains, everyElement(0));

    launch();
    expect(now().situation, ListeningSituation.noise);
    await controller().setSituation(ListeningSituation.night);
    expect(now().drcRatio, 8);
    expect(now().drcAttack, 45);
    expect(now().eqGains, bands);
    await controller().resetSituation();
    expect(now().eqGains, everyElement(0));
    expect(now().drcRatio, 4);
  });

  test("a profile of the user's is one everywhere; gone, it is flat", () async {
    await controller().setSituation(ListeningSituation.headphones);
    await controller().addEqProfile('Mine');
    await controller().setEqGains(List.filled(10, 1));
    await controller().setSituation(ListeningSituation.night);
    await controller().setEqProfile('Mine');
    await controller().setEqGains(List.filled(10, 2));
    await controller().renameEqProfile('Mine', 'Ours');

    await controller().setSituation(ListeningSituation.headphones);
    expect(now().eqProfileId, 'Ours');
    expect(now().eqGains, everyElement(2));

    await controller().deleteEqProfile('Ours');
    await controller().setSituation(ListeningSituation.night);
    expect(now().eqProfileId, 'flat');
    expect(now().eqGains, everyElement(0));
  });

  test('one written badly starts anew', () async {
    await prefs.setString(
      PlaybackPrefs.situationSound(ListeningSituation.night),
      '{"playback_drc_ratio": "x", "playback_eq_profile": 3, "gains": 1}',
    );
    await controller().setSituation(ListeningSituation.night);
    expect(now().drcEnabled, isTrue);
    expect(now().drcRatio, 4);
    expect(now().eqProfileId, 'flat');
  });
}
