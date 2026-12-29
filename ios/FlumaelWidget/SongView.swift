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

struct SongView: View {
  let entry: SongEntry

  @Environment(\.widgetFamily) private var family
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let colours = SongColours(
      entry.song?.colours ?? NowPlaying.neutral, dark: scheme == .dark
    )
    Group {
      if family == .systemMedium {
        MediumSong(entry: entry, colours: colours)
      } else {
        SmallSong(entry: entry, colours: colours)
      }
    }
    .modifier(Ground(color: colours.ground))
  }
}

/// The cover, and beside it the words over the buttons.
private struct MediumSong: View {
  let entry: SongEntry
  let colours: SongColours

  var body: some View {
    HStack(spacing: 16) {
      Cover(image: entry.cover, colours: colours)
      VStack(alignment: .leading, spacing: 0) {
        Words(entry: entry, colours: colours)
        if #available(iOS 17.0, *) {
          Spacer(minLength: 8)
          HStack(spacing: 8) {
            PlayButton(song: entry.song, colours: colours, size: 40, long: true)
            if entry.song?.ready == true {
              NextButton(colours: colours, size: 40)
            }
          }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
  }
}

/// The cover with the buttons beside it, and the words under them.
private struct SmallSong: View {
  let entry: SongEntry
  let colours: SongColours

  private static let button: CGFloat = 36
  private static let gap: CGFloat = 8

  /// The buttons need iOS 17: before it a press only opens the app.
  private var column: CGFloat {
    if #available(iOS 17.0, *) { return SmallSong.button + SmallSong.gap }
    return 0
  }

  var body: some View {
    VStack(alignment: .leading, spacing: SmallSong.gap) {
      GeometryReader { room in
        let side = max(0, min(room.size.width - column, room.size.height))
        HStack(alignment: .top, spacing: 0) {
          Cover(image: entry.cover, colours: colours)
            .frame(width: side, height: side)
          Spacer(minLength: 0)
          if #available(iOS 17.0, *) {
            VStack(spacing: 0) {
              PlayButton(song: entry.song, colours: colours, size: SmallSong.button, long: false)
              Spacer(minLength: 0)
              // One under the other they need the height of two.
              if entry.song?.ready == true, side >= 2 * SmallSong.button + 4 {
                NextButton(colours: colours, size: SmallSong.button)
              }
            }
            .frame(height: side)
          }
        }
      }
      Words(entry: entry, colours: colours)
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}

private struct Words: View {
  static func time(_ seconds: Int) -> String {
    let (hours, minutes, rest) = (seconds / 3600, seconds / 60 % 60, seconds % 60)
    return hours > 0
      ? String(format: "%d:%02d:%02d", hours, minutes, rest)
      : String(format: "%d:%02d", minutes, rest)
  }

  let entry: SongEntry
  let colours: SongColours

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Group {
        if let song = entry.song {
          Text(verbatim: song.title)
        } else {
          Text(verbatim: "Flumael")
        }
      }
      .font(.subheadline.weight(.semibold))
      .foregroundColor(entry.song?.ready == true ? colours.ink : colours.soft)
      Group {
        if let song = entry.song {
          if !song.ready, let at = song.at, at > 0 {
            let time = Words.time(at)
            Text("Resume from \(time)")
          } else if !song.artist.isEmpty {
            Text(verbatim: song.artist)
          }
        } else {
          Text("Nothing played yet")
        }
      }
      .font(.footnote)
      .foregroundColor(colours.soft)
    }
    .lineLimit(1)
    // Larger, the words would leave no room for the cover.
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .accessibilityElement(children: .combine)
  }
}

private struct Cover: View {
  let image: UIImage?
  let colours: SongColours

  var body: some View {
    Color.clear
      .aspectRatio(1, contentMode: .fit)
      .overlay(picture)
      // Concentric with the widget's own corners, which are the system's.
      .clipShape(ContainerRelativeShape())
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
          .font(.title)
          .foregroundColor(colours.ink.opacity(0.6))
      }
    }
  }
}

/// Play or Pause. With no song yet it is no button, and the press goes to the
/// widget, which opens the app.
@available(iOS 17.0, *)
private struct PlayButton: View {
  let song: NowPlaying?
  let colours: SongColours
  let size: CGFloat
  let long: Bool

  var body: some View {
    let playing = song?.playing == true
    let face = ButtonFace(
      glyph: playing ? "pause.fill" : "play.fill",
      ink: colours.onAction,
      fill: colours.action,
      tintedInk: colours.ink,
      size: size,
      long: long
    )
    Group {
      if song != nil {
        Button(intent: PlayerIntent(action: playing ? "pause" : "play")) { face }
          .buttonStyle(.plain)
      } else {
        face
      }
    }
    .accessibilityLabel(playing ? Text("Pause") : Text("Play"))
  }
}

@available(iOS 17.0, *)
private struct NextButton: View {
  let colours: SongColours
  let size: CGFloat

  var body: some View {
    Button(intent: PlayerIntent(action: "next")) {
      ButtonFace(
        glyph: "forward.end.fill",
        ink: colours.ink,
        fill: colours.fill,
        tintedInk: colours.ink,
        size: size,
        long: false
      )
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text("Next song"))
  }
}

@available(iOS 17.0, *)
private struct ButtonFace: View {
  let glyph: String
  let ink: Color
  let fill: Color
  let tintedInk: Color
  let size: CGFloat
  let long: Bool

  @Environment(\.widgetRenderingMode) private var mode

  var body: some View {
    // A tinted home screen has one colour for both: the fill gives way.
    let plain = mode == .fullColor
    Image(systemName: glyph)
      .font(.system(size: size * 0.42))
      .foregroundColor(plain ? ink : tintedInk)
      .frame(width: long ? nil : size, height: size)
      .frame(maxWidth: long ? .infinity : nil)
      .background(Capsule().fill(fill.opacity(plain ? 1 : 0.2)))
      .contentShape(Capsule())
  }
}

private struct Ground: ViewModifier {
  let color: Color

  func body(content: Content) -> some View {
    if #available(iOS 17.0, *) {
      // The margins are the system's.
      content.containerBackground(for: .widget) { color }
    } else {
      content
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(color)
    }
  }
}
