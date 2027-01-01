import Flutter
import UIKit

/// The one engine of the app, with a window or without.
///
/// A widget's Play with the app gone, or one of its mixes, and a car start the
/// process with no window: the engine runs without one, puts its queue back
/// and plays it. The window takes that same engine when the app is opened
/// (`SceneDelegate`), and leaves it here if it closes while a car is there.
@MainActor
enum PlayerStart {
  /// The one with no window, until one takes it.
  private static var engine: FlutterEngine?

  /// A window has come, whose engine is on its way: never a second one.
  fileprivate static var hasScene = false

  /// A car shows the app.
  private static var hasCar = false

  /// The app starts, reads its queue and opens a file.
  private static let patience: TimeInterval = 20

  /// False when there is nothing to play, or it took too long.
  static func play(_ action: String) async -> Bool {
    let end = Date().addingTimeInterval(patience)
    startIfNone()
    while !HomeWidget.listening {
      if Date() > end { return false }
      try? await Task.sleep(nanoseconds: 100_000_000)
    }
    return await HomeWidget.press(action)
  }

  /// Lists need the engine, and a car may come first (`CarPlayScene`).
  static func carCame() {
    hasCar = true
    startIfNone()
  }

  /// The engine stays: the car comes back, or the window takes it.
  static func carLeft() {
    hasCar = false
  }

  private static func startIfNone() {
    if engine == nil && !hasScene { start() }
  }

  private static func start() {
    // It ends with its view controller, as the storyboard's own does.
    let engine = FlutterEngine(name: "io.flutter", project: nil, allowHeadlessExecution: false)
    guard engine.run() else { return }
    AppDelegate.register(with: engine, messenger: engine.binaryMessenger)
    keep(engine)
  }

  /// Nobody looks: no frame is drawn until a window takes it.
  private static func keep(_ engine: FlutterEngine) {
    engine.lifecycleChannel.sendMessage("AppLifecycleState.paused")
    self.engine = engine
  }

  /// The window closes. Its engine ends with it, unless the car needs it.
  fileprivate static func windowClosed(_ controller: FlutterViewController?) {
    hasScene = false
    guard hasCar, let engine = controller?.engine else { return }
    engine.viewController = nil
    keep(engine)
  }

  fileprivate static func takeEngine() -> FlutterEngine? {
    defer { engine = nil }
    return engine
  }
}

/// Makes the window by itself, which a storyboard in Info.plist would do with
/// an engine of its own each time.
class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    PlayerStart.hasScene = true
    if let scene = scene as? UIWindowScene {
      let window = UIWindow(windowScene: scene)
      if let engine = PlayerStart.takeEngine() {
        let controller = FlutterViewController(engine: engine, nibName: nil, bundle: nil)
        // The launch screen, until the first frame.
        controller.loadDefaultSplashScreenView()
        window.rootViewController = controller
      } else {
        window.rootViewController =
          UIStoryboard(name: "Main", bundle: nil).instantiateInitialViewController()
      }
      // It would end the engine even when the car needs it (`windowClosed`).
      if let controller = window.rootViewController {
        NotificationCenter.default.removeObserver(
          controller, name: UIScene.didDisconnectNotification, object: nil)
      }
      self.window = window
      window.makeKeyAndVisible()
    }
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  override func sceneDidDisconnect(_ scene: UIScene) {
    super.sceneDidDisconnect(scene)
    let controller = window?.rootViewController as? FlutterViewController
    window?.rootViewController = nil
    window = nil
    PlayerStart.windowClosed(controller)
  }
}
