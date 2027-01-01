import ImageIO
import SwiftUI
import UIKit
import WidgetKit

/// The player's colours, in one theme.
struct SongColours {
  let ground: Color
  let ink: Color
  let soft: Color
  let action: Color
  let onAction: Color
  let fill: Color

  /// Where the system takes the ground away: StandBy, and a home screen that is
  /// tinted or clear.
  static let bare = SongColours()

  private init() {
    ground = .clear
    ink = .white
    soft = .white.opacity(0.7)
    action = .white
    onAction = .black
    fill = .white.opacity(0.2)
  }

  init(_ colours: [UInt32], dark: Bool) {
    let all = colours.map { argb in
      Color(
        .sRGB,
        red: Double((argb >> 16) & 0xFF) / 255,
        green: Double((argb >> 8) & 0xFF) / 255,
        blue: Double(argb & 0xFF) / 255,
        opacity: 1
      )
    }
    let first = dark ? 6 : 0
    ground = all[first]
    ink = all[first + 1]
    soft = all[first + 2]
    action = all[first + 3]
    onAction = all[first + 4]
    fill = all[first + 5]
  }
}

/// `content` in `colours` of the system's theme, on their ground.
struct Coloured<Content: View>: View {
  let colours: [UInt32]
  @ViewBuilder let content: (SongColours) -> Content

  var body: some View {
    if #available(iOS 17.0, *) {
      OnGround(colours: colours, content: content)
    } else {
      Padded(colours: colours, content: content)
    }
  }
}

@available(iOS 17.0, *)
private struct OnGround<Content: View>: View {
  let colours: [UInt32]
  let content: (SongColours) -> Content

  @Environment(\.colorScheme) private var scheme
  @Environment(\.showsWidgetContainerBackground) private var grounded
  @Environment(\.widgetRenderingMode) private var mode

  var body: some View {
    let own = SongColours(colours, dark: scheme == .dark)
    // The margins are the system's.
    content(grounded && mode == .fullColor ? own : .bare)
      .containerBackground(for: .widget) { own.ground }
  }
}

private struct Padded<Content: View>: View {
  let colours: [UInt32]
  let content: (SongColours) -> Content

  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let own = SongColours(colours, dark: scheme == .dark)
    content(own)
      .padding(16)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(own.ground)
  }
}

extension UIImage {
  /// The picture in `file`, no larger than a widget of `context`'s size draws
  /// it: the system draws nothing of a widget that holds too large a one.
  static func cover(_ file: URL?, in context: TimelineProviderContext) -> UIImage? {
    let side = min(context.displaySize.width, context.displaySize.height)
    guard let file = file, let source = CGImageSourceCreateWithURL(file as CFURL, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(
        source, 0,
        [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: max(160, side * UIScreen.main.scale),
        ] as CFDictionary)
    else { return nil }
    return UIImage(cgImage: image)
  }
}

/// A square cover, or a note in its place.
struct Cover: View {
  let image: UIImage?
  let colours: SongColours

  /// Nil: concentric with the widget's own corners, which are the system's.
  var corner: CGFloat?

  var body: some View {
    let square = Color.clear.aspectRatio(1, contentMode: .fit).overlay(picture)
    Group {
      if let corner = corner {
        square.clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
      } else {
        square.clipShape(ContainerRelativeShape())
      }
    }
    .accessibilityHidden(true)
  }

  @ViewBuilder private var picture: some View {
    if let image = image {
      if #available(iOS 18.0, *) {
        // On a tinted home screen it would be a plain square.
        Image(uiImage: image).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill()
      } else {
        Image(uiImage: image).resizable().scaledToFill()
      }
    } else {
      ZStack {
        colours.ink.opacity(0.12)
        Image(systemName: "music.note")
          .font(.title3)
          .foregroundColor(colours.ink.opacity(0.6))
      }
    }
  }
}

/// A line over a softer one.
struct TwoLines: View {
  let first: Text
  let second: Text?
  let colours: SongColours
  var large = false
  var quiet = false

  /// Its capitals level with the top of the cover beside it: a line has room of
  /// its own over them.
  var flush = false
  var lines = 1

  @ScaledMetric(relativeTo: .headline) private var over: CGFloat = 4

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      first
        .font((large ? Font.headline : .subheadline).weight(.semibold))
        .foregroundColor(quiet ? colours.soft : colours.ink)
        .lineLimit(flush ? 2 : 1)
      second?
        .font(large ? .subheadline : .footnote)
        .foregroundColor(colours.soft)
        .lineLimit(lines)
    }
    .padding(.top, flush ? -over : 0)
    // Larger, the words would leave no room for the cover.
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .accessibilityElement(children: .combine)
  }
}

/// A button that asks the player for `action`: a circle, or as long as its room.
@available(iOS 17.0, *)
struct PlayerButton: View {
  let action: String
  let glyph: String
  let label: Text
  let colours: SongColours
  var size: CGFloat = 40
  var long = false
  var tall = false
  var main = false

  var body: some View {
    Button(intent: PlayerIntent(action: action)) {
      ButtonFace(glyph: glyph, colours: colours, size: size, long: long, tall: tall, main: main)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
  }
}

@available(iOS 17.0, *)
struct ButtonFace: View {
  let glyph: String
  let colours: SongColours
  let size: CGFloat
  let long: Bool
  var tall = false
  let main: Bool

  @Environment(\.widgetRenderingMode) private var mode

  var body: some View {
    // A tinted home screen has one colour for both: the fill gives way.
    let plain = mode == .fullColor
    Image(systemName: glyph)
      .font(.system(size: size * 0.42))
      .foregroundColor(main && plain ? colours.onAction : colours.ink)
      .frame(width: long ? nil : size, height: tall ? nil : size)
      .frame(maxWidth: long ? .infinity : nil, maxHeight: tall ? .infinity : nil)
      .background(
        Capsule().fill(
          main ? colours.action.opacity(plain ? 1 : 0.35) : colours.fill)
      )
      .contentShape(Capsule())
  }
}
