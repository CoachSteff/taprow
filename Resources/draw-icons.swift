// Draws both icons from plain shapes. Run from the project folder: swift Resources/draw-icons.swift
import AppKit

func draw(touch: Bool, to path: String) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let body = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    let top = touch ? NSColor(red: 0.36, green: 0.47, blue: 0.98, alpha: 1) : NSColor(red: 0.93, green: 0.94, blue: 0.96, alpha: 1)
    let bottom = touch ? NSColor(red: 0.20, green: 0.24, blue: 0.72, alpha: 1) : NSColor(red: 0.70, green: 0.73, blue: 0.78, alpha: 1)
    NSGradient(starting: top, ending: bottom)!.draw(in: body, angle: -90)
    NSColor.black.setFill()
    NSBezierPath(roundedRect: NSRect(x: 160, y: 412, width: 704, height: 200), xRadius: 56, yRadius: 56).fill()
    let keys: [(CGFloat, CGFloat, NSColor)] = [
        (192, 120, NSColor(white: 0.30, alpha: 1)),
        (332, 240, NSColor(red: 0.25, green: 0.55, blue: 1, alpha: 1)),
        (592, 110, NSColor(red: 1, green: 0.62, blue: 0.20, alpha: 1)),
        (722, 110, NSColor(red: 0.98, green: 0.36, blue: 0.48, alpha: 1))]
    for (x, width, color) in keys {
        color.setFill()
        NSBezierPath(roundedRect: NSRect(x: x, y: 444, width: width, height: 136), xRadius: 30, yRadius: 30).fill()
    }
    if touch {
        for (radius, alpha) in [(150.0, 0.28), (96.0, 1.0)] {
            NSColor(white: 1, alpha: alpha).setFill()
            NSBezierPath(ovalIn: NSRect(x: 452 - radius, y: 440 - radius, width: radius * 2, height: radius * 2)).fill()
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}
draw(touch: false, to: "Resources/icon-1024.png")
draw(touch: true, to: "Resources/icon-touch-1024.png")
