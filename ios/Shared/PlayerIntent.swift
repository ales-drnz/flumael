import AppIntents

/// A button of the home screen's widget. The app and the widget both have it,
/// and the system runs it in the app's process, where the player is.
@available(iOS 17.0, *)
struct PlayerIntent: AudioPlaybackIntent {
  static var title: LocalizedStringResource = "Player button"
  static var isDiscoverable: Bool = false

  /// What Dart is asked for: `play`, `pause` or `next`.
  @Parameter(title: "Action")
  var action: String

  init() {}

  init(action: String) {
    self.action = action
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    #if !FLUMAEL_WIDGET
      if HomeWidget.listening {
        if await HomeWidget.press(action) { return .result() }
      } else if action == "play" {
        // The process was gone, and its player with it.
        if await PlayerStart.play() { return .result() }
      } else {
        // Nothing plays: the widget still had the buttons of before.
        _ = await HomeWidget.press(action)
        return .result()
      }
      // Nothing to play: the app opens, to choose something.
      throw needsToContinueInForegroundError(nil, continuation: nil)
    #endif
    return .result()
  }
}

#if !FLUMAEL_WIDGET
  @available(iOS 17.0, *)
  extension PlayerIntent: ForegroundContinuableIntent {}
#endif
