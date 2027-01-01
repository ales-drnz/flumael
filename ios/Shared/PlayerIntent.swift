import AppIntents

/// A button of the home screen's widgets. The app and the widgets both have it,
/// and the system runs it in the app's process, where the player is.
@available(iOS 17.0, *)
struct PlayerIntent: AudioPlaybackIntent {
  static var title: LocalizedStringResource = "Player button"
  static var isDiscoverable: Bool = false

  /// What Dart is asked for (`HomeWidget._pressed`).
  @Parameter(title: "Action")
  var action: String

  init() {}

  init(action: String) {
    self.action = action
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    #if !FLUMAEL_WIDGET
      if await PlayerIntent.carryOut(action) { return .result() }
      // Nothing to play: the app opens, to choose something.
      throw needsToContinueInForegroundError(nil, continuation: nil)
    #endif
    return .result()
  }

  #if !FLUMAEL_WIDGET
    /// False when there is nothing to play.
    @MainActor
    static func carryOut(_ action: String) async -> Bool {
      if HomeWidget.listening { return await HomeWidget.press(action) }
      // The process was gone, and its player with it.
      if action == "play" || action.hasPrefix("mix:") { return await PlayerStart.play(action) }
      // Nothing plays: the widget still had the buttons of before.
      _ = await HomeWidget.press(action)
      return true
    }
  #endif
}

#if !FLUMAEL_WIDGET
  @available(iOS 17.0, *)
  extension PlayerIntent: ForegroundContinuableIntent {}
#endif

/// The heart of Control Center.
@available(iOS 18.0, *)
struct FavouriteToggle: SetValueIntent, AudioPlaybackIntent {
  static var title: LocalizedStringResource = "Favourite"
  static var isDiscoverable: Bool = false

  @Parameter(title: "Favourite")
  var value: Bool

  init() {}

  @MainActor
  func perform() async throws -> some IntentResult {
    #if !FLUMAEL_WIDGET
      // What Dart has is a press, which turns it.
      if let now = NowPlaying.read()?.favourite, now != value {
        _ = await PlayerIntent.carryOut("favourite")
      }
    #endif
    return .result()
  }
}

/// Play and Pause of Control Center, the Lock Screen and the Action button.
@available(iOS 18.0, *)
struct PlayToggle: SetValueIntent, AudioPlaybackIntent {
  static var title: LocalizedStringResource = "Play or pause"
  static var isDiscoverable: Bool = false

  @Parameter(title: "Playing")
  var value: Bool

  init() {}

  @MainActor
  func perform() async throws -> some IntentResult {
    #if !FLUMAEL_WIDGET
      _ = await PlayerIntent.carryOut(value ? "play" : "pause")
    #endif
    return .result()
  }
}
