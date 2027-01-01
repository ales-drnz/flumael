import Cocoa
import FlutterMacOS

struct DockState {
  var isPlaying: Bool = false
  var shuffle: Bool = false
  var repeatMode: String = "off"  // "off", "all", "one"
  var hasTrack: Bool = false
  /// The menu's words, in the app's language.
  var words: [String: String] = [:]
}

@main
class AppDelegate: FlutterAppDelegate {
  static var dockState = DockState()
  static var dockMenuChannel: FlutterMethodChannel?

  /// The app's own link it was last opened with, until Dart takes it
  /// (lib/shared/services/app_links.dart), and the channel that says so.
  static var link: String?
  static var linksChannel: FlutterMethodChannel?

  /// Dart has asked for a link: the window is there.
  static var takesLinks = false

  override func application(_ application: NSApplication, open urls: [URL]) {
    guard let url = urls.last(where: { $0.scheme == "flumael" }) else { return }
    AppDelegate.link = url.absoluteString
    guard AppDelegate.takesLinks else { return }
    showMainWindow()
    AppDelegate.linksChannel?.invokeMethod("link", arguments: nil)
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  /// The Dock's icon, or the app opened again. [flag] is not asked: it also
  /// counts the system's own panels, and the app's window would stay closed
  /// behind one of them.
  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    showMainWindow()
    return false
  }

  /// The app's own window alone, back from the Dock if it was minimised there.
  func showMainWindow() {
    guard let window = NSApp.windows.first(where: { $0 is MainFlutterWindow }) else { return }
    if window.isMiniaturized { window.deminiaturize(self) }
    if #available(macOS 14.0, *) {
      NSApp.activate()
    } else {
      NSApp.activate(ignoringOtherApps: true)
    }
    window.makeKeyAndOrderFront(self)
  }

  override func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
    let menu = NSMenu()
    menu.autoenablesItems = false
    let state = AppDelegate.dockState

    let add = { (word: String, action: Selector, on: Bool?, value: Any?) in
      let item = NSMenuItem(
        title: state.words[word] ?? word, action: action, keyEquivalent: "")
      item.target = self
      item.representedObject = value
      // Nothing to play: only the choices answer.
      item.isEnabled = on != nil || state.hasTrack
      item.state = on == true ? .on : .off
      menu.addItem(item)
    }

    add(state.isPlaying ? "pause" : "play", #selector(playPause), nil, nil)
    add("next", #selector(nextTrack), nil, nil)
    add("previous", #selector(previousTrack), nil, nil)
    menu.addItem(.separator())
    add("shuffle", #selector(setShuffle(_:)), state.shuffle, !state.shuffle)
    menu.addItem(.separator())
    for mode in ["off", "all", "one"] {
      add(mode, #selector(setRepeat(_:)), state.repeatMode == mode, mode)
    }

    return menu
  }

  @objc private func playPause() {
    AppDelegate.dockMenuChannel?.invokeMethod("playPause", arguments: nil)
  }

  @objc private func nextTrack() {
    AppDelegate.dockMenuChannel?.invokeMethod("nextTrack", arguments: nil)
  }

  @objc private func previousTrack() {
    AppDelegate.dockMenuChannel?.invokeMethod("previousTrack", arguments: nil)
  }

  @objc private func setRepeat(_ sender: NSMenuItem) {
    guard let mode = sender.representedObject as? String else { return }
    AppDelegate.dockMenuChannel?.invokeMethod("setRepeat", arguments: mode)
  }

  @objc private func setShuffle(_ sender: NSMenuItem) {
    guard let on = sender.representedObject as? Bool else { return }
    AppDelegate.dockMenuChannel?.invokeMethod("setShuffle", arguments: on)
  }
}
