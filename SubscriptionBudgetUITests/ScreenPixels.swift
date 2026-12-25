import UIKit

struct ScreenPixels {
    private static let linearized: [Double] = (0...255).map {
        let value = Double($0) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
    private static let smallestTextHeight = 7.0

    private let width: Int
    private let height: Int
    private let scale: Double
    private let bytes: Data

    init?(_ image: UIImage) {
        guard
            let source = image.cgImage,
            let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        let width = source.width, height = source.height
        var bytes = Data(count: width * height * 4)
        let isDrawn = bytes.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard isDrawn else { return nil }
        self.width = width
        self.height = height
        self.scale = Double(image.scale)
        self.bytes = bytes
    }

    func luminance(at point: CGPoint) -> Double {
        let x = min(max(Int(point.x * scale), 0), width - 1)
        let y = min(max(Int(point.y * scale), 0), height - 1)
        return bytes.withUnsafeBytes { Self.luminance($0, at: (y * width + x) * 4) }
    }

    func changedShare(from other: ScreenPixels) -> Double {
        guard width == other.width, height == other.height else { return 1 }
        let step = 4 * 31
        let changed = bytes.withUnsafeBytes { current in
            other.bytes.withUnsafeBytes { previous in
                stride(from: 0, to: current.count, by: step).reduce(into: 0) { count, offset in
                    let difference = Int(current[offset + 1]) - Int(previous[offset + 1])
                    if abs(difference) > 4 { count += 1 }
                }
            }
        }
        return Double(changed * step) / Double(bytes.count)
    }

    func weakestTextContrast(in frame: CGRect) -> Double {
        let columns = max(Int(frame.minX * scale), 0)..<min(Int(frame.maxX * scale), width)
        let rows = max(Int(frame.minY * scale), 0)..<min(Int(frame.maxY * scale), height)
        guard columns.count > 1, rows.count > 1 else { return 1 }
        let contrasts = bytes.withUnsafeBytes { buffer in
            func luminance(_ x: Int, _ y: Int) -> Double {
                Self.luminance(buffer, at: (y * width + x) * 4)
            }
            let corners = [
                luminance(columns.lowerBound, rows.lowerBound),
                luminance(columns.upperBound - 1, rows.lowerBound),
                luminance(columns.lowerBound, rows.upperBound - 1),
                luminance(columns.upperBound - 1, rows.upperBound - 1)
            ].sorted()
            let background = corners[2] - corners[1] < corners[1] - corners[0] ? corners[2] : corners[1]
            return rows.map { y in
                var darkest = background, lightest = background
                for x in columns {
                    let value = luminance(x, y)
                    darkest = min(darkest, value)
                    lightest = max(lightest, value)
                }
                return max(
                    Self.contrast(lightest, background),
                    Self.contrast(background, darkest)
                )
            }
        }
        let lines = contrasts
            .split { $0 < 1.15 }
            .filter { $0.startIndex > 0 && $0.endIndex < contrasts.count }
            .filter { Double($0.count) >= Self.smallestTextHeight * scale }
            .compactMap { $0.max() }
        return lines.min() ?? contrasts.max() ?? 1
    }

    func sketch(of frame: CGRect) -> String {
        stride(from: frame.minY, to: frame.maxY, by: 4).map { y in
            stride(from: frame.minX, to: frame.maxX, by: 2).map { x in
                String(Int(luminance(at: CGPoint(x: x, y: y)) * 9))
            }.joined()
        }.joined(separator: "\n")
    }

    private static func contrast(_ lighter: Double, _ darker: Double) -> Double {
        (lighter + 0.05) / (darker + 0.05)
    }

    private static func luminance(_ buffer: UnsafeRawBufferPointer, at offset: Int) -> Double {
        0.2126 * linearized[Int(buffer[offset])]
            + 0.7152 * linearized[Int(buffer[offset + 1])]
            + 0.0722 * linearized[Int(buffer[offset + 2])]
    }
}
