import 'dart:async';

import 'package:flumael/player/audio/core/volume_curve.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/services/volume_service.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'player_volume_provider.g.dart';

@Riverpod(keepAlive: true)
class PlayerVolume extends _$PlayerVolume {
  /// How long the volume has to stay put before it is saved: a slider drag sets
  /// it every frame.
  static const persistDelay = Duration(milliseconds: 400);

  /// Runs while the volume is being changed.
  Timer? _persist;
  double? _unsaved;

  /// Where the volume stood before the last change began, or before it was
  /// muted.
  double _beforeMute = 0.5;

  @override
  double build() {
    final prefs = ref.read(sharedPreferencesProvider);
    ref.onDispose(() {
      _persist?.cancel();
      // A change still waiting is saved, not lost.
      final v = _unsaved;
      if (v != null) unawaited(saveVolume(prefs, v));
    });
    if (VolumeService.isMobile) {
      // Mobile: Synchronize with system volume
      unawaited(
        VolumeService.getInitialVolume().then((v) {
          if (ref.mounted) state = v;
        }),
      );

      final subscription = VolumeService.listenToVolumeChanges((v) {
        state = v;
      });

      ref.onDispose(() {
        subscription?.cancel();
      });

      return 1.0; // Initial default for mobile
    }
    // Desktop: the app's own volume. The engine started from the same
    // preference (`MpvPlayer.init`), so there is nothing to apply here.
    return savedVolume(prefs);
  }

  /// What one press of a key or one notch of the wheel changes.
  static const double notch = 0.05;

  /// At or under this nothing is heard.
  static const double _silence = 0.001;

  /// [by] notches up or down, on whole ones.
  void turn(int by) {
    final to = ((state / notch).round() + by) * notch;
    setVolume(to.clamp(0.0, 1.0));
    ref.read(volumeTurnsProvider.notifier).add();
  }

  /// Silences the player, or gives it back the level it had.
  void toggleMute() {
    if (state <= _silence) return setVolume(_beforeMute);
    final now = state;
    setVolume(0);
    _beforeMute = now;
  }

  void setVolume(double volume) async {
    if (_persist?.isActive != true && state > _silence) _beforeMute = state;
    state = volume;
    _persist?.cancel();
    _persist = Timer(persistDelay, _save);

    if (VolumeService.isMobile) {
      // Mobile: Set system volume
      await VolumeService.setVolume(volume);
      // Keep internal engine at 100%
      ref.read(playerControllerProvider.notifier).setVolume(1.0);
    } else {
      // Desktop: the engine follows at once, the preference once it
      // settles.
      ref.read(playerControllerProvider.notifier).setVolume(volume);
      _unsaved = volume;
    }
  }

  void _save() {
    final volume = _unsaved;
    if (volume == null) return;
    _unsaved = null;
    unawaited(saveVolume(ref.read(sharedPreferencesProvider), volume));
  }
}

/// Counts the times a key or the wheel changed the volume, where no slider
/// says how far: the speaker then says it.
final volumeTurnsProvider = NotifierProvider<VolumeTurns, int>(VolumeTurns.new);

class VolumeTurns extends Notifier<int> {
  @override
  int build() => 0;

  void add() => state++;
}
