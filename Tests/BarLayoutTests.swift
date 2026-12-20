import AppKit

private func fixture(_ name: String) -> CGImage {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("fixtures/\(name).png")
    return CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(url as CFURL, nil)!, 0, nil)!
}

/// The layout before esc and the centred middle existed, kept here to prove nothing else moved.
private func oldDrawn(_ part: CGRect, width: CGFloat) -> CGRect {
    let scale = min(1, width / 1085), room = width / scale - 1085
    return CGRect(x: (part.minX + room) * scale, y: part.minY * scale, width: part.width * scale, height: part.height * scale)
}
private func oldShift(x: CGFloat, width: CGFloat, split: CGFloat?) -> CGFloat? {
    let room = width - 1085
    if x >= room + (split ?? 0) { return room }
    if let split, x < split { return 0 }
    return nil
}

func testBarLayout() {
    check(BarLayout.bar.width == 1085 && BarLayout.bar.height == 30, "the bar measures 1085 x 30 points")

    // Esc ends at 64 points in every real frame, followed by black up to 80.
    let width = 2170, height = 60
    for name in ["collapsed-four", "collapsed-five", "collapsed-five-app", "collapsed-three", "reordered"] {
        let grey = BarLayout.grey(fixture(name))
        func black(_ x: Int) -> Bool { (0..<height).allSatisfy { grey[$0 * width + x] < 24 } }
        check(!black(Int(BarLayout.escEnd * 2) - 1), "\(name): esc fills up to its end")
        check((Int(BarLayout.escEnd * 2)..<160).allSatisfy(black), "\(name): black right after esc")
        check(grey[30 * width + 2] > 24 && grey[30 * width + 125] > 24, "\(name): esc at the left edge")
    }

    let split = BarLayout.split(fixture("collapsed-four"))!
    let esc = CGRect(x: 0, y: 0, width: BarLayout.escEnd, height: 30)
    let app = CGRect(x: BarLayout.escEnd, y: 0, width: split - BarLayout.escEnd, height: 30)
    let strip = CGRect(x: split, y: 0, width: 1085 - split, height: 30)
    let wide: [CGFloat] = [1512, 1728, 1511]

    // 1. Esc at the left edge, the Control Strip at the right edge, the app part centred between them.
    for w in wide {
        let (e, a, s) = (BarLayout.drawn(esc, width: w, split: split), BarLayout.drawn(app, width: w, split: split), BarLayout.drawn(strip, width: w, split: split))
        check(e.minX == 0, "\(w): esc starts at the left edge")
        check(s.maxX == w, "\(w): the Control Strip ends at the right edge")
        check(abs((a.minX - e.maxX) - (s.minX - a.maxX)) <= 1, "\(w): the app part is centred, \(a.minX - e.maxX) left and \(s.minX - a.maxX) right")
        check(a.width == app.width && e.width == esc.width && s.width == strip.width, "\(w): nothing is stretched")
    }

    // 2. Every x in a drawn part leads back to the picture point it was drawn from; the gaps lead nowhere.
    for w in wide + [BarLayout.bar.width] {
        let drawn = [esc, app, strip].map { BarLayout.drawn($0, width: w, split: split) }
        for (part, d) in zip([esc, app, strip], drawn) {
            for x in stride(from: d.minX, to: d.maxX, by: 0.5) {
                check(BarLayout.shift(x: x, width: w, split: split) == d.minX - part.minX, "\(w): x \(x) maps back to its picture point")
            }
        }
        let gaps = [drawn[0].maxX..<drawn[1].minX, drawn[1].maxX..<drawn[2].minX]
        for gap in gaps { for x in stride(from: gap.lowerBound, to: gap.upperBound, by: 0.5) {
            check(BarLayout.shift(x: x, width: w, split: split) == nil, "\(w): x \(x) in a gap gives nil")
        } }
    }

    // 3. Without a split, and on a screen no wider than the bar, nothing changed.
    let probes = [esc, app, strip, CGRect(x: 800, y: 3, width: 72, height: 20)]
    for w: CGFloat in [1512, 1085, 900, 600] {
        for p in probes { check(BarLayout.drawn(p, width: w) == oldDrawn(p, width: w), "\(w): drawn without a split is unchanged") }
        for p in probes where w <= 1085 {
            check(BarLayout.drawn(p, width: w, split: split) == oldDrawn(p, width: w), "\(w): drawn on a narrow screen is unchanged")
        }
    }
    for w: CGFloat in [1512, 1085] {
        for x in stride(from: CGFloat(-5), to: w + 5, by: 0.5) {
            check(BarLayout.shift(x: x, width: w, split: nil) == oldShift(x: x, width: w, split: nil), "\(w): shift without a split is unchanged at \(x)")
            if w == 1085 { check(BarLayout.shift(x: x, width: w, split: split) == oldShift(x: x, width: w, split: split), "\(w): shift on a narrow screen is unchanged at \(x)") }
        }
    }
}
