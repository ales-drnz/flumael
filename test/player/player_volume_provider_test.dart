import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_volume_provider.dart';
import 'package:flumael/player/models/playback_prefs.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'player_harness.dart';

/// The volume of a computer: silenced and back, and what is saved of it.
void main() {
  late SharedPreferences prefs;
  late ProviderContainer c;

  Future<void> launch(WidgetTester tester, Map<String, Object> saved) async {
    SharedPreferences.setMockInitialValues(saved);
    prefs = await SharedPreferences.getInstance();
    c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playerControllerProvider.overrideWith(
          () => FakePlayer(const PlaybackSnapshot()),
        ),
      ],
    );
    addTearDown(c.dispose);
  }

  PlayerVolume volume() => c.read(playerVolumeProvider.notifier);
  double level() => c.read(playerVolumeProvider);
  Future<void> settle(WidgetTester tester) =>
      tester.pump(PlayerVolume.persistDelay);

  testWidgets('muted, it comes back where it was', (tester) async {
    await launch(tester, {PlaybackPrefs.volume: 0.3});
    volume().toggleMute();
    expect(level(), 0);
    await settle(tester);
    volume().toggleMute();
    expect(level(), 0.3);

    // Muted in the middle of a change.
    volume().setVolume(0.8);
    volume().toggleMute();
    volume().toggleMute();
    expect(level(), 0.8);
    await settle(tester);
    expect(prefs.getDouble(PlaybackPrefs.volume), 0.8);
  });

  testWidgets('drawn down to nothing, it comes back where that began', (
    tester,
  ) async {
    await launch(tester, {PlaybackPrefs.volume: 0.6});
    for (final v in [0.5, 0.2, 0.01, 0.0]) {
      volume().setVolume(v);
    }
    volume().toggleMute();
    expect(level(), 0.6);
    await settle(tester);
  });

  testWidgets('with nothing before, it is half', (tester) async {
    await launch(tester, {PlaybackPrefs.volume: 0.0});
    volume().toggleMute();
    expect(level(), 0.5);
    await settle(tester);
  });

  testWidgets('full is the top, and a gain of before is gone once saved', (
    tester,
  ) async {
    await launch(tester, {
      PlaybackPrefs.volume: 1.0,
      PlaybackPrefs.volumeGainBefore: -10.0,
    });
    expect(level(), closeTo(0.501, 0.001));
    volume().turn(100);
    expect(level(), 1);
    await settle(tester);
    expect(prefs.getKeys(), isNot(contains(PlaybackPrefs.volumeGainBefore)));
  });
}
