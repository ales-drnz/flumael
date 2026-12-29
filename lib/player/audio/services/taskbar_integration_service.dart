import 'dart:async';
import 'dart:io';

import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/system_words.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:windows_taskbar/windows_taskbar.dart';

void initTaskbarIntegration(Ref ref, PlayerController controller) {
  if (!Platform.isWindows) return;

  bool? lastIsPlaying;
  bool? lastShuffle;
  TrackRepeatMode? lastRepeatMode;

  final service = ref.read(playbackServiceProvider);

  Future<void> update(PlaybackSnapshot state) async {
    final isPlaying = state.playWhenReady;
    final shuffle = state.shuffle;
    final repeatMode = state.repeatMode;

    // Only update if relevant state changed.
    if (isPlaying == lastIsPlaying &&
        shuffle == lastShuffle &&
        repeatMode == lastRepeatMode) {
      return;
    }

    lastIsPlaying = isPlaying;
    lastShuffle = shuffle;
    lastRepeatMode = repeatMode;

    try {
      final l10n = systemWords(ref);
      await WindowsTaskbar.setThumbnailToolbar([
        ThumbnailToolbarButton(
          ThumbnailToolbarAssetIcon(
            shuffle
                ? 'assets/buttons/shuffle_on.ico'
                : 'assets/buttons/shuffle.ico',
          ),
          shuffle ? l10n.shuffleOn : l10n.shuffleOff,
          () => controller.toggleShuffle(),
        ),
        ThumbnailToolbarButton(
          ThumbnailToolbarAssetIcon('assets/buttons/skip_previous.ico'),
          l10n.previousTrack,
          () => controller.skipToPrevious(),
        ),
        ThumbnailToolbarButton(
          ThumbnailToolbarAssetIcon(
            isPlaying
                ? 'assets/buttons/pause_circle.ico'
                : 'assets/buttons/play_circle.ico',
          ),
          isPlaying ? l10n.pause : l10n.play,
          () => isPlaying ? controller.pause() : controller.play(),
        ),
        ThumbnailToolbarButton(
          ThumbnailToolbarAssetIcon('assets/buttons/skip_next.ico'),
          l10n.nextTrack,
          () => controller.skipToNext(),
        ),
        ThumbnailToolbarButton(
          ThumbnailToolbarAssetIcon(
            repeatMode == TrackRepeatMode.one
                ? 'assets/buttons/repeat_one_on.ico'
                : repeatMode == TrackRepeatMode.all
                ? 'assets/buttons/repeat_on.ico'
                : 'assets/buttons/repeat.ico',
          ),
          repeatMode.accessibilityLabel(l10n),
          () => controller.cycleRepeatMode(),
        ),
      ]);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'player',
        key: 'taskbar',
        context: 'setting the Windows taskbar buttons',
      );
    }
  }

  // Delay to ensure window is fully initialized and visible.
  Future.delayed(const Duration(seconds: 2), () {
    if (!ref.mounted) return;
    // A queue may be back already, paused.
    if (service.current.value != null) {
      unawaited(update(service.snapshot.value));
    }
    final subscription = service.snapshot.stream.listen(update);
    ref.onDispose(subscription.cancel);
  });
}
