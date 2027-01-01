import Flutter
import UIKit
import AVFAudio
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Active only once something plays: before, it would stop the car's radio.
    do {
      try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
    } catch {
      print("Audio session error: \(error)")
    }

    // Notifications (flutter_local_notifications): taps and the buttons
    // inside a notification reach Flutter through this delegate.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Registers the plugins and the app's own channels. Under the scene life
  /// cycle the storyboard makes the engine after launch, so there is no
  /// window and no view controller to take a messenger from before this.
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    AppDelegate.register(
      with: engineBridge.pluginRegistry,
      messenger: engineBridge.applicationRegistrar.messenger()
    )
  }

  /// Also for the engine that `PlayerStart` runs with no scene.
  static func register(with registry: FlutterPluginRegistry, messenger: FlutterBinaryMessenger) {
    GeneratedPluginRegistrant.register(with: registry)

    BookmarkManager.register(with: messenger)
    BackupExclusionManager.register(with: messenger)
    DeviceSpace.register(with: messenger)
    HomeWidget.register(with: messenger)
    CarPlayLibrary.register(with: messenger)
    AgeRange.register(with: messenger)
    ShareText.register(with: messenger)
    Permissions.register(with: messenger)
    BackgroundDownloads.register(with: messenger)
    if let registrar = registry.registrar(forPlugin: "AirPlay") {
      AirPlay.register(with: registrar)
    }
    if let registrar = registry.registrar(forPlugin: "AppLinks") {
      AppLinks.shared.register(with: registrar)
    }
  }
}

/// The free bytes of the disk a folder is on, for what the user asks for and
/// for what the app saves by itself, and all of them
/// (lib/infrastructure/storage/device_space.dart). Nil when unknown.
enum DeviceSpace {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "flumael/device_space", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "read", let path = call.arguments as? String else {
        return result(FlutterMethodNotImplemented)
      }
      result(read(URL(fileURLWithPath: path, isDirectory: true)))
    }
  }

  private static func read(_ folder: URL) -> [NSNumber]? {
    let keys: Set<URLResourceKey> = [
      .volumeAvailableCapacityForImportantUsageKey,
      .volumeAvailableCapacityForOpportunisticUsageKey,
      .volumeAvailableCapacityKey,
      .volumeTotalCapacityKey,
    ]
    guard let values = try? folder.resourceValues(forKeys: keys),
      let total = values.volumeTotalCapacity
    else { return nil }
    if let asked = values.volumeAvailableCapacityForImportantUsage, asked > 0 {
      let automatic = values.volumeAvailableCapacityForOpportunisticUsage ?? asked
      return [NSNumber(value: asked), NSNumber(value: automatic), NSNumber(value: total)]
    }
    // An external disk or a share does not say it.
    guard let free = values.volumeAvailableCapacity else { return nil }
    return [NSNumber(value: free), NSNumber(value: free), NSNumber(value: total)]
  }
}

/// The app's own links (lib/shared/services/app_links.dart). They come to the
/// scene: with the connection when they start the app, by themselves later.
class AppLinks: NSObject, FlutterSceneLifeCycleDelegate {
  static let shared = AppLinks()

  /// The last one, until Dart takes it.
  private var link: String?
  private var channel: FlutterMethodChannel?

  func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "flumael/links",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "take" else { return result(FlutterMethodNotImplemented) }
      result(self?.link)
      self?.link = nil
    }
    self.channel = channel
    registrar.addSceneDelegate(self)
  }

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    keep(connectionOptions?.urlContexts ?? [])
  }

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    keep(URLContexts)
  }

  /// Others' links, Discord's among them, are left to who they are for.
  private func keep(_ contexts: Set<UIOpenURLContext>) -> Bool {
    guard let url = contexts.map(\.url).first(where: { $0.scheme == "flumael" }) else {
      return false
    }
    link = url.absoluteString
    channel?.invokeMethod("link", arguments: nil)
    return true
  }
}
