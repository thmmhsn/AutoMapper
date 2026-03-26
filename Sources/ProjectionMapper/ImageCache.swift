import AppKit
import Foundation

@MainActor
final class ImageCache {
    static let shared = ImageCache()

    private let cache = NSCache<NSString, NSImage>()

    private init() {}

    func image(for path: String) -> NSImage? {
        let key = path as NSString

        if let cachedImage = cache.object(forKey: key) {
            return cachedImage
        }

        guard let image = NSImage(contentsOfFile: path) else {
            return nil
        }

        cache.setObject(image, forKey: key)
        return image
    }
}
