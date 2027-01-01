import SwiftUI
import UIKit
import WidgetKit

@main
struct FlumaelWidgets: WidgetBundle {
  var body: some Widget {
    FlumaelWidget()
    MixesWidget()
    if #available(iOS 18.0, *) {
      PlayControl()
      PreviousControl()
      NextControl()
      FavouriteControl()
      MixControl()
    }
  }
}

/// The song that is playing, on the home screen and on the Lock Screen: from
/// Play alone to the heart, all the buttons and what is up next.
struct FlumaelWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: NowPlaying.kind, provider: SongProvider()) { entry in
      SongView(entry: entry)
    }
    .configurationDisplayName("Now playing")
    .description("The song that is playing, with its buttons and what is up next.")
    .supportedFamilies(WidgetFamily.all)
  }
}

extension WidgetFamily {
  /// Every size that the system has.
  static var all: [WidgetFamily] {
    var all: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge]
    if #available(iOS 17.0, *) {
      all += [.accessoryCircular, .accessoryRectangular, .accessoryInline]
    }
    #if compiler(>=6.4)
      if #available(iOS 27.0, *) { all.append(.systemExtraLargePortrait) }
    #endif
    return all
  }

  /// The tallest, which came with iOS 27: an older Xcode does not know it.
  var isTall: Bool {
    #if compiler(>=6.4)
      if #available(iOS 27.0, *) { return self == .systemExtraLargePortrait }
    #endif
    return false
  }
}

struct SongEntry: TimelineEntry {
  let date: Date
  let song: NowPlaying?
  let cover: UIImage?
  var next: [Next] = []

  /// A song that is up next, with its cover.
  struct Next {
    let next: NowPlaying.Next
    let cover: UIImage?
  }

  static func now(_ context: TimelineProviderContext) -> SongEntry {
    let song = NowPlaying.read()
    let cover = song == nil ? nil : UIImage.cover(NowPlaying.coverFile, in: context)
    let next = song == nil ? [] : NowPlaying.readNext()
    return SongEntry(
      date: Date(), song: song, cover: cover,
      next: next.enumerated().map { i, song in
        Next(next: song, cover: UIImage.cover(NowPlaying.nextCover(i), in: context))
      }
    )
  }
}

/// One entry, until the app says that something changed.
struct SongProvider: TimelineProvider {
  func placeholder(in context: Context) -> SongEntry {
    SongEntry(date: Date(), song: nil, cover: nil)
  }

  func getSnapshot(in context: Context, completion: @escaping (SongEntry) -> Void) {
    let now = SongEntry.now(context)
    completion(context.isPreview && now.song == nil ? .sample : now)
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<SongEntry>) -> Void) {
    completion(Timeline(entries: [.now(context)], policy: .never))
  }
}
