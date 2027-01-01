import UIKit

// What the gallery shows to who has played nothing yet: the showcase's own
// covers and names, of nobody else.

extension SongEntry {
  static var sample: SongEntry {
    let names = ["Slow Kettle", "Paper Boats", "Night Bus", "Old Maps"]
    return SongEntry(
      date: Date(),
      song: NowPlaying(
        title: "Loud Lettuce", artist: "Agnes Skauler", server: "",
        colours: [
          0xFF9F87F3, 0xFF0B041F, 0xFF21183F, 0xFF0B041F, 0xFF9F87F3, 0xFF8E77D9,
          0xFF4A3E76, 0xFFE7DEFF, 0xFFCFC6EA, 0xFFCCBDFF, 0xFF33275E, 0xFF5D5186,
        ],
        playing: true, ready: true, at: nil, favourite: true),
      cover: UIImage(named: "sample_song"),
      next: names.enumerated().map { i, name in
        Next(
          next: NowPlaying.Next(id: "\(i)", title: name, artist: "Agnes Skauler"),
          cover: UIImage(named: "sample_\(i + 1)"))
      })
  }
}

extension MixesEntry {
  static var sample: MixesEntry {
    let names = [
      "Daily Mix 1", "Rediscover", "Deep Cuts", "Fresh Finds", "Daily Mix 2", "On Repeat",
      "Daily Mix 3",
    ]
    return MixesEntry(
      date: Date(),
      mixes: names.enumerated().map { i, name in
        Mix(
          mix: Mixes.Mix(
            id: "\(i)", title: name, artists: "Agnes Skauler",
            colours: [
              0xFF0DB869, 0xFF041F13, 0xFF063620, 0xFF041F13, 0xFF0DB869, 0xFF0CA55F,
              0xFF11512E, 0xFFB1F1C2, 0xFF99D9AC, 0xFF95D5A7, 0xFF00391D, 0xFF246440,
            ]),
          cover: UIImage(named: i == 0 ? "sample_mix" : "sample_\(i)"))
      })
  }
}
