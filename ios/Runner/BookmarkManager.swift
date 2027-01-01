import Flutter
import Foundation
import UIKit
import UniformTypeIdentifiers

/// Manages iOS security-scoped bookmarks for persistent folder access.
///
/// When the user picks a folder via UIDocumentPickerViewController,
/// the returned URL is only valid during the current session. Bookmarks
/// allow the app to regain access after restart.
class BookmarkManager {

  /// The folder picker on screen: its delegate is not held by UIKit.
  private static var picker: FolderPicker?

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.flumael/bookmarks",
      binaryMessenger: messenger
    )

    channel.setMethodCallHandler { call, result in
      switch call.method {

      case "pickFolder":
        guard picker == nil else {
          result(FlutterError(code: "BUSY", message: "A folder is being picked", details: nil))
          return
        }
        let folder = FolderPicker { answer in
          picker = nil
          result(answer)
        }
        guard folder.present() else {
          result(FlutterError(code: "NO_VIEW", message: "Nothing to show the picker on", details: nil))
          return
        }
        picker = folder

      case "createBookmark":
        guard let path = call.arguments as? String else {
          result(FlutterError(code: "INVALID_ARG", message: "String path expected", details: nil))
          return
        }
        let url = URL(fileURLWithPath: path, isDirectory: true)
        guard url.startAccessingSecurityScopedResource() else {
          // Not a security-scoped URL, as in the simulator: nil tells Dart
          // that there is no bookmark.
          result(nil)
          return
        }
        defer { url.stopAccessingSecurityScopedResource() }

        do {
          let data = try url.bookmarkData(
            options: .minimalBookmark,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
          )
          result(FlutterStandardTypedData(bytes: data))
        } catch {
          result(FlutterError(code: "BOOKMARK_FAIL", message: error.localizedDescription, details: nil))
        }

      case "resolveBookmark":
        guard let typed = call.arguments as? FlutterStandardTypedData else {
          result(FlutterError(code: "INVALID_ARG", message: "Uint8List expected", details: nil))
          return
        }
        var isStale = false
        do {
          let url = try URL(
            resolvingBookmarkData: typed.data,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
          )
          let granted = url.startAccessingSecurityScopedResource()
          // Not stopped: access lasts as long as the app runs.
          var folder: [String: Any] = ["path": url.path, "granted": granted]
          // The folder was moved or renamed, or the app installed again: the
          // old bookmark may not last.
          if granted, isStale,
            let renewed = try? url.bookmarkData(
              options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
          {
            folder["bookmark"] = FlutterStandardTypedData(bytes: renewed)
          }
          result(folder)
        } catch {
          result(FlutterError(code: "RESOLVE_FAIL", message: error.localizedDescription, details: nil))
        }

      case "stopAccess":
        guard let path = call.arguments as? String else {
          result(nil)
          return
        }
        let url = URL(fileURLWithPath: path, isDirectory: true)
        url.stopAccessingSecurityScopedResource()
        result(nil)

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

/// The system's folder picker. The URL it gives is the only thing that opens the
/// folder, and a path is not enough to make it again: the bookmark is taken
/// here, while the URL is held.
private class FolderPicker: NSObject, UIDocumentPickerDelegate {
  private let done: (Any?) -> Void

  init(done: @escaping (Any?) -> Void) {
    self.done = done
  }

  func present() -> Bool {
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }
    guard var top = window?.rootViewController else { return false }
    while let above = top.presentedViewController { top = above }

    let controller = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
    controller.delegate = self
    controller.allowsMultipleSelection = false
    top.present(controller, animated: true)
    return true
  }

  func documentPicker(
    _ controller: UIDocumentPickerViewController,
    didPickDocumentsAt urls: [URL]
  ) {
    guard let url = urls.first else {
      done(nil)
      return
    }
    // Not stopped: the folder is read next. A folder of the app's own needs no
    // access, and answers false.
    _ = url.startAccessingSecurityScopedResource()
    var answer: [String: Any] = ["path": url.path]
    if let data = try? url.bookmarkData(
      options: .minimalBookmark,
      includingResourceValuesForKeys: nil,
      relativeTo: nil
    ) {
      answer["bookmark"] = FlutterStandardTypedData(bytes: data)
    }
    done(answer)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    done(nil)
  }
}
