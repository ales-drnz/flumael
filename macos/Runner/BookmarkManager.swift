import Cocoa
import FlutterMacOS

/// The folders of music outside the app's container. In the sandbox a folder
/// opens only while the panel's answer is held, and after a restart only by its
/// bookmark (lib/infrastructure/servers/local/folder_bookmarks.dart).
enum BookmarkManager {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "com.flumael/bookmarks", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "pickFolder":
        pick(from: call.arguments as? String, result)
      case "createBookmark":
        guard let path = call.arguments as? String else {
          return result(FlutterError(code: "INVALID_ARG", message: "String path expected", details: nil))
        }
        // Nil for a folder that nobody chose: there is no bookmark to have.
        result(bookmark(of: URL(fileURLWithPath: path, isDirectory: true)))
      case "resolveBookmark":
        guard let typed = call.arguments as? FlutterStandardTypedData else {
          return result(FlutterError(code: "INVALID_ARG", message: "Uint8List expected", details: nil))
        }
        resolve(typed.data, result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// The system's panel, which starts in the folder [path] when it is there.
  private static func pick(from path: String?, _ result: @escaping FlutterResult) {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.allowsMultipleSelection = false
    if let path { panel.directoryURL = URL(fileURLWithPath: path, isDirectory: true) }
    let done = { (response: NSApplication.ModalResponse) in
      guard response == .OK, let url = panel.url else { return result(nil) }
      var answer: [String: Any] = ["path": url.path]
      answer["bookmark"] = bookmark(of: url)
      result(answer)
    }
    if let window = NSApp.windows.first(where: { $0 is MainFlutterWindow }) {
      panel.beginSheetModal(for: window, completionHandler: done)
    } else {
      panel.begin(completionHandler: done)
    }
  }

  private static func bookmark(of url: URL) -> FlutterStandardTypedData? {
    (try? url.bookmarkData(options: .withSecurityScope)).map(FlutterStandardTypedData.init(bytes:))
  }

  /// Off the main thread: a folder on a share is looked for on the network.
  private static func resolve(_ data: Data, _ result: @escaping FlutterResult) {
    DispatchQueue.global(qos: .userInitiated).async {
      var stale = false
      let found = Result {
        try URL(
          resolvingBookmarkData: data, options: [.withSecurityScope, .withoutUI],
          bookmarkDataIsStale: &stale)
      }
      var answer: Any
      switch found {
      case .success(let url):
        // Not stopped: access lasts as long as the app runs.
        let granted = url.startAccessingSecurityScopedResource()
        var folder: [String: Any] = ["path": url.path, "granted": granted]
        // The folder was moved or renamed: the old bookmark may not last.
        if granted, stale { folder["bookmark"] = bookmark(of: url) }
        answer = folder
      case .failure(let error):
        answer = FlutterError(code: "RESOLVE_FAIL", message: error.localizedDescription, details: nil)
      }
      DispatchQueue.main.async { result(answer) }
    }
  }
}
