import AppKit

/// Where everything goes. The strip is as wide as the screen; the Touch Bar picture keeps its own size.
/// The Control Strip is always at the right edge, and the app's buttons move to the left edge.
enum BarLayout {
    static let edge = CGSize(width: 14, height: 7)
    static let bar = CGSize(width: 1085, height: 30)

    /// The black strip on screen: as low as the Dock allows.
    static func strip(screen: CGRect, visible: CGRect) -> CGRect {
        // A hidden Dock can still keep a few points for itself.
        let bottom = visible.minY - screen.minY < 10 ? screen.minY : visible.minY
        return CGRect(x: screen.minX, y: bottom, width: screen.width, height: bar.height * scale(screen.width - 2 * edge.width) + 2 * edge.height)
    }

    /// Only shrinks, on screens narrower than the bar.
    static func scale(_ width: CGFloat) -> CGFloat { min(1, width / bar.width) }

    /// The bar as grey values, 2 pixels per point.
    static func grey(_ image: CGImage) -> [UInt8] {
        let width = Int(bar.width) * 2, height = Int(bar.height) * 2
        var pixels = [UInt8](repeating: 0, count: width * height)
        pixels.withUnsafeMutableBytes { buffer in
            CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)?
                .draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return pixels
    }

    /// Where the picture can be split: just left of the collapsed Control Strip. nil when something else
    /// is open there, such as a slider or the full strip; then the bar stays in one piece.
    static func split(_ image: CGImage) -> CGFloat? {
        let pixels = grey(image), width = Int(bar.width) * 2
        func black(_ x: Int) -> Bool { stride(from: 2, to: 60, by: 4).allSatisfy { pixels[$0 * width + x] < 24 } }
        var start = width - 10
        while start > 0, !black(start - 1) { start -= 1 }
        // An arrow of 16 points and one to four buttons of 72, with a black gap on the left.
        let size = bar.width - CGFloat(start) / 2
        guard (1...4).contains(where: { abs(size - 16 - 72 * CGFloat($0)) <= 3 }),
              start > 20, (start - 20..<start).allSatisfy(black) else { return nil }
        return CGFloat(start) / 2 - 2
    }

    /// Where a part of the picture right of the split is drawn, in a view of this width.
    static func drawn(_ part: CGRect, width: CGFloat) -> CGRect {
        let scale = scale(width), room = width / scale - bar.width
        return CGRect(x: (part.minX + room) * scale, y: part.minY * scale, width: part.width * scale, height: part.height * scale)
    }

    /// How far a click at x in a view of this width is from the same spot in the picture; nil in the empty middle.
    static func shift(x: CGFloat, width: CGFloat, split: CGFloat?) -> CGFloat? {
        let room = width - bar.width
        if x >= room + (split ?? 0) { return room }
        if let split, x < split { return 0 }
        return nil
    }
}
