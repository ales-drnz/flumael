import 'dart:math' as math;

import 'package:flumael/player/models/playback_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The volume the engine takes, in percent, for a slider at [level] (1 is
/// full).
///
/// mpv cubes what it is given: straight from the slider, its last tenth was
/// silent (-60 dB). The ear hears half as loud what is 10 dB lower, so here
/// half the slider is half as loud, down to its very end.
double engineVolumeOf(double level) =>
    100 * math.pow(level.clamp(0.0, 1.0), 5 / 9).toDouble();

/// Where the slider was left. One saved before the curve, over full, or with a
/// gain beside it goes where it sounds the same, up to full.
double savedVolume(SharedPreferences prefs) {
  final gain = prefs.getDouble(PlaybackPrefs.volumeGainBefore) ?? 0;
  final level = prefs.getDouble(PlaybackPrefs.volume);
  final before = prefs.getDouble(PlaybackPrefs.volumeBeforeCurve);
  final at = switch (level ?? before) {
    null => 0.5,
    // Over full the slider was not curved: mpv's own cube is.
    final v when v >= 1 || level == null => math.pow(v, 9 / 5).toDouble(),
    final v => v,
  };
  // The slider's level moves the sound by 100/3 dB for each tenfold.
  return (at * math.pow(10, gain * 3 / 100)).clamp(0.0, 1.0);
}

/// Saves where the slider is; the gain that was beside it is in it by now.
Future<void> saveVolume(SharedPreferences prefs, double level) async {
  await Future.wait([
    prefs.setDouble(PlaybackPrefs.volume, level),
    prefs.remove(PlaybackPrefs.volumeGainBefore),
  ]);
}
