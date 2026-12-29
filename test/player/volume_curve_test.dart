import 'dart:math' as math;

import 'package:flumael/player/audio/core/volume_curve.dart';
import 'package:flumael/player/models/playback_prefs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What is heard, in dB: mpv cubes the volume it is given.
double _heard(double level) =>
    60 * math.log(engineVolumeOf(level) / 100) / math.ln10;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('half the slider is half as loud, and its end can still be heard', () {
    expect(engineVolumeOf(1), 100);
    expect(_heard(0.5), closeTo(-10, 0.1));
    expect(_heard(0.25), closeTo(-20, 0.1));
    expect(_heard(0.1), greaterThan(-35));
    expect(_heard(0.05), greaterThan(-45));
    expect(engineVolumeOf(0), 0);
  });

  test('full is the most there is', () {
    expect(engineVolumeOf(1.5), 100);
  });

  group('the volume saved', () {
    Future<double> saved(Map<String, Object> values) async {
      SharedPreferences.setMockInitialValues(values);
      return savedVolume(await SharedPreferences.getInstance());
    }

    test('before the curve sounds the same after it', () async {
      final level = await saved({PlaybackPrefs.volumeBeforeCurve: 0.6});
      expect(engineVolumeOf(level), closeTo(60, 1e-6));
      expect(await saved({PlaybackPrefs.volumeBeforeCurve: 1.2}), 1);
      expect(await saved({PlaybackPrefs.volumeBeforeCurve: 0.0}), 0);
    });

    test('since then is the slider itself, and half without one', () async {
      expect(
        await saved({
          PlaybackPrefs.volume: 0.3,
          PlaybackPrefs.volumeBeforeCurve: 0.9,
        }),
        0.3,
      );
      expect(await saved({}), 0.5);
    });

    test('over full or raised comes down to full', () async {
      expect(await saved({PlaybackPrefs.volume: 3.0}), 1);
      expect(
        await saved({
          PlaybackPrefs.volume: 0.9,
          PlaybackPrefs.volumeGainBefore: 20.0,
        }),
        1,
      );
    });

    test('a gain below nothing goes into the slider, once', () async {
      SharedPreferences.setMockInitialValues({
        PlaybackPrefs.volume: 0.8,
        PlaybackPrefs.volumeGainBefore: -10.0,
      });
      final prefs = await SharedPreferences.getInstance();
      final level = savedVolume(prefs);
      expect(_heard(level), closeTo(_heard(0.8) - 10, 1e-6));
      await saveVolume(prefs, level);
      expect(savedVolume(prefs), level);
    });
  });
}
