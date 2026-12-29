import XCTest

/// Puts the app's widget on the home screen and presses it with the app gone.
/// `run.sh` has left a song paused at 0:42 and ended the app.
final class HomeWidgetUITests: XCTestCase {
  private let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
  private let app = XCUIApplication(bundleIdentifier: "io.github.ales-drnz.flumael")

  override func setUp() {
    continueAfterFailure = false
  }

  func testPlayWithTheAppGone() throws {
    XCUIDevice.shared.press(.home)
    try addWidget()
    XCTAssertEqual(app.state, .notRunning, "the app must be gone")

    let play = home.buttons["Play"].firstMatch
    XCTAssertTrue(play.waitForExistence(timeout: 20), "no Play on the widget")
    keep("1 before")
    play.tap()

    // Dart has told the widget that it plays.
    let pause = home.buttons["Pause"].firstMatch
    let end = Date().addingTimeInterval(45)
    while Date() < end && !pause.exists {
      XCTAssertNotEqual(app.state, .runningForeground, "the app opened")
      Thread.sleep(forTimeInterval: 0.5)
    }
    keep("2 pressed")
    XCTAssertTrue(pause.exists, "it does not play; the app is \(app.state.rawValue)")
    XCTAssertTrue(
      [.runningBackground, .runningBackgroundSuspended].contains(app.state),
      "the app is \(app.state.rawValue)"
    )

    // It goes on by itself, with nobody looking.
    Thread.sleep(forTimeInterval: 12)
    keep("2 playing")
    XCTAssertTrue(pause.exists, "it stopped by itself")
    XCTAssertEqual(app.state, .runningBackground)
    let ground = try colour(above: pause)
    XCTAssertGreaterThan(
      ground.max()! - ground.min()!, 40, "the widget has not the cover's colour: \(ground)"
    )

    // Opened, it is the same app: the song goes on.
    app.activate()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
    Thread.sleep(forTimeInterval: 8)
    keep("3 opened")
    XCUIDevice.shared.press(.home)
    XCTAssertTrue(pause.waitForExistence(timeout: 10), "opening it stopped the song")
    pause.tap()
    XCTAssertTrue(play.waitForExistence(timeout: 15), "Pause does nothing")
    keep("4 paused")
  }

  /// By hand, as a person would: there is no other way.
  private func addWidget() throws {
    let empty = home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72))
    empty.press(forDuration: 2.5)
    keep("0 editing")
    let edit = home.buttons["Edit"].firstMatch
    if edit.waitForExistence(timeout: 5) { edit.tap() }
    let add = home.buttons["Add Widget"].firstMatch
    XCTAssertTrue(add.waitForExistence(timeout: 10), home.debugDescription)
    add.tap()
    let search = home.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout: 15), home.debugDescription)
    search.tap()
    search.typeText("Flumael")
    keep("0 gallery")
    // The row of the gallery: the app's own icon is under it, with the same name.
    let found = home.cells
      .matching(NSPredicate(format: "label BEGINSWITH 'Flumael'")).firstMatch
    XCTAssertTrue(found.waitForExistence(timeout: 15), home.debugDescription)
    found.tap()
    let place = home.buttons
      .matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch
    XCTAssertTrue(place.waitForExistence(timeout: 15), home.debugDescription)
    keep("0 sizes")
    place.tap()
    let done = home.buttons["Done"].firstMatch
    if done.waitForExistence(timeout: 10) { done.tap() }
    Thread.sleep(forTimeInterval: 3)
  }

  /// The widget's ground, red, green and blue, just over one of its buttons.
  private func colour(above button: XCUIElement) throws -> [Int] {
    let screen = XCUIScreen.main.screenshot().image
    let whole = try XCTUnwrap(screen.cgImage)
    let scale = CGFloat(whole.width) / screen.size.width
    let one = try XCTUnwrap(whole.cropping(to: CGRect(
      x: button.frame.midX * scale, y: (button.frame.minY - 8) * scale, width: 1, height: 1
    )))
    var pixel = [UInt8](repeating: 0, count: 4)
    let context = try XCTUnwrap(CGContext(
      data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    context.draw(one, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    return pixel.prefix(3).map(Int.init)
  }

  private func keep(_ name: String) {
    let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    picture.name = name
    picture.lifetime = .keepAlways
    add(picture)
  }
}
