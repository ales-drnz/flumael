import 'dart:io';

import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/services.dart';

/// Wrapper around the platform channel that toggles
/// `NSURLIsExcludedFromBackupKey` on the files of iOS and macOS.
///
/// The Swift side calls
/// `setResourceValues(.isExcludedFromBackup = true)` on the URL, telling
/// the backup to skip the file while leaving it fully present on the device for
/// offline playback. A folder goes with all that is in it, which is what Apple
/// advises for a group of files.
///
/// See `ios/Runner/BackupExclusionManager.swift` and
/// `macos/Runner/MainFlutterWindow.swift`.
class IosBackupExclusion {
  static const _channel = MethodChannel('com.flumael/backup_exclusion');

  /// Excludes [filePath] from the backup. Returns false when:
  /// - the platform isn't Apple's,
  /// - the file doesn't exist,
  /// - the resource value couldn't be set (permission, etc).
  ///
  /// Callers can safely ignore failures — the file is still readable for
  /// offline playback even without the marker. Only the iCloud quota
  /// optimisation is lost.
  static Future<bool> exclude(String filePath) async {
    if (!Platform.isIOS && !Platform.isMacOS) return false;
    try {
      final result = await _channel.invokeMethod<bool>('exclude', filePath);
      return result ?? false;
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'downloads',
        key: 'backup-exclusion',
        context: 'excluding $filePath from the backup',
      );
      return false;
    }
  }
}
