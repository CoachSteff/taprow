import AppKit

// Real `screencapture -b` frames; Tests/fixtures/README.md says how each was made.
private func fixture(_ name: String) -> CGImage {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("fixtures/\(name).png")
    return CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(url as CFURL, nil)!, 0, nil)!
}

/// A copy of the image with grey rectangles painted over it, in bar points.
private func painted(_ image: CGImage, grey: CGFloat, _ rects: [CGRect]) -> CGImage {
    let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    context.scaleBy(x: 2, y: 2)
    context.setFillColor(gray: grey, alpha: 1)
    context.fill(rects)
    return context.makeImage()!
}

func testControls() {
    let order = [Control.brightness, .volume, .mute, .siri].map(\.rawValue)
    let all = stride(from: CGFloat(0), to: 1085, by: 0.5)

    // Collapsed with four buttons of 72 points: the centres, and nothing left of the strip.
    let four = fixture("collapsed-four")
    for (k, control) in [Control.siri, .mute, .volume, .brightness].enumerated() {
        let x = 1085 - 36 - 72 * CGFloat(k)
        check(Control.at(x: x, image: four, strip: order) == control, "four: \(control) at \(x)")
    }
    check(all.filter { $0 < 1085 - 288 }.allSatisfy { Control.at(x: $0, image: four, strip: order) == nil }, "four: nothing left of the strip")

    // Five of 57.6: an app's own button on the left (here Now Playing) does nothing.
    for name in ["collapsed-five", "collapsed-five-app"] {
        let five = fixture(name)
        for (k, control) in [Control.siri, .mute, .volume, .brightness, nil].enumerated() {
            let x = 1085 - 28.8 - 57.6 * CGFloat(k)
            check(Control.at(x: x, image: five, strip: order) == control, "\(name): \(control.map { "\($0)" } ?? "none") at \(x)")
        }
    }

    // The order passed in decides, not this Mac's settings.
    let reordered = fixture("reordered"), custom = [Control.siri, .mute, .brightness, .volume].map(\.rawValue)
    for (k, control) in [Control.volume, .brightness, .mute, .siri].enumerated() {
        let x = 1085 - 36 - 72 * CGFloat(k)
        check(Control.at(x: x, image: reordered, strip: custom) == control, "reordered: \(control) at \(x)")
    }

    // No collapsed strip at full size, no picture, or lines that fit neither: nothing anywhere.
    for name in ["expanded", "slider", "collapsed-three"] {
        let image = fixture(name)
        check(all.allSatisfy { Control.at(x: $0, image: image, strip: order) == nil }, "\(name): nothing anywhere")
    }
    check(all.allSatisfy { Control.at(x: $0, image: nil, strip: order) == nil }, "no picture: nothing anywhere")
    // Extra dark lines where five buttons would meet, above and below the symbols only.
    let both = painted(four, grey: 0, (1...4).flatMap { n in [0, 20].map { CGRect(x: 1085 - 57.6 * CGFloat(n) - 1, y: $0, width: 2, height: 10) } })
    let none = painted(four, grey: 0.25, [CGRect(x: 1085 - 288, y: 0, width: 288, height: 30)])
    check(Control.buttonWidth(in: four) == 72 && Control.buttonWidth(in: fixture("collapsed-five")) == 57.6, "the fixtures are clear")
    check(BarLayout.split(both) != nil && BarLayout.split(none) != nil, "the painted strips still look collapsed")
    check(Control.buttonWidth(in: both) == nil, "lines for four and for five: neither")
    check(Control.buttonWidth(in: none) == nil, "no lines at all: neither")
    check(all.allSatisfy { Control.at(x: $0, image: both, strip: order) == nil }, "lines for four and five: nothing anywhere")
}
