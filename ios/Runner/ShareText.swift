import Flutter
import UIKit

/// The system's sheet that sends a text to someone
/// (lib/shared/services/share_text.dart).
enum ShareText {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "flumael/share", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "text", let arguments = call.arguments as? [String: Any],
        let text = arguments["text"] as? String
      else { return result(FlutterMethodNotImplemented) }
      let from = arguments["from"] as? [Double]
      Task { @MainActor in open(text, from: from) }
      result(nil)
    }
  }

  @MainActor
  private static func open(_ text: String, from: [Double]?) {
    guard let top = UIApplication.shared.controllerInSight else { return }
    let sheet = UIActivityViewController(activityItems: [text], applicationActivities: nil)
    // An iPad opens it out of a place, and ends the app without one.
    sheet.popoverPresentationController?.sourceView = top.view
    if let from, from.count == 4 {
      sheet.popoverPresentationController?.sourceRect = CGRect(
        x: from[0], y: from[1], width: from[2], height: from[3])
    }
    top.present(sheet, animated: true)
  }
}

extension UIApplication {
  /// What the system's own sheets open over.
  @MainActor
  var controllerInSight: UIViewController? {
    var top = connectedScenes
      .compactMap { ($0 as? UIWindowScene)?.windows.first(where: \.isKeyWindow) }
      .first?.rootViewController
    while let next = top?.presentedViewController { top = next }
    return top
  }
}
