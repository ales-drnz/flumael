import Foundation
import Flutter

/// Toggles `URLResourceKey.isExcludedFromBackupKey` on file URLs so they
/// remain on-device but are skipped during iCloud backup snapshots.
///
/// Used for offline song downloads: the user explicitly downloaded
/// gigabytes of music for offline playback, but those files are either
/// re-fetchable from the source server (Plex / Jellyfin) or available only
/// on the local network (SMB). Backing them up to iCloud would consume
/// the user's iCloud quota without giving them any restore value worth
/// the bytes.
///
/// Registered by `AppDelegate`, like `BookmarkManager`.
class BackupExclusionManager {

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.flumael/backup_exclusion",
      binaryMessenger: messenger
    )

    channel.setMethodCallHandler { call, result in
      guard call.method == "exclude" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let path = call.arguments as? String else {
        result(FlutterError(
          code: "INVALID_ARG",
          message: "String path expected",
          details: nil
        ))
        return
      }

      var url = URL(fileURLWithPath: path)
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      do {
        try url.setResourceValues(values)
        result(true)
      } catch {
        // Not fatal: the file is on disk and plays offline, only not kept
        // out of the backup. The log names the cause in the device's console.
        NSLog(
          "BackupExclusionManager: setResourceValues failed for \(path): \(error.localizedDescription)"
        )
        result(false)
      }
    }
  }
}
