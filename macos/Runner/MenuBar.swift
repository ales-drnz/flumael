import Cocoa
import FlutterMacOS

/// The menu bar as Dart describes it (lib/navigation/menu_bar.dart). It is
/// built once; then only its words, checks and what can be chosen change, so
/// that an open menu stays open.
final class MenuBar: NSObject, NSMenuDelegate, NSMenuItemValidation {
  static let shared = MenuBar()

  private var channel: FlutterMethodChannel?
  private var items: [String: NSMenuItem] = [:]
  private var titles: [String: String] = [:]
  private var disabled: Set<String> = []

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "flumael/menu_bar", binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "show", let menus = call.arguments as? [[String: Any]] else {
        return result(FlutterMethodNotImplemented)
      }
      self?.show(menus)
      result(nil)
    }
  }

  private func show(_ menus: [[String: Any]]) {
    if items.isEmpty {
      let bar = NSMenu()
      for menu in menus { bar.addItem(make(menu)) }
      NSApp.servicesMenu = items["services"]?.submenu
      NSApp.windowsMenu = items["window"]?.submenu
      NSApp.helpMenu = items["help"]?.submenu
      NSApp.mainMenu = bar
    }
    for menu in menus { say(menu) }
  }

  private func make(_ said: [String: Any]) -> NSMenuItem {
    guard let id = said["id"] as? String else { return .separator() }
    let item = NSMenuItem()
    item.identifier = NSUserInterfaceItemIdentifier(id)
    items[id] = item
    if let children = said["items"] as? [[String: Any]] {
      let menu = NSMenu()
      for child in children { menu.addItem(make(child)) }
      // Their keys are only shown: Dart hears them, and leaves a field its own.
      if id == "playback" || id == "view" { menu.delegate = self }
      item.submenu = menu
      return item
    }
    item.keyEquivalent = Self.key(said["key"] as? String ?? "")
    item.keyEquivalentModifierMask = Self.modifiers(said["mods"] as? String ?? "")
    if let system = said["system"] as? String, !Self.isEditing(system) {
      item.action = NSSelectorFromString(system)
    } else {
      item.action = #selector(choose(_:))
      item.target = self
      item.representedObject = said["system"] as? String
    }
    return item
  }

  private func say(_ said: [String: Any]) {
    guard let id = said["id"] as? String, let item = items[id] else { return }
    // Full screen is renamed by the system as it comes and goes.
    let title = said["title"] as? String ?? ""
    if titles[id] != title {
      titles[id] = title
      item.title = title
      item.submenu?.title = title
    }
    item.state = said["on"] as? Bool == true ? .on : .off
    if said["enabled"] as? Bool == false { disabled.insert(id) } else { disabled.remove(id) }
    for child in said["items"] as? [[String: Any]] ?? [] { say(child) }
  }

  // MARK: - What is chosen

  @objc private func choose(_ item: NSMenuItem) {
    // A field of a system's panel edits by itself; Flutter's are Dart's.
    if let system = item.representedObject as? String, !inWindow {
      NSApp.sendAction(NSSelectorFromString(system), to: nil, from: item)
      return
    }
    guard let id = item.identifier?.rawValue else { return }
    let plays = ["playback", "repeat"].contains { items[$0]?.submenu === item.menu }
    if !plays { (NSApp.delegate as? AppDelegate)?.showMainWindow() }
    channel?.invokeMethod(id, arguments: nil)
  }

  func validateMenuItem(_ item: NSMenuItem) -> Bool {
    if let system = item.representedObject as? String, !inWindow {
      return NSApp.target(forAction: NSSelectorFromString(system), to: nil, from: item) != nil
    }
    return !disabled.contains(item.identifier?.rawValue ?? "")
  }

  private var inWindow: Bool { NSApp.keyWindow is MainFlutterWindow }

  func menuHasKeyEquivalent(
    _ menu: NSMenu, for event: NSEvent, target: AutoreleasingUnsafeMutablePointer<AnyObject?>,
    action: UnsafeMutablePointer<Selector?>
  ) -> Bool {
    // Full screen is the system's own, and Dart does not hear it.
    let held = event.modifierFlags.intersection([.command, .control, .option, .shift])
    guard
      let item = menu.items.first(where: {
        $0.target !== self && !$0.keyEquivalent.isEmpty
          && $0.keyEquivalent == event.charactersIgnoringModifiers?.lowercased()
          && $0.keyEquivalentModifierMask == held
      })
    else { return false }
    target.pointee = item.target
    action.pointee = item.action
    return true
  }

  // MARK: - Dart's words for AppKit

  private static func isEditing(_ selector: String) -> Bool {
    ["undo:", "redo:", "cut:", "copy:", "paste:", "selectAll:"].contains(selector)
  }

  private static func key(_ name: String) -> String {
    let arrow: Int
    switch name {
    case "left": arrow = NSLeftArrowFunctionKey
    case "right": arrow = NSRightArrowFunctionKey
    case "up": arrow = NSUpArrowFunctionKey
    case "down": arrow = NSDownArrowFunctionKey
    default: return name
    }
    return UnicodeScalar(arrow).map { String(Character($0)) } ?? ""
  }

  private static func modifiers(_ signs: String) -> NSEvent.ModifierFlags {
    var flags: NSEvent.ModifierFlags = []
    if signs.contains("⌘") { flags.insert(.command) }
    if signs.contains("⇧") { flags.insert(.shift) }
    if signs.contains("⌥") { flags.insert(.option) }
    if signs.contains("⌃") { flags.insert(.control) }
    return flags
  }
}
