import CarPlay
import MediaPlayer

/// The car's player. The song, its cover and the usual controls are those of
/// the media session (mpv_audio_kit); here are the buttons that a car has of
/// its own.
@MainActor
enum CarPlayPlayer {
  private static let commands = MPRemoteCommandCenter.shared()

  /// Only the buttons that do something now: a room's guest has no order to
  /// change.
  static func show() {
    let player = CPNowPlayingTemplate.shared
    player.isUpNextButtonEnabled = false
    player.isAlbumArtistButtonEnabled = false
    var buttons: [CPNowPlayingButton] = []
    if commands.changeShuffleModeCommand.isEnabled {
      buttons.append(
        CPNowPlayingShuffleButton { _ in
          MainActor.assumeIsolated {
            CarPlayLibrary.setShuffle(commands.changeShuffleModeCommand.currentShuffleType == .off)
          }
        })
    }
    if CarPlayLibrary.song.canFavourite, let heart = heart(CarPlayLibrary.song.isFavourite) {
      buttons.append(
        CPNowPlayingImageButton(image: heart) { _ in
          MainActor.assumeIsolated { CarPlayLibrary.turnFavourite() }
        })
    }
    if commands.changeRepeatModeCommand.isEnabled {
      buttons.append(
        CPNowPlayingRepeatButton { _ in
          MainActor.assumeIsolated { CarPlayLibrary.setRepeat(nextRepeat()) }
        })
    }
    player.updateNowPlayingButtons(buttons)
  }

  private static func nextRepeat() -> String {
    switch commands.changeRepeatModeCommand.currentRepeatType {
    case .off: return "all"
    case .all: return "one"
    default: return "off"
    }
  }

  private static func heart(_ full: Bool) -> UIImage? {
    UIImage(
      systemName: full ? "heart.fill" : "heart",
      withConfiguration: UIImage.SymbolConfiguration(
        pointSize: CPNowPlayingButtonMaximumImageSize.height * 0.8, weight: .semibold)
    )
  }
}
