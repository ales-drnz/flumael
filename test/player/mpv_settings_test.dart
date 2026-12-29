import 'dart:async';

import 'package:flumael/player/audio/core/mpv_player.dart';
import 'package:flumael/player/models/playback_prefs.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What a settings change writes to the engine.
///
/// Only what changed is written, not the output device and the whole
/// filter chain; a speed of 1.25 keeps its pitch; and the sample rate is looked
/// up by the *value* the settings send, not the enum's *name*.
class _Player implements Player {
  final calls = <String>[];

  /// The one call it answers with an error.
  String? refuses;
  List<AudioEffect> effects = const [];

  List<Device> _there = const PlayerState().output.audioDevices;
  final _devices = StreamController<List<Device>>.broadcast();

  void plug(List<Device> there) => _devices.add(_there = there);

  @override
  PlayerState get state =>
      PlayerState(output: OutputState(audioDevices: _there));

  @override
  PlayerStream get stream => _Streams(_devices.stream);

  @override
  dynamic noSuchMethod(Invocation i) {
    final name = i.memberName.toString().replaceAll(
      RegExp(r'Symbol\("|"\)'),
      '',
    );
    final arg = i.positionalArguments.isEmpty
        ? ''
        : i.positionalArguments.first;
    if (arg is List<AudioEffect>) effects = arg;
    final call = switch (arg) {
      Device(:final name) => 'setAudioDevice $name',
      List<AudioEffect>() => name,
      ReplayGainSettings() => name,
      _ => '$name $arg',
    };
    calls.add(call);
    if (call == refuses) return Future<void>.error(StateError(call));
    return Future<void>.value();
  }
}

class _Streams implements PlayerStream {
  _Streams(this.audioDevices);

  @override
  final Stream<List<Device>> audioDevices;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<PlaybackSettings> _stored([
  Map<String, Object> values = const {},
]) async {
  SharedPreferences.setMockInitialValues(values);
  return loadPlaybackSettings(await SharedPreferences.getInstance());
}

void main() {
  test('a change writes only what changed', () async {
    final player = _Player();
    final mpv = MpvPlayer.withPlayer(player);
    final settings = await _stored();
    await mpv.updateSettings(engineSettingsOf(settings));
    expect(player.calls, contains('setAudioDevice auto'));

    // The same settings again: nothing at all.
    player.calls.clear();
    await mpv.updateSettings(engineSettingsOf(settings));
    expect(player.calls, isEmpty);

    // One EQ band: the filter chain, and nothing else.
    player.calls.clear();
    final gains = [...settings.eqGains]..[3] = 2.5;
    await mpv.updateSettings(
      engineSettingsOf(settings.copyWith(eqEnabled: true, eqGains: gains)),
    );
    expect(player.calls.where((c) => c.startsWith('setAudioDevice')), isEmpty);
    expect(player.calls, isNot(contains('setReplayGain')));
    expect(player.calls, contains('setAudioEffects'));
    // In 32-bit float before the first band, whatever the file is in.
    expect(
      player.effects.first,
      isA<AformatEffect>().having((e) => e.sampleFmts, 'format', 'fltp'),
    );
    expect(player.effects, hasLength(greaterThan(1)));
  });

  test(
    'a speed alone keeps the pitch; a pitch shift is mpv\'s pitch',
    () async {
      final player = _Player();
      final mpv = MpvPlayer.withPlayer(player);
      final settings = await _stored();
      await mpv.updateSettings(engineSettingsOf(settings));

      player.calls.clear();
      await mpv.updateSettings(
        engineSettingsOf(settings.copyWith(playbackRate: 1.25)),
      );
      expect(player.calls, [
        'setRate 1.25',
        'setPitch 1.0',
        'setPitchCorrection true',
      ]);

      player.calls.clear();
      await mpv.updateSettings(
        engineSettingsOf(
          settings.copyWith(playbackRate: 1.25, playbackSemitones: 2),
        ),
      );
      expect(player.calls.last, 'setPitchCorrection false');
    },
  );

  test('a room is heard at the normal speed, and the own comes back', () async {
    final player = _Player();
    final mpv = MpvPlayer.withPlayer(player);
    final settings = await _stored();
    await mpv.updateSettings(
      engineSettingsOf(settings.copyWith(playbackRate: 1.25)),
    );
    player.calls.clear();
    await mpv.holdNormalSpeed(true);
    expect(player.calls, contains('setRate 1.0'));
    expect(player.calls, contains('setPitchCorrection false'));

    // Changed while in the room: for after it.
    player.calls.clear();
    await mpv.updateSettings(
      engineSettingsOf(settings.copyWith(playbackRate: 1.5)),
    );
    expect(player.calls, isNot(contains('setRate 1.5')));
    await mpv.holdNormalSpeed(true);
    player.calls.clear();
    await mpv.holdNormalSpeed(false);
    expect(player.calls, contains('setRate 1.5'));
    expect(player.calls, contains('setPitchCorrection true'));
    player.calls.clear();
    await mpv.holdNormalSpeed(false);
    expect(player.calls, isEmpty);
  });

  test('the rate chosen reaches mpv', () async {
    final player = _Player();
    final mpv = MpvPlayer.withPlayer(player);
    final settings = await _stored();
    await mpv.updateSettings(engineSettingsOf(settings));

    player.calls.clear();
    await mpv.updateSettings(
      engineSettingsOf(
        settings.copyWith(audioOutputSampleRate: AudioOutputSampleRate.hz44100),
      ),
    );
    expect(player.calls, ['setAudioSampleRate 44100', 'reloadAudio ']);
  });

  test('the output is in float while an effect needs it', () async {
    final player = _Player();
    final mpv = MpvPlayer.withPlayer(player);
    final settings = await _stored();
    Iterable<String> formats() =>
        player.calls.where((c) => c.startsWith('setAudioFormat'));
    await mpv.updateSettings(engineSettingsOf(settings));

    player.calls.clear();
    await mpv.updateSettings(
      engineSettingsOf(settings.copyWith(eqEnabled: true, drcEnabled: true)),
    );
    expect(formats(), ['setAudioFormat Format.float32Planar']);

    // One of the two is still on.
    player.calls.clear();
    await mpv.updateSettings(
      engineSettingsOf(settings.copyWith(drcEnabled: true)),
    );
    expect(formats(), isEmpty);

    await mpv.updateSettings(engineSettingsOf(settings));
    expect(formats(), ['setAudioFormat Format.auto']);
  });

  group('no effect goes over full scale', () {
    Future<List<AudioEffect>> chain(
      PlaybackSettings Function(PlaybackSettings s) change,
    ) async {
      final player = _Player();
      final mpv = MpvPlayer.withPlayer(player);
      await mpv.updateSettings(engineSettingsOf(change(await _stored())));
      return player.effects;
    }

    test('what can raise the sound ends in a limiter', () async {
      for (final effects in [
        await chain((s) => s.copyWith(eqEnabled: true)),
        await chain((s) => s.copyWith(drcEnabled: true)),
        await chain((s) => s.copyWith(crystalizerEnabled: true)),
        await chain((s) => s.copyWith(extraStereoEnabled: true)),
      ]) {
        expect(
          effects.last,
          isA<AlimiterEffect>()
              .having((e) => e.level, 'gain of its own', isFalse)
              .having((e) => e.limit, 'limit', lessThan(1)),
        );
      }
    });

    test('the others have none, and the steady volume its own', () async {
      expect(await chain((s) => s), isEmpty);
      expect(
        (await chain((s) => s.copyWith(crossfeedEnabled: true))).last,
        isA<CrossfeedEffect>(),
      );
      final both = await chain(
        (s) => s.copyWith(drcEnabled: true, loudnormEnabled: true),
      );
      expect(both.whereType<AlimiterEffect>(), isEmpty);
      expect(both.last, isA<LoudnormEffect>());
    });

    test('at night the quiet is raised, more the stronger it is', () async {
      final night = (await chain(
        (s) => s.copyWith(drcEnabled: true),
      )).whereType<AcompressorEffect>().single;
      // 7.5 dB: half of what is taken from a sound at full scale.
      expect(night.makeup, closeTo(2.371, 0.001));
      expect(MpvPlayer.makeupOf(threshold: -30, ratio: 8), closeTo(13.1, .1));
      expect(MpvPlayer.makeupOf(threshold: 0, ratio: 4), 0);
      expect(MpvPlayer.makeupOf(threshold: -20, ratio: 1), 0);
    });
  });

  group('the output device', () {
    const auto = Device(name: 'auto', description: 'Auto');
    const usb = Device(name: 'usb', description: 'USB');
    const own = Device(name: 'own', description: 'Own');

    test('gone, the system has its place; back, it is used again', () async {
      final player = _Player();
      final mpv = MpvPlayer.withPlayer(player)..followDevices();
      final said = <String?>[];
      mpv.missingDevice.addListener(() => said.add(mpv.missingDevice.value));
      Iterable<String> devices() =>
          player.calls.where((c) => c.startsWith('setAudioDevice'));
      await mpv.updateSettings(
        engineSettingsOf((await _stored()).copyWith(audioDevice: 'usb')),
      );
      expect(devices(), ['setAudioDevice usb'], reason: 'no list as yet');
      expect(said, isEmpty);

      Future<void> now(List<Device> there) async {
        player.calls.clear();
        player.plug(there);
        await pumpEventQueue();
      }

      await now([auto, own, usb]);
      expect(devices(), isEmpty);
      await now([auto, own]);
      expect(devices(), ['setAudioDevice auto']);
      await now([auto, own, own]);
      expect(devices(), isEmpty);
      expect(said, ['usb'], reason: 'said once');
      await now([auto, own, usb]);
      expect(devices(), ['setAudioDevice usb']);
      expect(said, ['usb', null]);

      // Another chosen while it is away is no longer missed.
      await now([auto, own]);
      await mpv.updateSettings({'audioDevice': 'own'});
      expect(devices().last, 'setAudioDevice own');
      expect(mpv.missingDevice.value, isNull);
    });
  });

  test('the engine and the settings read the same stored values', () async {
    // A key only one of the two knows would leave the engine on its default.
    final settings = await _stored({
      PlaybackPrefs.eqProfile: 'mine',
      PlaybackPrefs.eqGains('mine'): ['1.0', '2.0', '3.0'],
      PlaybackPrefs.semitones: 2,
    });
    expect(settings.eqGains, [1.0, 2.0, 3.0]);
    final engine = engineSettingsOf(settings);
    expect(engine['eqGains'], [1.0, 2.0, 3.0]);
    expect(engine['pitch'], closeTo(1.1225, 0.0001));
  });

  test('octaves of before are in the semitones, up to an octave', () async {
    Future<int> pitch(int octave, int semitones) async => (await _stored({
      PlaybackPrefs.octaveBefore: octave,
      PlaybackPrefs.semitones: semitones,
    })).playbackSemitones;
    expect(await pitch(1, -5), 7);
    expect(await pitch(-1, 0), -12);
    expect(await pitch(2, 3), 12);
    expect(await pitch(-2, 11), -12);
  });

  test('what nobody chose is as good as it can be, less on mobile', () async {
    final none = await _stored();
    expect(none.wifiQuality, AudioQuality.max);
    expect(none.downloadQuality, AudioQuality.max);
    expect(none.mobileQuality, AudioQuality.kb320);
    expect(none.transcodingBitrate, TranscodingBitrate.auto);
    expect(none.replaygainClip, isFalse);
    final chosen = await _stored({
      PlaybackPrefs.wifi: 'kb160',
      PlaybackPrefs.transcodingBitrate: 'kb256',
    });
    expect(chosen.wifiQuality, AudioQuality.kb160);
    expect(chosen.transcodingBitrate, TranscodingBitrate.kb256);
  });

  test('stored settings the engine refuses leave it on the default ones, '
      'and are reported', () async {
    await ErrorReporter.clear();
    SharedPreferences.setMockInitialValues({
      PlaybackPrefs.audioDevice: 'broken',
      PlaybackPrefs.eqEnabled: true,
    });
    final player = _Player()..refuses = 'setAudioDevice broken';
    await MpvPlayer.withPlayer(
      player,
    ).configure(await SharedPreferences.getInstance());
    expect(player.calls, contains('setAudioDevice auto'));
    expect(player.calls, contains('setAudioEffects'));
    expect(player.effects, isEmpty);
    expect(player.calls.last, startsWith('setVolume '));
    expect(ErrorReporter.recent.map((e) => e.source), contains('player'));
  });

  test('a setting the engine refuses keeps no other from it, and is written '
      'again with the next change', () async {
    ErrorReporter.resetForTest();
    final player = _Player();
    final mpv = MpvPlayer.withPlayer(player);
    final settings = await _stored();
    await mpv.updateSettings(engineSettingsOf(settings));

    player
      ..calls.clear()
      ..refuses = 'setAudioExclusive true';
    final both = settings.copyWith(audioExclusive: true, eqEnabled: true);
    await expectLater(
      mpv.updateSettings(engineSettingsOf(both)),
      throwsStateError,
    );
    expect(player.calls, contains('setAudioEffects'));
    expect(player.effects, isNotEmpty);
    expect(ErrorReporter.recent, hasLength(1));

    // The next change, whatever it is.
    player
      ..calls.clear()
      ..refuses = null;
    await mpv.updateSettings(
      engineSettingsOf(both.copyWith(playbackRate: 1.25)),
    );
    expect(player.calls, contains('setAudioExclusive true'));
    expect(player.calls, isNot(contains('setAudioEffects')));

    player.calls.clear();
    await mpv.updateSettings(
      engineSettingsOf(both.copyWith(playbackRate: 1.25)),
    );
    expect(player.calls, isEmpty);
  });

  test('settings that cannot be read, or a step that fails, do not stop the '
      'engine', () async {
    SharedPreferences.setMockInitialValues({
      PlaybackPrefs.eqEnabled: 'not a switch',
    });
    final player = _Player()..refuses = 'setPrefetchPlaylist true';
    await MpvPlayer.withPlayer(
      player,
    ).configure(await SharedPreferences.getInstance());
    expect(player.calls, contains('setAudioDevice auto'));
    expect(player.calls.last, startsWith('setVolume '));
  });
}
