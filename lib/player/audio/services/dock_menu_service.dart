import 'dart:async';
import 'dart:io';

import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/system_words.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _channel = MethodChannel('com.flumael/dock_menu');

void initDockMenuIntegration(Ref ref, PlayerController controller) {
  if (!Platform.isMacOS) return;

  final service = ref.read(playbackServiceProvider);

  _channel.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'playPause':
        if (service.snapshot.value.playWhenReady) {
          controller.pause();
        } else {
          controller.play();
        }
      case 'nextTrack':
        controller.skipToNext();
      case 'previousTrack':
        controller.skipToPrevious();
      case 'setRepeat':
        final mode = call.arguments as String;
        controller.setRepeat(switch (mode) {
          'all' => TrackRepeatMode.all,
          'one' => TrackRepeatMode.one,
          _ => TrackRepeatMode.off,
        });
      case 'setShuffle':
        controller.setShuffle(call.arguments as bool);
    }
  });

  Map<String, String> words() {
    final l10n = systemWords(ref);
    return {
      'play': l10n.play,
      'pause': l10n.pause,
      'next': l10n.nextTrack,
      'previous': l10n.previousTrack,
      'shuffle': l10n.commonShuffle,
      'off': l10n.repeatOff,
      'all': l10n.repeatAll,
      'one': l10n.repeatOne,
    };
  }

  bool? lastIsPlaying;
  bool? lastHasTrack;
  bool? lastShuffle;
  TrackRepeatMode? lastRepeatMode;

  Future<void> update(PlaybackSnapshot state) async {
    final isPlaying = state.playWhenReady;
    final shuffle = state.shuffle;
    final repeatMode = state.repeatMode;
    final hasTrack = service.current.value != null;

    if (isPlaying == lastIsPlaying &&
        hasTrack == lastHasTrack &&
        shuffle == lastShuffle &&
        repeatMode == lastRepeatMode) {
      return;
    }

    lastIsPlaying = isPlaying;
    lastHasTrack = hasTrack;
    lastShuffle = shuffle;
    lastRepeatMode = repeatMode;

    try {
      await _channel.invokeMethod<void>('updateState', {
        'words': words(),
        'isPlaying': isPlaying,
        'hasTrack': hasTrack,
        'shuffle': shuffle,
        'repeat': switch (repeatMode) {
          TrackRepeatMode.all => 'all',
          TrackRepeatMode.one => 'one',
          TrackRepeatMode.off => 'off',
        },
      });
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'player',
        key: 'dock-menu',
        context: 'updating the dock menu',
      );
    }
  }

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
