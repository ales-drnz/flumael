import SwiftUI
import UIKit
import WidgetKit

/// The song that is playing, on the home screen, with Play or Pause and Next.
@main
struct FlumaelWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: NowPlaying.kind, provider: SongProvider()) { entry in
      SongView(entry: entry)
    }
    .configurationDisplayName("Flumael")
    .description("The song that is playing, with Play and Next.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

struct SongEntry: TimelineEntry {
  let date: Date
  let song: NowPlaying?
  let cover: UIImage?

  static func now() -> SongEntry {
    let song = NowPlaying.read()
    let cover = song == nil ? nil : NowPlaying.coverFile.flatMap { UIImage(contentsOfFile: $0.path) }
    return SongEntry(date: Date(), song: song, cover: cover)
  }
}

/// One entry, until the app says that something changed.
struct SongProvider: TimelineProvider {
  func placeholder(in context: Context) -> SongEntry {
    SongEntry(date: Date(), song: nil, cover: nil)
  }

  func getSnapshot(in context: Context, completion: @escaping (SongEntry) -> Void) {
    completion(.now())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<SongEntry>) -> Void) {
    completion(Timeline(entries: [.now()], policy: .never))
  }
}
