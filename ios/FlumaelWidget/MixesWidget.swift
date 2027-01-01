import SwiftUI
import UIKit
import WidgetKit

/// The day's mixes on the home screen, each with its Play.
struct MixesWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: Mixes.kind, provider: MixesProvider()) { entry in
      MixesView(entry: entry)
    }
    .configurationDisplayName("To listen to")
    .description("Your mixes of the day, each with its Play button.")
    .supportedFamilies(WidgetFamily.all)
  }
}

struct MixesEntry: TimelineEntry {
  struct Mix {
    let mix: Mixes.Mix
    let cover: UIImage?
  }

  let date: Date
  let mixes: [Mix]

  static func now(_ context: TimelineProviderContext) -> MixesEntry {
    let told = Mixes.read()?.mixes ?? []
    return MixesEntry(
      date: Date(),
      mixes: told.enumerated().map { i, mix in
        Mix(mix: mix, cover: UIImage.cover(Mixes.coverFile(i), in: context))
      }
    )
  }
}

/// One entry, until the app says that something changed.
struct MixesProvider: TimelineProvider {
  func placeholder(in context: Context) -> MixesEntry { MixesEntry(date: Date(), mixes: []) }

  func getSnapshot(in context: Context, completion: @escaping (MixesEntry) -> Void) {
    let now = MixesEntry.now(context)
    completion(context.isPreview && now.mixes.isEmpty ? .sample : now)
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<MixesEntry>) -> Void) {
    completion(Timeline(entries: [.now(context)], policy: .never))
  }
}

struct MixesView: View {
  let entry: MixesEntry

  @Environment(\.widgetFamily) private var family
  @ScaledMetric(relativeTo: .caption) private var name: CGFloat = 16

  private var rest: [MixesEntry.Mix] { Array(entry.mixes.dropFirst()) }

  /// The first mix over four others: its box is as tall as its cover asks, and
  /// what is left goes in equal parts above and below it.
  private func large(
    _ first: MixesEntry.Mix, _ room: CGSize, _ colours: SongColours
  ) -> some View {
    let tiles = TileRow.side(room.width, columns: 4) + TileRow.under(name)
    let side = min(
      room.height - tiles - 50 - 2 * FirstMix.inset, (room.width - 3 * FirstMix.inset) * 0.6)
    return VStack(alignment: .leading, spacing: 0) {
      Heading(colours: colours)
      Spacer(minLength: 8)
      FirstMix(mix: first, side: max(0, side))
      Spacer(minLength: 8)
      TileRow(mixes: Array(rest.prefix(4)), columns: 4, colours: colours)
        .frame(height: tiles)
    }
  }

  /// An iPad's: the first mix as tall as the two rows beside it. What is left
  /// of the width goes between the two.
  private func extraLarge(
    _ first: MixesEntry.Mix, _ room: CGSize, _ colours: SongColours
  ) -> some View {
    let gap: CGFloat = 12
    let tile = max(0, (room.height - gap) / 2 - TileRow.under(name))
    let row = tile + TileRow.under(name)
    let rows = Array(rest.prefix(6))
    return HStack(spacing: 0) {
      TallMix(mix: first, height: room.height)
      Spacer(minLength: 12)
      VStack(spacing: gap) {
        ForEach(0..<(rows.count > 3 ? 2 : 1), id: \.self) { i in
          TileRow(mixes: Array(rows.dropFirst(i * 3).prefix(3)), columns: 3, colours: colours)
            .frame(width: TileRow.width(tile, columns: 3), height: row)
        }
      }
    }
  }

  /// The first mix over two rows of three.
  private func tall(
    _ first: MixesEntry.Mix, _ room: CGSize, _ colours: SongColours
  ) -> some View {
    let row = TileRow.side(room.width, columns: 3) + TileRow.under(name)
    let others = Array(rest.prefix(6))
    let rows = others.count > 3 ? 2 : 1
    let left = room.height - CGFloat(rows) * (row + 14) - 50 - 2 * FirstMix.inset
    let side = max(0, min(left, (room.width - 3 * FirstMix.inset) * 0.6))
    return VStack(alignment: .leading, spacing: 0) {
      Heading(colours: colours)
      Spacer(minLength: 8)
      FirstMix(mix: first, side: side)
      ForEach(0..<rows, id: \.self) { i in
        Spacer(minLength: 8)
        TileRow(mixes: Array(others.dropFirst(i * 3).prefix(3)), columns: 3, colours: colours)
          .frame(height: row)
      }
    }
  }

  var body: some View {
    if #available(iOS 17.0, *), family.onLockScreen {
      LockScreenMix(mix: entry.mixes.first?.mix, family: family)
    } else if let first = entry.mixes.first {
      if family == .systemSmall {
        Coloured(colours: first.mix.colours) { SmallMix(mix: first, colours: $0) }
      } else {
        Coloured(colours: Mixes.neutral) { colours in
          GeometryReader { room in
            switch family {
            case _ where family.isTall && entry.mixes.count > 1:
              tall(first, room.size, colours)
            case .systemLarge where entry.mixes.count > 1:
              large(first, room.size, colours)
            case .systemExtraLarge where entry.mixes.count > 1:
              extraLarge(first, room.size, colours)
            case .systemMedium:
              VStack(alignment: .leading, spacing: 10) {
                Heading(colours: colours)
                TileRow(mixes: Array(entry.mixes.prefix(4)), columns: 4, colours: colours)
              }
            default:
              VStack(alignment: .leading, spacing: 10) {
                Heading(colours: colours)
                FirstMix(mix: first, side: room.size.width * 0.55)
                Spacer(minLength: 0)
              }
            }
          }
        }
      }
    } else {
      Coloured(colours: Mixes.neutral) { colours in
        VStack(spacing: 8) {
          AppMark(size: 40)
          Text("Open Flumael for your mixes")
            .font(.footnote.weight(.semibold))
            .multilineTextAlignment(.center)
        }
        .foregroundColor(colours.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
  }
}

private struct Heading: View {
  let colours: SongColours

  var body: some View {
    HStack(spacing: 8) {
      AppMark(size: 22)
      Text("To listen to")
        .font(.subheadline.weight(.semibold))
        .foregroundColor(colours.ink)
        .lineLimit(1)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
  }
}

/// The app's icon, light or dark as the widget is. A tinted home screen would
/// make a plain disc of it, so it keeps its colours there.
private struct AppMark: View {
  let size: CGFloat

  var body: some View {
    Group {
      if #available(iOS 18.0, *) {
        Image("app_icon").resizable().widgetAccentedRenderingMode(.fullColor)
      } else {
        Image("app_icon").resizable()
      }
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }
}

/// The first mix by itself: its cover with Play beside it, over its name.
private struct SmallMix: View {
  let mix: MixesEntry.Mix
  let colours: SongColours

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .top, spacing: 0) {
        Cover(image: mix.cover, colours: colours)
        Spacer(minLength: 8)
        if #available(iOS 17.0, *) {
          PlayMix(mix: mix.mix, colours: colours, size: 36, long: false)
        }
      }
      MixWords(mix: mix.mix, colours: colours)
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}

/// The first mix in a box of its own colours: the same room on every side of
/// its cover, the words from the cover's top and Play down to its foot.
private struct FirstMix: View {
  static let inset: CGFloat = 12

  let mix: MixesEntry.Mix
  let side: CGFloat

  var body: some View {
    MixBox(mix: mix) { colours in
      HStack(spacing: FirstMix.inset) {
        Cover(image: mix.cover, colours: colours, corner: 10)
          .frame(width: side, height: side)
        VStack(alignment: .leading, spacing: 0) {
          MixWords(mix: mix.mix, colours: colours, large: true, lines: 2)
          Spacer(minLength: 8)
          LongPlay(colours: colours)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: side)
      }
    }
  }
}

/// The same, as wide as its cover, with the words and Play on a line under it.
private struct TallMix: View {
  private static let line: CGFloat = 44

  let mix: MixesEntry.Mix
  let height: CGFloat

  var body: some View {
    let side = max(0, height - 3 * FirstMix.inset - TallMix.line)
    MixBox(mix: mix) { colours in
      VStack(spacing: FirstMix.inset) {
        Cover(image: mix.cover, colours: colours, corner: 10)
          .frame(width: side, height: side)
        HStack(spacing: 8) {
          MixWords(mix: mix.mix, colours: colours)
            .frame(maxWidth: .infinity, alignment: .leading)
          if #available(iOS 17.0, *) {
            ButtonFace(
              glyph: "play.fill", colours: colours, size: TallMix.line, long: false, main: true)
          }
        }
        .frame(width: side, height: TallMix.line)
      }
    }
  }
}

private struct LongPlay: View {
  let colours: SongColours

  var body: some View {
    if #available(iOS 17.0, *) {
      // The whole box is the button.
      ButtonFace(glyph: "play.fill", colours: colours, size: 40, long: true, main: true)
    }
  }
}

private struct MixBox<Content: View>: View {
  let mix: MixesEntry.Mix
  @ViewBuilder let content: (SongColours) -> Content

  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let own = SongColours(mix.mix.colours, dark: scheme == .dark)
    if #available(iOS 17.0, *) {
      MixButton(mix: mix, own: own, content: content)
    } else {
      content(own)
        .padding(FirstMix.inset)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(own.ground))
    }
  }
}

@available(iOS 17.0, *)
private struct MixButton<Content: View>: View {
  let mix: MixesEntry.Mix
  let own: SongColours
  let content: (SongColours) -> Content

  @Environment(\.widgetRenderingMode) private var mode

  var body: some View {
    let plain = mode == .fullColor
    Button(intent: PlayerIntent(action: "mix:\(mix.mix.id)")) {
      content(plain ? own : .bare)
        .padding(FirstMix.inset)
        .background(
          RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(plain ? own.ground : .white.opacity(0.12)))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text("Play \(mix.mix.title)"))
  }
}

private struct MixWords: View {
  let mix: Mixes.Mix
  let colours: SongColours
  var large = false
  var lines = 1

  var body: some View {
    TwoLines(
      first: Text(verbatim: mix.title),
      second: mix.artists.isEmpty ? nil : Text(verbatim: mix.artists),
      colours: colours, large: large, flush: large, lines: lines)
  }
}

@available(iOS 17.0, *)
private struct PlayMix: View {
  let mix: Mixes.Mix
  let colours: SongColours
  let size: CGFloat
  let long: Bool

  var body: some View {
    PlayerButton(
      action: "mix:\(mix.id)", glyph: "play.fill", label: Text("Play \(mix.title)"),
      colours: colours, size: size, long: long, main: true)
  }
}

/// Covers with their names under them, as large as the room lets them.
private struct TileRow: View {
  let mixes: [MixesEntry.Mix]
  let columns: Int
  let colours: SongColours

  private static let gap: CGFloat = 10

  static func side(_ width: CGFloat, columns: Int) -> CGFloat {
    (width - CGFloat(columns - 1) * gap) / CGFloat(columns)
  }

  static func width(_ side: CGFloat, columns: Int) -> CGFloat {
    side * CGFloat(columns) + CGFloat(columns - 1) * gap
  }

  /// The name under a cover, as tall as it is drawn at most.
  static func under(_ name: CGFloat) -> CGFloat { 5 + min(name, 24) }

  @ScaledMetric(relativeTo: .caption) private var name: CGFloat = 16

  var body: some View {
    GeometryReader { room in
      let width = TileRow.side(room.size.width, columns: columns)
      let side = max(0, min(width, room.size.height - TileRow.under(name)))
      HStack(alignment: .bottom, spacing: TileRow.gap) {
        ForEach(Array(mixes.enumerated()), id: \.offset) { _, mix in
          if #available(iOS 17.0, *) {
            Button(intent: PlayerIntent(action: "mix:\(mix.mix.id)")) {
              tile(mix, side).frame(width: width, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Play \(mix.mix.title)"))
          } else {
            tile(mix, side).frame(width: width, alignment: .leading)
          }
        }
      }
      .frame(maxHeight: .infinity, alignment: .bottom)
    }
  }

  private func tile(_ mix: MixesEntry.Mix, _ side: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: 5) {
      Cover(image: mix.cover, colours: colours, corner: 12)
        .frame(width: side, height: side)
        .overlay(alignment: .bottomTrailing) {
          Group {
            if #available(iOS 17.0, *) { TintedPlayMark() } else { PlayMark() }
          }
          .padding(5)
        }
      Text(verbatim: mix.mix.title)
        .font(.caption.weight(.medium))
        .foregroundColor(colours.ink)
        .lineLimit(1)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
  }
}

/// The Play in a cover's corner.
private struct PlayMark: View {
  var body: some View {
    Image(systemName: "play.fill")
      .font(.system(size: 11))
      .foregroundColor(.black)
      .frame(width: 24, height: 24)
      .background(Circle().fill(.white))
  }
}

/// A tinted home screen has one colour for all of it: there the glyph is cut
/// out of its circle.
@available(iOS 17.0, *)
private struct TintedPlayMark: View {
  @Environment(\.widgetRenderingMode) private var mode

  var body: some View {
    if mode == .fullColor {
      PlayMark()
    } else {
      Image(systemName: "play.circle.fill")
        .font(.system(size: 24))
        .foregroundColor(.white)
    }
  }
}
