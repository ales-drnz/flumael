import Flutter
import UIKit

/// The widget's Play with the app gone. The system starts the process with no
/// scene: the engine runs without one, puts its queue back and plays it. The
/// scene takes that same engine when the app is opened (`SceneDelegate`).
@MainActor
enum PlayerStart {
  /// The one with no scene, until one takes it.
  private static var engine: FlutterEngine?

  /// A scene has come, whose engine is on its way: never a second one.
  fileprivate static var hasScene = false

  /// The app starts, reads its queue and opens a file.
  private static let patience: TimeInterval = 20

  /// False when there is nothing to play, or it took too long.
  static func play() async -> Bool {
    let end = Date().addingTimeInterval(patience)
    if engine == nil && !hasScene { start() }
    while !HomeWidget.listening {
      if Date() > end { return false }
      try? await Task.sleep(nanoseconds: 100_000_000)
    }
    return await HomeWidget.press("play")
  }

  private static func start() {
    // It ends with its view controller, as the storyboard's own does.
    let engine = FlutterEngine(name: "io.flutter", project: nil, allowHeadlessExecution: false)
    guard engine.run() else { return }
    // Nobody looks: no frame is drawn until a scene takes it.
    engine.lifecycleChannel.sendMessage("AppLifecycleState.paused")
    AppDelegate.register(with: engine, messenger: engine.binaryMessenger)
    self.engine = engine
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
      self.window = window
      window.makeKeyAndVisible()
    }
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  override func sceneDidDisconnect(_ scene: UIScene) {
    PlayerStart.hasScene = false
    super.sceneDidDisconnect(scene)
  }
}
