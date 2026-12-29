import 'dart:async';
import 'dart:io';

import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_volume_controller/flutter_volume_controller.dart';

/// The system volume, which on a phone is the player's own. Wraps
/// [FlutterVolumeController].
class VolumeService {
  /// Checks if the current platform is mobile.
  static bool get isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Initializes volume listening and returns the current volume.
  static Future<double> getInitialVolume() async {
    if (isMobile) {
      try {
        return (await FlutterVolumeController.getVolume()) ?? 1.0;
      } catch (e, s) {
        _report(e, s);
        return 1.0;
      }
    }
    return 0.5; // Default for desktop, actual value should be loaded from prefs.
  }

  /// Registers a listener for system volume changes (Mobile only).
  static StreamSubscription<dynamic>? listenToVolumeChanges(
    void Function(double) onVolumeChanged,
  ) {
    if (isMobile) {
      return FlutterVolumeController.addListener(
        (v) => onVolumeChanged(v),
        // IMPORTANT: Must specify category: AudioSessionCategory.playback.
        // The default .ambient breaks background audio and the Now Playing widget on iOS.
        category: AudioSessionCategory.playback,
      );
    }
    return null;
  }

  /// Sets the system volume. Nothing on desktop, where the volume is the
  /// engine's (`PlaybackService.setVolume`).
  static Future<void> setVolume(double volume) async {
    if (isMobile) {
      try {
        await FlutterVolumeController.setVolume(volume);
      } catch (e, s) {
        _report(e, s);
      }
    }
  }

  static void _report(Object e, StackTrace s) => ErrorReporter.reportOnce(
    e,
    s,
    source: 'player',
    key: 'system-volume',
    context: 'the system volume',
  );
}
