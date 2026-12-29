import Foundation

/// The last song the home screen's widget was told of, in the folder the app
/// and the widget share. Written by `HomeWidget`, in the app alone.
struct NowPlaying: Codable {
  static let group = "group.io.github.ales-drnz.flumael"
  static let kind = "FlumaelWidget"

  /// The player's colours with no cover, in the order of `HomeWidget.coloursOf`
  /// in Dart: the light theme's six, then the dark one's. Checked by
  /// test/player/home_widget_test.dart.
  static let neutral: [UInt32] = [
    0xFF1B1A1D, 0xFFFFFFFF, 0xFFDDDDDD, 0xFFFFFFFF, 0xFF1B1A1D, 0xFF363538,
    0xFF474747, 0xFFE2E2E2, 0xFFCBCBCB, 0xFFFFFFFF, 0xFF1B1B1B, 0xFF5A5A5A,
  ]

  var title: String
  var artist: String
  var server: String
  var colours: [UInt32]
  var playing: Bool

  /// Whether the app has it in its player. Without, a press opens the app.
  var ready: Bool

  /// The second a pause left it at; nil or 0 when that is not known.
  var at: Int?

  /// Nil in a build signed without the App Group: the widget then has no song.
  static var folder: URL? {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: group)?
      .appendingPathComponent("Library/HomeWidget", isDirectory: true)
  }

  static var coverFile: URL? { folder?.appendingPathComponent("cover.jpg") }
  private static var file: URL? { folder?.appendingPathComponent("song.json") }

  /// Nil when there is none, or it cannot be read.
  static func read() -> NowPlaying? {
    guard let file = file, let data = try? Data(contentsOf: file),
      let song = try? JSONDecoder().decode(NowPlaying.self, from: data),
      song.colours.count == neutral.count
    else { return nil }
    return song
  }

  func save() throws {
    guard let file = NowPlaying.file else { return }
    try JSONEncoder().encode(self).write(to: file, options: .atomic)
  }
}
