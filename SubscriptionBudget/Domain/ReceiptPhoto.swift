import ImageIO
import UIKit

enum ReceiptPhoto {
    static let longestSide = 2_400

    static func shrunk(_ data: Data) -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: longestSide
        ]
        guard
            let source = CGImageSourceCreateWithData(data as CFData, nil),
            let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: 0.6)
    }

    static func joined(_ pages: [UIImage]) -> Data? {
        let pages = pages.filter { $0.size.width > 0 && $0.size.height > 0 }
        guard let width = pages.map(\.size.width).max() else { return nil }
        let heights = pages.map { $0.size.height * width / $0.size.width }
        let height = heights.reduce(0, +)
        let scale = min(1, CGFloat(longestSide) / max(width, height))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: (width * scale).rounded(), height: (height * scale).rounded())
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.6) { _ in
            var top: CGFloat = 0
            for (page, height) in zip(pages, heights) {
                page.draw(in: CGRect(x: 0, y: top, width: size.width, height: height * scale))
                top += height * scale
            }
        }
    }
}
