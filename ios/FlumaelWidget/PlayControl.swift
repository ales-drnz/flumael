import AppIntents
import SwiftUI
import WidgetKit

// The buttons for Control Center, the Lock Screen and the Action button. The
// system gives each its shape: a circle with the glyph alone or, larger, the
// words beside or under it. The song's own colour is on the ones that are on.

@available(iOS 18.0, *)
struct PlayControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "FlumaelPlay", provider: SongNow()) { song in
      ControlWidgetToggle(isOn: song?.playing == true, action: PlayToggle()) {
        song.title
      } valueLabel: { on in
        Label {
          song.artist ?? (on ? Text("Playing") : Text("Paused"))
        } icon: {
          Image(systemName: on ? "pause.fill" : "play.fill")
        }
        .controlWidgetActionHint(on ? "Pause" : "Play")
      }
      .tint(song.tint)
    }
    .displayName("Play or pause")
    .description("Plays the last song again, or pauses it.")
  }
}

@available(iOS 18.0, *)
struct NextControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "FlumaelNext") {
      ControlWidgetButton(action: PlayerIntent(action: "next")) {
        Label("Next song", systemImage: "forward.end.fill")
      }
    }
    .displayName("Next song")
    .description("Goes to the next song.")
  }
}

@available(iOS 18.0, *)
struct PreviousControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "FlumaelPrevious") {
      ControlWidgetButton(action: PlayerIntent(action: "previous")) {
        Label("Previous song", systemImage: "backward.end.fill")
      }
    }
    .displayName("Previous song")
    .description("Goes to the previous song.")
  }
}

@available(iOS 18.0, *)
struct FavouriteControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "FlumaelFavourite", provider: SongNow()) { song in
      ControlWidgetToggle(isOn: song?.favourite == true, action: FavouriteToggle()) {
        song.title
      } valueLabel: { on in
        Label {
          on ? Text("Favourite") : Text("Add to favourites")
        } icon: {
          Image(systemName: on ? "heart.fill" : "heart")
        }
      }
      .tint(song.tint)
      .disabled(song?.favourite == nil)
    }
    .displayName("Favourite")
    .description("Adds the song that is playing to your favourites.")
  }
}

@available(iOS 18.0, *)
struct MixControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "FlumaelMix", provider: FirstMixNow()) { mix in
      ControlWidgetButton(action: PlayerIntent(action: "mix:\(mix?.id ?? "")")) {
        Label {
          mix.map { Text(verbatim: $0.title) } ?? Text("Mix of the day")
        } icon: {
          Image(systemName: "music.note.list")
        }
      }
      .disabled(mix == nil)
    }
    .displayName("Mix of the day")
    .description("Plays the first of your mixes.")
  }
}

@available(iOS 18.0, *)
private struct SongNow: ControlValueProvider {
  let previewValue: NowPlaying? = nil

  func currentValue() async throws -> NowPlaying? { NowPlaying.read() }
}

@available(iOS 18.0, *)
private struct FirstMixNow: ControlValueProvider {
  let previewValue: Mixes.Mix? = nil

  func currentValue() async throws -> Mixes.Mix? { Mixes.read()?.mixes.first }
}

extension NowPlaying? {
  fileprivate var title: Text { map { Text(verbatim: $0.title) } ?? Text(verbatim: "Flumael") }

  fileprivate var artist: Text? {
    flatMap { $0.artist.isEmpty ? nil : Text(verbatim: $0.artist) }
  }

  /// The dark theme's ground, which reads on the white that the system puts
  /// under a control that is on.
  fileprivate var tint: Color { SongColours(self?.colours ?? NowPlaying.neutral, dark: true).ground }
}
