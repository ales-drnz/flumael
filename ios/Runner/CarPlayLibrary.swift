import Flutter
import UIKit

/// What a car can choose from and start, as Dart tells it
/// (lib/player/car/car_channel.dart). No list and no word is made here.
@MainActor
enum CarPlayLibrary {
  static let root = "root"

  struct Item: Equatable {
    let id: String
    let title: String
    let subtitle: String?
    let art: String?
    let icon: String?
    let section: String?
    let isList: Bool
    let isGrid: Bool
  }

  /// `note` says why there is no item.
  struct Answer: Equatable {
    let items: [Item]
    let note: String?
  }

  struct Song: Equatable {
    var isFavourite = false
    var canFavourite = false
    var playingId: String?
  }

  /// The one screen of the car, if any.
  static weak var scene: CarPlayScene?

  /// Dart answers.
  private(set) static var listening = false
  private(set) static var song = Song()

  /// Why the last choice did not start.
  private static var problem: String?
  private static var channel: FlutterMethodChannel?

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "flumael/car", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      MainActor.assumeIsolated { heard(call.method, call.arguments as? [String: Any] ?? [:]) }
      result(nil)
    }
    self.channel = channel
    listening = false
    song = Song()
  }

  private static func heard(_ method: String, _ told: [String: Any]) {
    switch method {
    case "hello":
      listening = true
      scene?.changed(root)
    case "changed":
      if let id = told["id"] as? String { scene?.changed(id) }
    case "state":
      song = Song(
        isFavourite: told["favourite"] as? Bool ?? false,
        canFavourite: told["canFavourite"] as? Bool ?? false,
        playingId: told["playingId"] as? String
      )
      scene?.songChanged()
    case "problem":
      problem = told["text"] as? String
    default:
      break
    }
  }

  /// Nil when Dart could not answer.
  static func children(of id: String, limit: Int) async -> Answer? {
    guard let told = await ask("children", ["id": id, "limit": limit]) as? [String: Any],
      let items = told["items"] as? [[String: Any]]
    else { return nil }
    return Answer(
      items: items.compactMap(Item.init(told:)),
      note: told["error"] as? String ?? told["empty"] as? String
    )
  }

  /// False when it did not start, with the reason if there is one to give.
  static func play(_ id: String) async -> (started: Bool, problem: String?) {
    problem = nil
    let started = await ask("play", ["id": id]) as? Bool ?? false
    return (started, problem)
  }

  static func cover(_ art: String, pixels: Int) async -> Data? {
    (await ask("cover", ["id": art, "size": pixels]) as? FlutterStandardTypedData)?.data
  }

  static func turnFavourite() {
    channel?.invokeMethod("favourite", arguments: nil)
  }

  static func setShuffle(_ on: Bool) {
    channel?.invokeMethod("shuffle", arguments: ["on": on])
  }

  /// `off`, `all` or `one`.
  static func setRepeat(_ mode: String) {
    channel?.invokeMethod("repeat", arguments: ["mode": mode])
  }

  private static func ask(_ method: String, _ arguments: [String: Any]) async -> Any? {
    guard let channel = channel else { return nil }
    return await withCheckedContinuation { continuation in
      channel.invokeMethod(method, arguments: arguments) { continuation.resume(returning: $0) }
    }
  }
}

extension CarPlayLibrary.Item {
  init?(told: [String: Any]) {
    guard let id = told["id"] as? String, let title = told["title"] as? String else { return nil }
    self.init(
      id: id,
      title: title,
      subtitle: told["subtitle"] as? String,
      art: told["art"] as? String,
      icon: told["icon"] as? String,
      section: told["section"] as? String,
      isList: told["kind"] as? String == "list",
      isGrid: told["style"] as? String == "grid"
    )
  }
}
