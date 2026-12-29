import Flutter
import ImageIO
import UIKit
import WidgetKit

/// Between the app and its home screen widget
/// (lib/player/audio/services/home_widget.dart).
///
/// Registered by `AppDelegate`, like `BookmarkManager`.
class HomeWidget {
  /// Large enough for the medium widget on a dense screen.
  private static let coverPixels = 480

  /// Files, one at a time and never on the main thread.
  private static let work = DispatchQueue(label: "flumael.home_widget")

  private static var channel: FlutterMethodChannel?
  private static var leaving: NSObjectProtocol?

  /// Dart answers the buttons.
  private(set) static var listening = false

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "flumael/home_widget",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      let arguments = call.arguments
      switch call.method {
      case "hello":
        listening = true
        result(nil)
      case "show":
        run(result) { try show(arguments as? [String: Any] ?? [:]) }
      case "rest":
        run(result) { try rest() }
      case "forget":
        run(result) { try forget(server: arguments as? String) }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = channel
    listening = false

    // The song of the launch before is in no player yet.
    work.async { _ = try? rest() }
    if leaving == nil {
      leaving = NotificationCenter.default.addObserver(
        forName: UIApplication.willTerminateNotification, object: nil, queue: nil
      ) { _ in
        work.sync { _ = try? rest() }
      }
    }
  }

  /// A button of the widget. False when the player did not do it, or there is
  /// none: the system started the app for this alone.
  @MainActor
  static func press(_ action: String) async -> Bool {
    var did = false
    if let channel = channel {
      did = await withCheckedContinuation { continuation in
        channel.invokeMethod(action, arguments: nil) { answer in
          continuation.resume(returning: (answer as? Bool) == true)
        }
      }
    }
    if !did { work.async { _ = try? rest() } }
    return did
  }

  private static func run(_ result: @escaping FlutterResult, _ body: @escaping () throws -> Void) {
    work.async {
      var failure: FlutterError?
      do {
        try body()
      } catch {
        failure = FlutterError(
          code: "HOME_WIDGET", message: error.localizedDescription, details: nil
        )
      }
      DispatchQueue.main.async { result(failure) }
    }
  }

  private static func show(_ told: [String: Any]) throws {
    guard let folder = NowPlaying.folder else { return }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    // Left out, the one before stays; null, there is none.
    if let cover = told["cover"] {
      try saveCover((cover as? FlutterStandardTypedData)?.data)
    }
    let song = NowPlaying(
      title: told["title"] as? String ?? "",
      artist: told["artist"] as? String ?? "",
      server: told["server"] as? String ?? "",
      colours: (told["colours"] as? [NSNumber] ?? []).map { $0.uint32Value },
      playing: told["playing"] as? Bool ?? false,
      ready: true,
      at: told["at"] as? Int
    )
    try song.save()
    draw()
  }

  /// The song stays, and Play starts it again.
  private static func rest() throws {
    guard var song = NowPlaying.read(), song.ready else { return }
    song.ready = false
    song.playing = false
    try song.save()
    draw()
  }

  /// Forgets the song, or only one of `server`'s.
  private static func forget(server: String?) throws {
    guard let folder = NowPlaying.folder,
      FileManager.default.fileExists(atPath: folder.path)
    else { return }
    // One that cannot be read goes too: it cannot be told whose it is.
    if let server = server, let song = NowPlaying.read(), song.server != server { return }
    try FileManager.default.removeItem(at: folder)
    draw()
  }

  private static func draw() {
    WidgetCenter.shared.reloadTimelines(ofKind: NowPlaying.kind)
  }

  private static func saveCover(_ data: Data?) throws {
    guard let file = NowPlaying.coverFile else { return }
    guard let data = data, let small = reduced(data) else {
      if FileManager.default.fileExists(atPath: file.path) {
        try FileManager.default.removeItem(at: file)
      }
      return
    }
    try small.write(to: file, options: .atomic)
  }

  private static func reduced(_ data: Data) -> Data? {
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: coverPixels,
    ]
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else { return nil }
    return UIImage(cgImage: image).jpegData(compressionQuality: 0.9)
  }
}
