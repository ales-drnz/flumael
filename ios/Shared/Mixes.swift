import Foundation

/// The day's mixes as the home screen's second widget was last told of them, in
/// the folder the app and the widget share. Written by `HomeWidget`.
struct Mixes: Codable {
  static let kind = "FlumaelMixes"

  /// The app's own page, in the order of `NowPlaying.neutral`. Checked by
  /// test/player/home_widget_test.dart.
  static let neutral: [UInt32] = [
    0xFFFFFFFF, 0xFF1B1B1B, 0xFF474747, 0xFF000000, 0xFFE2E2E2, 0xFFE8E8E8,
    0xFF131313, 0xFFE2E2E2, 0xFFC6C6C6, 0xFFFFFFFF, 0xFF1B1B1B, 0xFF2A2A2A,
  ]

  struct Mix: Codable {
    var id: String
    var title: String
    var artists: String
    var colours: [UInt32]
  }

  var server: String
  var mixes: [Mix]

  static var folder: URL? {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: NowPlaying.group)?
      .appendingPathComponent("Library/HomeMixes", isDirectory: true)
  }

  static func coverFile(_ at: Int) -> URL? { folder?.appendingPathComponent("mix_\(at).jpg") }
  private static var file: URL? { folder?.appendingPathComponent("mixes.json") }

  /// Nil when there are none, or they cannot be read.
  static func read() -> Mixes? {
    guard let file = file, let data = try? Data(contentsOf: file),
      let told = try? JSONDecoder().decode(Mixes.self, from: data),
      told.mixes.allSatisfy({ $0.colours.count == neutral.count })
    else { return nil }
    return told
  }

  func save() throws {
    guard let file = Mixes.file else { return }
    try JSONEncoder().encode(self).write(to: file, options: .atomic)
  }
}
