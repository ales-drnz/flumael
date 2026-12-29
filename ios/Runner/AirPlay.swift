import AVFAudio
import AVKit
import Flutter
import UIKit

/// The system's list of outputs, and which of them plays
/// (lib/player/audio/providers/air_play_provider.dart).
///
/// Registered by `AppDelegate`, like `BookmarkManager`.
class AirPlay {
  private static var channel: FlutterMethodChannel?
  private static var changes: NSObjectProtocol?

  static func register(with registrar: FlutterPluginRegistrar) {
    let messenger = registrar.messenger()
    let channel = FlutterMethodChannel(name: "flumael/air_play", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "output" else { return result(FlutterMethodNotImplemented) }
      result(output)
    }
    self.channel = channel
    registrar.register(AirPlayButtonFactory(messenger), withId: "flumael/air_play_button")

    if changes == nil {
      // From Control Center too. It comes on a thread of the system's.
      changes = NotificationCenter.default.addObserver(
        forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
      ) { _ in
        self.channel?.invokeMethod("output", arguments: output)
      }
    }
  }

  /// The name of what plays in the place of the device; nil while that is its
  /// own speaker, or something plugged into it.
  private static var output: String? {
    let elsewhere: Set<AVAudioSession.Port> = [
      .airPlay, .bluetoothA2DP, .bluetoothLE, .bluetoothHFP, .carAudio, .HDMI,
    ]
    return AVAudioSession.sharedInstance().currentRoute.outputs
      .first { elsewhere.contains($0.portType) }?.portName
  }
}

private class AirPlayButtonFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(_ messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func create(
    withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?
  ) -> FlutterPlatformView {
    AirPlayButton(frame, id: viewId, look: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

private class AirPlayButton: NSObject, FlutterPlatformView {
  private let button: AirPlayButtonView
  private let channel: FlutterMethodChannel

  init(_ frame: CGRect, id: Int64, look: Any?, messenger: FlutterBinaryMessenger) {
    button = AirPlayButtonView(frame: frame)
    button.take(look)
    channel = FlutterMethodChannel(
      name: "flumael/air_play_button/\(id)",
      binaryMessenger: messenger
    )
    super.init()
    channel.setMethodCallHandler { [weak button] call, result in
      guard call.method == "look" else { return result(FlutterMethodNotImplemented) }
      button?.take(call.arguments)
      result(nil)
    }
  }

  deinit {
    channel.setMethodCallHandler(nil)
  }

  func view() -> UIView { button }
}

/// The picker, seen only where the shape under it is. Its glyph is in its
/// middle, and has to be in the circle at the left: so it is wider than this
/// by as much on the other side, and answers over the name too.
private class AirPlayButtonView: UIView {
  private let picker = AVRoutePickerView()

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    clipsToBounds = true
    picker.backgroundColor = .clear
    picker.prioritizesVideoDevices = false
    addSubview(picker)
    // One control for VoiceOver, whose press falls in the middle of it.
    isAccessibilityElement = true
    accessibilityTraits = .button
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("Made in code only")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let circle = bounds.height
    let right = max(bounds.width, circle)
    picker.frame = CGRect(
      x: circle - right, y: 0, width: 2 * right - circle, height: circle
    )
  }

  func take(_ look: Any?) {
    guard let look = look as? [String: Any] else { return }
    if let ink = (look["ink"] as? NSNumber)?.uint32Value {
      let color = UIColor(
        red: CGFloat((ink >> 16) & 0xFF) / 255,
        green: CGFloat((ink >> 8) & 0xFF) / 255,
        blue: CGFloat(ink & 0xFF) / 255,
        alpha: CGFloat((ink >> 24) & 0xFF) / 255
      )
      // The shape under it says that it is on.
      picker.tintColor = color
      picker.activeTintColor = color
    }
    accessibilityLabel = look["label"] as? String
    accessibilityValue = look["output"] as? String
  }
}
