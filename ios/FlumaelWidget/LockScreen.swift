import SwiftUI
import WidgetKit

extension WidgetFamily {
  var onLockScreen: Bool {
    if #available(iOS 16.0, *) {
      return [.accessoryCircular, .accessoryRectangular, .accessoryInline].contains(self)
    }
    return false
  }
}

/// What plays on the Lock Screen, in the one colour the system gives.
@available(iOS 17.0, *)
struct LockScreenSong: View {
  let entry: SongEntry
  let family: WidgetFamily

  private var playing: Bool { entry.song?.playing == true }

  var body: some View {
    LockScreenShape(
      family: family,
      inline: inline,
      glyph: playing ? "pause.fill" : "play.fill",
      label: playing ? Text("Pause") : Text("Play"),
      action: entry.song == nil ? nil : playing ? "pause" : "play"
    ) {
      Words(entry: entry, colours: .bare)
    }
  }

  private var inline: String {
    guard let song = entry.song else { return "Flumael" }
    return song.artist.isEmpty ? song.title : "\(song.title), \(song.artist)"
  }
}

/// The first of the day's mixes, and its Play.
@available(iOS 17.0, *)
struct LockScreenMix: View {
  let mix: Mixes.Mix?
  let family: WidgetFamily

  var body: some View {
    LockScreenShape(
      family: family,
      inline: mix?.title ?? "Flumael",
      glyph: family == .accessoryCircular ? "music.note.list" : "play.fill",
      label: Text("Play \(mix?.title ?? "")"),
      action: mix.map { "mix:\($0.id)" }
    ) {
      TwoLines(
        first: mix.map { Text(verbatim: $0.title) } ?? Text("To listen to"),
        second: mix.map { Text(verbatim: $0.artists) } ?? Text("Open Flumael for your mixes"),
        colours: .bare)
    }
  }
}

/// The three shapes of the Lock Screen: a line, a circle, and words beside the
/// same circle.
@available(iOS 17.0, *)
private struct LockScreenShape<Words: View>: View {
  let family: WidgetFamily
  let inline: String
  let glyph: String
  let label: Text

  /// Nil: there is nothing to play, and a press opens the app.
  let action: String?
  @ViewBuilder let words: () -> Words

  var body: some View {
    Group {
      switch family {
      case .accessoryInline:
        Label {
          Text(verbatim: inline)
        } icon: {
          Image(systemName: "music.note")
        }
      case .accessoryRectangular:
        HStack(spacing: 8) {
          words().frame(maxWidth: .infinity, alignment: .leading)
          button.frame(width: 44, height: 44)
        }
      default:
        button
      }
    }
    .containerBackground(for: .widget) { Color.clear }
  }

  @ViewBuilder private var button: some View {
    if let action = action {
      Button(intent: PlayerIntent(action: action)) { face }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    } else {
      face
    }
  }

  private var face: some View {
    ZStack {
      AccessoryWidgetBackground().clipShape(Circle())
      Image(systemName: glyph)
        .font(.system(size: family == .accessoryRectangular ? 18 : 24, weight: .semibold))
        .widgetAccentable()
    }
  }
}
