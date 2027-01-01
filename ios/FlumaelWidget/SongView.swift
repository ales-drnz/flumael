import SwiftUI
import UIKit
import WidgetKit

struct SongView: View {
  let entry: SongEntry

  @Environment(\.widgetFamily) private var family

  var body: some View {
    if #available(iOS 17.0, *), family.onLockScreen {
      LockScreenSong(entry: entry, family: family)
    } else {
      Coloured(colours: entry.song?.colours ?? NowPlaying.neutral) { colours in
        switch family {
        case _ where family.isTall:
          TallSong(entry: entry, colours: colours)
        case .systemMedium:
          MediumSong(entry: entry, colours: colours)
        case .systemLarge:
          LargeSong(entry: entry, colours: colours)
        case .systemExtraLarge:
          ExtraLargeSong(entry: entry, colours: colours)
        default:
          SmallSong(entry: entry, colours: colours)
        }
      }
    }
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
        TitleAndHeart(entry: entry, colours: colours)
        Spacer(minLength: 8)
        Transport(entry: entry, colours: colours)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
  }
}

/// The medium one over what is up next or, with nothing, the small one's shape
/// at this size.
private struct LargeSong: View {
  let entry: SongEntry
  let colours: SongColours

  var body: some View {
    if entry.next.isEmpty {
      VStack(alignment: .leading, spacing: 16) {
        CoverAndColumn(entry: entry, colours: colours)
        TitleAndHeart(entry: entry, colours: colours)
          .fixedSize(horizontal: false, vertical: true)
      }
    } else {
      VStack(alignment: .leading, spacing: 16) {
        MediumSong(entry: entry, colours: colours).frame(height: 112)
        UpNext(entry: entry, colours: colours)
      }
    }
  }
}

/// The cover, and beside it a Play as tall as it is, over Previous and Next.
private struct CoverAndColumn: View {
  let entry: SongEntry
  let colours: SongColours

  private static let button: CGFloat = 44
  private static let gap: CGFloat = 12

  private var column: CGFloat {
    if #available(iOS 17.0, *) { return CoverAndColumn.button + CoverAndColumn.gap }
    return 0
  }

  var body: some View {
    GeometryReader { room in
      let side = max(0, min(room.size.width - column, room.size.height))
      HStack(spacing: 0) {
        Cover(image: entry.cover, colours: colours).frame(width: side, height: side)
        Spacer(minLength: 0)
        if #available(iOS 17.0, *) {
          VStack(spacing: 6) {
            PlayButton(
              song: entry.song, colours: colours, size: CoverAndColumn.button, long: false,
              tall: true)
            if entry.song?.ready == true {
              PlayerButton(
                action: "previous", glyph: "backward.end.fill", label: Text("Previous song"),
                colours: colours, size: CoverAndColumn.button)
              NextButton(colours: colours, size: CoverAndColumn.button)
            }
          }
          .frame(height: side)
        }
      }
    }
  }
}

/// The cover over all the width, and under it all the rest.
private struct TallSong: View {
  let entry: SongEntry
  let colours: SongColours

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Cover(image: entry.cover, colours: colours)
        .frame(maxWidth: .infinity)
        .layoutPriority(entry.next.isEmpty ? 0 : 1)
      TitleAndHeart(entry: entry, colours: colours)
        .fixedSize(horizontal: false, vertical: true)
      Transport(entry: entry, colours: colours, size: 48)
      if !entry.next.isEmpty { UpNext(entry: entry, colours: colours) }
    }
  }
}

/// An iPad's: the cover as tall as the widget.
private struct ExtraLargeSong: View {
  let entry: SongEntry
  let colours: SongColours

  var body: some View {
    HStack(spacing: 20) {
      Cover(image: entry.cover, colours: colours)
      VStack(alignment: .leading, spacing: 12) {
        TitleAndHeart(entry: entry, colours: colours)
        if entry.next.isEmpty { Spacer(minLength: 0) }
        Transport(entry: entry, colours: colours, size: 48)
        if !entry.next.isEmpty { UpNext(entry: entry, colours: colours) }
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

struct Words: View {
  static func time(_ seconds: Int) -> String {
    let (hours, minutes, rest) = (seconds / 3600, seconds / 60 % 60, seconds % 60)
    return hours > 0
      ? String(format: "%d:%02d:%02d", hours, minutes, rest)
      : String(format: "%d:%02d", minutes, rest)
  }

  let entry: SongEntry
  let colours: SongColours
  var large = false

  private var second: Text? {
    guard let song = entry.song else { return Text("Nothing played yet") }
    if !song.ready, let at = song.at, at > 0 {
      let time = Words.time(at)
      return Text("Resume from \(time)")
    }
    return song.artist.isEmpty ? nil : Text(verbatim: song.artist)
  }

  var body: some View {
    TwoLines(
      first: Text(verbatim: entry.song?.title ?? "Flumael"),
      second: second,
      colours: colours,
      large: large,
      quiet: entry.song?.ready != true,
      flush: large
    )
  }
}

private struct TitleAndHeart: View {
  let entry: SongEntry
  let colours: SongColours

  var body: some View {
    HStack(alignment: .top, spacing: 8) {
      Words(entry: entry, colours: colours, large: true)
        .frame(maxWidth: .infinity, alignment: .leading)
      if #available(iOS 17.0, *), let song = entry.song, song.ready, let full = song.favourite {
        Button(intent: PlayerIntent(action: "favourite")) {
          Image(systemName: full ? "heart.fill" : "heart")
            .font(.system(size: 21, weight: .medium))
            .foregroundColor(colours.ink)
            .frame(width: 40, height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Pressed in 40, and drawn level with the cover's top and Next's side.
        .padding(EdgeInsets(top: -10, leading: -8, bottom: -10, trailing: -9))
        .accessibilityLabel(full ? Text("Remove from favourites") : Text("Add to favourites"))
      }
    }
  }
}

/// Previous, a long Play and Next; Play alone while the player has no song.
private struct Transport: View {
  let entry: SongEntry
  let colours: SongColours
  var size: CGFloat = 40

  var body: some View {
    if #available(iOS 17.0, *) {
      let ready = entry.song?.ready == true
      HStack(spacing: 6) {
        if ready {
          PlayerButton(
            action: "previous", glyph: "backward.end.fill", label: Text("Previous song"),
            colours: colours, size: size)
        }
        PlayButton(song: entry.song, colours: colours, size: size, long: true)
        if ready { NextButton(colours: colours, size: size) }
      }
    }
  }
}

/// As many of the songs up next as there is room for.
private struct UpNext: View {
  let entry: SongEntry
  let colours: SongColours

  private static let gap: CGFloat = 8
  @ScaledMetric(relativeTo: .footnote) private var heading: CGFloat = 18
  @ScaledMetric(relativeTo: .subheadline) private var row: CGFloat = 40

  var body: some View {
    GeometryReader { room in
      let count = Int((room.size.height - heading) / (max(44, row) + UpNext.gap))
      VStack(alignment: .leading, spacing: UpNext.gap) {
        Text("Up next")
          .font(.footnote.weight(.semibold))
          .foregroundColor(colours.soft)
          .frame(height: heading)
        ForEach(Array(entry.next.prefix(max(0, count)).enumerated()), id: \.offset) { _, song in
          if #available(iOS 17.0, *), entry.song?.ready == true {
            Button(intent: PlayerIntent(action: "jump:\(song.next.id)")) { line(song) }
              .buttonStyle(.plain)
          } else {
            line(song)
          }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
    }
  }

  private func line(_ song: SongEntry.Next) -> some View {
    HStack(spacing: 10) {
      Cover(image: song.cover, colours: colours, corner: 10).frame(width: 44, height: 44)
      TwoLines(
        first: Text(verbatim: song.next.title),
        second: song.next.artist.isEmpty ? nil : Text(verbatim: song.next.artist),
        colours: colours,
        quiet: entry.song?.ready != true
      )
      Spacer(minLength: 0)
    }
    .contentShape(Rectangle())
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
  var tall = false

  var body: some View {
    let playing = song?.playing == true
    let glyph = playing ? "pause.fill" : "play.fill"
    let label = playing ? Text("Pause") : Text("Play")
    if song != nil {
      PlayerButton(
        action: playing ? "pause" : "play", glyph: glyph, label: label,
        colours: colours, size: size, long: long, tall: tall, main: true)
    } else {
      ButtonFace(glyph: glyph, colours: colours, size: size, long: long, tall: tall, main: true)
        .accessibilityLabel(label)
    }
  }
}

@available(iOS 17.0, *)
private struct NextButton: View {
  let colours: SongColours
  let size: CGFloat

  var body: some View {
    PlayerButton(
      action: "next", glyph: "forward.end.fill", label: Text("Next song"),
      colours: colours, size: size)
  }
}
