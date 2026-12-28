import Foundation
import ImageIO

/// Small copies of diary photos. Works on its own actor and keeps the last 200.
actor PhotoShelf {
    private let folder: URL
    private var small: [String: CGImage] = [:]
    private var order: [String] = []

    init(folder: URL) {
        self.folder = folder
    }

    func image(_ name: String, side: Int) -> CGImage? {
        let key = "\(name)-\(side)"
        if let image = small[key] { return image }
        guard let source = CGImageSourceCreateWithURL(folder.appending(path: name) as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        small[key] = image
        order.append(key)
        if order.count > 200 { small[order.removeFirst()] = nil }
        return image
    }
}
