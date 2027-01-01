import CarPlay
import ImageIO
import UIKit

/// The covers of the car's lists, and what stands where there is none.
@MainActor
enum CarPlayCovers {
  private static let kept: NSCache<NSString, UIImage> = {
    let cache = NSCache<NSString, UIImage>()
    cache.countLimit = 200
    return cache
  }()

  /// Reading a picture, never on the main thread.
  private static let work = DispatchQueue(label: "flumael.car.covers", qos: .userInitiated)

  static func cover(_ art: String, side: CGFloat, scale: CGFloat) async -> UIImage? {
    let pixels = Int(side * scale)
    let key = "\(pixels) \(art)" as NSString
    if let image = kept.object(forKey: key) { return image }
    guard let data = await CarPlayLibrary.cover(art, pixels: pixels) else { return nil }
    let image: UIImage? = await withCheckedContinuation { continuation in
      work.async { continuation.resume(returning: read(data, pixels: pixels, scale: scale)) }
    }
    if let image = image { kept.setObject(image, forKey: key) }
    return image
  }

  nonisolated private static func read(_ data: Data, pixels: Int, scale: CGFloat) -> UIImage? {
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: pixels,
    ]
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else { return nil }
    return UIImage(cgImage: image, scale: scale, orientation: .up)
  }

  /// A quiet square with its symbol, in the light and in the dark.
  static func blank(_ icon: String?, side: CGFloat, scale: CGFloat) -> UIImage {
    let key = "\(side) \(scale) \(icon ?? "")" as NSString
    if let image = kept.object(forKey: key) { return image }
    let asset = UIImageAsset()
    for style in [UIUserInterfaceStyle.light, .dark] {
      let traits = UITraitCollection(traitsFrom: [
        UITraitCollection(userInterfaceStyle: style), UITraitCollection(displayScale: scale),
      ])
      asset.register(draw(icon, side: side, traits: traits), with: traits)
    }
    let image = asset.image(with: UITraitCollection(displayScale: scale))
    kept.setObject(image, forKey: key)
    return image
  }

  private static func draw(
    _ icon: String?, side: CGFloat, traits: UITraitCollection
  ) -> UIImage {
    let square = CGRect(x: 0, y: 0, width: side, height: side)
    return UIGraphicsImageRenderer(bounds: square, format: .init(for: traits)).image { context in
      UIColor.tertiarySystemFill.resolvedColor(with: traits).setFill()
      context.fill(square)
      let symbol = symbol(icon)?
        .applyingSymbolConfiguration(.init(pointSize: side * 0.4, weight: .regular))?
        .withTintColor(UIColor.secondaryLabel.resolvedColor(with: traits), renderingMode: .alwaysOriginal)
      guard let symbol = symbol else { return }
      symbol.draw(
        at: CGPoint(x: (side - symbol.size.width) / 2, y: (side - symbol.size.height) / 2))
    }
  }

  static func symbol(_ icon: String?) -> UIImage? {
    let name: String
    switch icon {
    case "forYou": name = "sparkles"
    case "playlists": name = "music.note.list"
    case "library": name = "square.stack.fill"
    case "downloads": name = "arrow.down.circle.fill"
    case "albums": name = "square.stack"
    case "artists": name = "music.mic"
    case "favourites": name = "heart.fill"
    default: name = "music.note"
    }
    return UIImage(systemName: name)
  }
}
