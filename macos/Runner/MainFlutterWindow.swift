import Cocoa
import FlutterMacOS

/// Not visible at launch (MainMenu.xib): the app sizes, places and shows it.
class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    let channel = FlutterMethodChannel(
      name: "com.flumael/dock_menu",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    AppDelegate.dockMenuChannel = channel
    channel.setMethodCallHandler { call, result in
      if call.method == "updateState",
         let args = call.arguments as? [String: Any] {
        AppDelegate.dockState.isPlaying  = args["isPlaying"] as? Bool ?? false
        AppDelegate.dockState.shuffle    = args["shuffle"]   as? Bool ?? false
        AppDelegate.dockState.repeatMode = args["repeat"]    as? String ?? "off"
        AppDelegate.dockState.hasTrack   = args["hasTrack"]  as? Bool ?? false
        AppDelegate.dockState.words      = args["words"]     as? [String: String] ?? [:]
      }
      result(nil)
    }

    let links = FlutterMethodChannel(
      name: "flumael/links",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    AppDelegate.linksChannel = links
    links.setMethodCallHandler { call, result in
      guard call.method == "take" else { return result(FlutterMethodNotImplemented) }
      AppDelegate.takesLinks = true
      result(AppDelegate.link)
      AppDelegate.link = nil
    }

    let messenger = flutterViewController.engine.binaryMessenger
    DeviceSpace.register(with: messenger)
    Permissions.register(with: messenger)
    BookmarkManager.register(with: messenger)
    MenuBar.shared.register(with: messenger)

    // lib/infrastructure/storage/ios_backup_exclusion.dart
    FlutterMethodChannel(name: "com.flumael/backup_exclusion", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        guard call.method == "exclude", let path = call.arguments as? String else {
          return result(FlutterMethodNotImplemented)
        }
        var url = URL(fileURLWithPath: path)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        result((try? url.setResourceValues(values)) != nil)
      }

    // Flutter starts the engine when its view first appears, and this window
    // only appears once Dart shows it: started here, or neither ever comes.
    flutterViewController.engine.run(withEntrypoint: nil)

    super.awakeFromNib()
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
