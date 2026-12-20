import AppKit

/// An engine without the simulated Touch Bar: it records touches instead of sending them.
private final class FakeEngine: TouchBarEngine {
    var allowed = true
    var touches: [String] = []
    var clicks = 0
    var retries = 0
    var onRetry: (() -> Void)?
    override var touchAllowed: Bool { allowed }
    override func touch(_ kind: String, at point: CGPoint) { touches.append(kind) }
    override func retry() { retries += 1; onRetry?() }
}

private func png(_ grey: CGFloat) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 8, pixelsHigh: 2, bitsPerSample: 8, samplesPerPixel: 1,
                               hasAlpha: false, isPlanar: false, colorSpaceName: .deviceWhite, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.setColor(NSColor(deviceWhite: grey, alpha: 1), atX: 0, y: 0)
    return rep.representation(using: .png, properties: [:])!
}

private func failed(_ result: CaptureResult) -> Bool { if case .failed = result { true } else { false } }

private func click(_ bar: BarView, x: CGFloat) {
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        let event = NSEvent.mouseEvent(with: type, location: CGPoint(x: x, y: 15), modifierFlags: [], timestamp: 0,
                                       windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        type == .leftMouseDown ? bar.mouseDown(with: event) : bar.mouseUp(with: event)
    }
}

func testCapture() {
    _ = NSApplication.shared
    let engine = FakeEngine(size: BarLayout.bar)
    let good = png(1), other = png(0.5)

    // What a run leaves behind decides what it means.
    engine.runCapture = { _ in .exited(1) }
    check(failed(engine.grab()), "a capture that exits with status 1 fails")
    engine.runCapture = { _ in .exited(0) }
    check(failed(engine.grab()), "a capture that leaves no file fails")
    engine.runCapture = { try? Data("not a picture".utf8).write(to: $0); return .exited(0) }
    check(failed(engine.grab()), "a capture that leaves something other than a picture fails")
    engine.runCapture = { try? good.write(to: $0); return .exited(0) }
    if case .frame = engine.grab() {} else { check(false, "a good capture gives a frame") }
    check(!failed(engine.grab()), "the same picture again is no failure")
    if case .unchanged = engine.grab() {} else { check(false, "the same picture again counts as unchanged") }
    engine.runCapture = { _ in .exited(0) }
    check(failed(engine.grab()), "a capture that leaves no file fails, even after a good one")

    // A capture that hangs is stopped at its time limit.
    let start = Date()
    let run = Capture.run("/bin/sleep", ["7.31"], timeLimit: 0.3)
    check(run == .timedOut, "a capture still running after its time limit times out")
    check(Date().timeIntervalSince(start) < 2, "a capture that hangs is stopped within its time limit")
    let search = Process()
    search.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
    search.arguments = ["-f", "sleep 7.31"]
    try? search.run()
    search.waitUntilExit()
    check(search.terminationStatus == 1, "the capture that hung was terminated")
    check(failed(CaptureResult(run, data: good, last: nil)), "a capture that timed out fails")
    check(Capture.run("/usr/bin/false", [], timeLimit: 3) == .exited(1), "the exit status of the capture is kept")

    // Three failures in a row, and the bar says the picture stopped updating.
    var health = CaptureHealth()
    health.record(.failed("x")); health.record(.failed("x")); health.record(.unchanged)
    check(health.failures == 0 && !health.stale, "an unchanged picture ends a run of failures")

    engine.warmingUpUntil = Date().addingTimeInterval(60)
    for _ in 1...3 { engine.handle(.failed("x")) }
    check(engine.health.failures == 0, "while the simulated bar is still starting, a capture that finds none is no failure")
    engine.warmingUpUntil = .distantPast

    let bar = BarView(engine: engine)
    engine.onClick = { engine.clicks += 1 }
    engine.handle(.failed("x"))
    engine.handle(.failed("x"))
    check(!bar.stale && bar.subviews.isEmpty, "two failures leave the bar as it is")
    engine.handle(.failed("x"))
    let status = bar.subviews.first as? StaleOverlay
    check(bar.stale && status != nil, "three failures in a row show that the picture stopped updating")

    click(bar, x: 100)
    bar.tap(x: 100)
    check(engine.touches.isEmpty && engine.clicks == 0, "while it shows, a click sends no touch")
    engine.allowed = false
    click(bar, x: 100)
    check(bar.subviews.count == 1 && bar.subviews.first === status && engine.clicks == 0,
          "while it shows, a click carries out no Essentials action")

    // Retry, or the next good capture, brings the bar back.
    let image = NSBitmapImageRep(data: other)!.cgImage!
    engine.onRetry = { engine.handle(.frame(image)) }
    status?.button.performClick(nil)
    check(engine.retries == 1, "Retry captures again")
    check(!bar.stale && bar.subviews.isEmpty, "a good frame after Retry restores the picture")
    click(bar, x: 100)
    check(bar.subviews.first is MessageOverlay, "after Retry a click carries out its Essentials action again")
    engine.allowed = true
    click(bar, x: 100)
    check(engine.touches == ["down", "up"] && engine.clicks == 1, "after Retry a click sends its touch again")

    for _ in 1...4 { engine.handle(.failed("x")) }
    check(bar.stale, "the bar goes stale again after three more failures")
    engine.handle(.frame(image))
    check(!bar.stale && bar.subviews.isEmpty, "the next good capture restores the picture by itself")
    click(bar, x: 100)
    check(engine.touches.count == 4 && engine.clicks == 2, "after that a click sends its touch again")
}
