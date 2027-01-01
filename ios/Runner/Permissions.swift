import Network

#if os(iOS)
  import Flutter
  import UIKit
#else
  import Cocoa
  import FlutterMacOS
#endif

/// The permission for the local network, and the ways to the system's settings
/// (lib/shared/services/permissions/permission_backend.dart). The same file is
/// built into the iPhone's app and the Mac's.
enum Permissions {
  /// The checks under way, kept until each has answered.
  private static var checks: [LocalNetworkCheck] = []

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "flumael/permissions", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "asksForLocalNetwork":
        result(asksForLocalNetwork)
      case "localNetwork":
        guard asksForLocalNetwork else { return result("granted") }
        let check = LocalNetworkCheck(first: call.arguments as? Bool ?? false)
        checks.append(check)
        check.run { [weak check] answer in
          checks.removeAll { $0 === check }
          result(answer.rawValue)
        }
      case "openSettings":
        open(call.arguments as? String ?? "", result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static var asksForLocalNetwork: Bool {
    #if os(iOS)
      return true
    #else
      if #available(macOS 15.0, *) { return true }
      return false
    #endif
  }

  private static func open(_ page: String, _ result: @escaping FlutterResult) {
    #if os(iOS)
      var address = UIApplication.openSettingsURLString
      if page == "notifications", #available(iOS 16.0, *) {
        address = UIApplication.openNotificationSettingsURLString
      }
      guard let url = URL(string: address) else { return result(false) }
      UIApplication.shared.open(url) { result($0) }
    #else
      let pane =
        page == "notifications"
        ? "com.apple.Notifications-Settings.extension?id=\(Bundle.main.bundleIdentifier ?? "")"
        : "com.apple.preference.security?Privacy_LocalNetwork"
      guard let url = URL(string: "x-apple.systempreferences:\(pane)") else { return result(false) }
      result(NSWorkspace.shared.open(url))
    #endif
  }
}

/// Asks for the local network, and learns the answer. The system has no call
/// for either (Apple's TN3179): it asks when the network is first used, and
/// refuses a search with an error of its own. So the app announces a service
/// that only it looks for, under a name made up each time. Found: the network
/// can be used.
private final class LocalNetworkCheck {
  enum Answer: String { case granted, denied, unknown }

  /// Also in NSBonjourServices of both Info.plist.
  private static let type = "_flumael-ask._tcp"

  /// For a system that has already been answered, or that shows nothing.
  private static let quiet: TimeInterval = 4

  /// How long the system's question may stand.
  private static let longest: TimeInterval = 120

  /// The question may be on screen: a refusal can come before its answer.
  private let first: Bool
  private let name = UUID().uuidString
  private var listener: NWListener?
  private var browser: NWBrowser?
  private let path = NWPathMonitor()
  private var done: ((Answer) -> Void)?
  private var clock: Timer?

  private var lasted: TimeInterval = 0
  private var active: TimeInterval = 0
  private var refusedFor: TimeInterval = 0
  private var refused = false

  init(first: Bool) { self.first = first }

  func run(_ done: @escaping (Answer) -> Void) {
    self.done = done
    // With neither Wi-Fi nor a cable there is no local network to ask for.
    path.pathUpdateHandler = { [weak self] now in
      guard let self, self.done != nil, self.listener == nil else { return }
      let local = now.availableInterfaces.contains {
        $0.type == .wifi || $0.type == .wiredEthernet
      }
      guard now.status == .satisfied, local else { return self.end(.unknown) }
      self.begin()
    }
    path.start(queue: .main)
  }

  private func begin() {
    start()
    guard done != nil else { return }
    let clock = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in self?.tick() }
    RunLoop.main.add(clock, forMode: .common)
    self.clock = clock
  }

  /// Announces the service, and looks for it.
  private func start() {
    listener?.cancel()
    browser?.cancel()
    guard let listener = try? NWListener(using: .tcp) else { return end(.unknown) }
    listener.service = NWListener.Service(name: name, type: Self.type)
    listener.newConnectionHandler = { $0.cancel() }
    listener.stateUpdateHandler = { [weak self, weak listener] state in
      guard let self, self.listener === listener else { return }
      switch state {
      case .waiting(let error), .failed(let error): self.failed(error)
      default: break
      }
    }
    self.listener = listener
    listener.start(queue: .main)

    let browser = NWBrowser(for: .bonjour(type: Self.type, domain: nil), using: .tcp)
    browser.stateUpdateHandler = { [weak self, weak browser] state in
      guard let self, self.browser === browser else { return }
      switch state {
      case .ready: self.refused = false
      case .waiting(let error), .failed(let error): self.failed(error)
      default: break
      }
    }
    browser.browseResultsChangedHandler = { [weak self] found, _ in
      guard let self else { return }
      let mine = found.contains {
        if case .service(let name, _, _, _) = $0.endpoint { return name == self.name }
        return false
      }
      if mine { self.end(.granted) }
    }
    self.browser = browser
    browser.start(queue: .main)
  }

  private func failed(_ error: NWError) {
    if case .dns(let code) = error, code == kDNSServiceErr_PolicyDenied { refused = true }
  }

  private func tick() {
    let step: TimeInterval = 0.25
    lasted += step
    guard isActive else {
      // Behind the system's question, or left: the answer comes later.
      active = 0
      refusedFor = 0
      if lasted > Self.longest { end(.unknown) }
      return
    }
    active += step
    if refused {
      refusedFor += step
      // Looked at once more: what was refused may have been allowed since.
      if refusedFor == 1 {
        start()
        refused = true
      }
      if refusedFor >= refusalHolds { return end(.denied) }
    } else {
      refusedFor = 0
      if active >= Self.quiet && !mayBeAsked { return end(.unknown) }
    }
    if lasted > Self.longest { end(.unknown) }
  }

  /// The Mac may show its question with the app still active.
  private var mayBeAsked: Bool {
    #if os(iOS)
      return false
    #else
      return first
    #endif
  }

  /// How long a refusal stands before it is believed. What is answered later
  /// is found when the page looks again.
  private var refusalHolds: TimeInterval { mayBeAsked ? 6 : 2 }

  private var isActive: Bool {
    #if os(iOS)
      return UIApplication.shared.applicationState == .active
    #else
      // Looked at again, it is the settings that are in front.
      return !first || NSApp.isActive
    #endif
  }

  private func end(_ answer: Answer) {
    guard let done else { return }
    self.done = nil
    clock?.invalidate()
    path.cancel()
    browser?.cancel()
    listener?.cancel()
    done(answer)
  }
}
