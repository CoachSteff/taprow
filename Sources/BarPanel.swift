import AppKit

/// The live picture. With the helper allowed, every click and drag becomes a touch on the real bar.
/// Without it, Taprow carries out the Control Strip buttons itself and the rest is view-only.
final class BarView: NSView {
    private let engine: TouchBarEngine
    private var image: CGImage?

    init(engine: TouchBarEngine) {
        self.engine = engine
        super.init(frame: CGRect(origin: .zero, size: engine.size))
        engine.onFrame = { [weak self] image in
            self?.image = image
            self?.needsDisplay = true
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        guard let image, let context = NSGraphicsContext.current?.cgContext else { return }
        context.interpolationQuality = .high
        context.draw(image, in: bounds)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseDown(with event: NSEvent) {
        if engine.touchAllowed { engine.touch("down", at: point(event)); engine.onClick?() } else { carryOut(x: point(event).x) }
    }
    override func mouseDragged(with event: NSEvent) { if engine.touchAllowed { engine.touch("drag", at: point(event)) } }
    override func mouseUp(with event: NSEvent) { if engine.touchAllowed { engine.touch("up", at: point(event)) } }

    private func point(_ event: NSEvent) -> CGPoint {
        let p = convert(event.locationInWindow, from: nil)
        return CGPoint(x: p.x * engine.size.width / bounds.width, y: p.y * engine.size.height / bounds.height)
    }

    /// A short tap, for the checks in --snapshot.
    func tap(x: CGFloat) {
        guard engine.touchAllowed else { return carryOut(x: x) }
        engine.touch("down", at: CGPoint(x: x, y: 15))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [engine] in engine.touch("up", at: CGPoint(x: x, y: 15)) }
    }

    private func carryOut(x: CGFloat) {
        switch Control.at(x: x, barWidth: engine.size.width, image: image) {
        case .brightness:
            if let now = Brightness.value { slide(now, "sun.min.fill", "sun.max.fill") { Brightness.value = $0 } }
            else { say("This display doesn’t let your Mac change its brightness.") }
        case .volume:
            if let now = Sound.volume { slide(now, "speaker.fill", "speaker.wave.3.fill") { Sound.volume = $0 } }
            else { say("This sound output has no volume your Mac can change.") }
        case .mute:
            if let muted = Sound.muted { Sound.muted = !muted }
            else { say("Your Mac can’t mute this sound output.") }
        case .siri:
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Siri.app"), configuration: .init())
        case nil:
            say("This button needs Taprow Touch.", button: "Set Up…") { [engine] in engine.onSetup?() }
            return
        }
        engine.onClick?()
        engine.poke()
    }

    private func say(_ text: String, button: String? = nil, action: (() -> Void)? = nil) {
        subviews.forEach { $0.removeFromSuperview() }
        let overlay = MessageOverlay(text, size: max(13, bounds.height * 0.36), button: button, action: action)
        overlay.frame = bounds
        overlay.autoresizingMask = [.width, .height]
        addSubview(overlay)
    }

    private func slide(_ value: Float, _ low: String, _ high: String, change: @escaping (Float) -> Void) {
        subviews.forEach { $0.removeFromSuperview() }
        let overlay = SliderOverlay(value: value, low: low, high: high, change: change)
        overlay.frame = CGRect(x: bounds.width / 2, y: 0, width: bounds.width / 2, height: bounds.height)
        overlay.autoresizingMask = [.width, .minXMargin]
        addSubview(overlay)
    }
}

/// Where the bar goes: the full width of the screen, as low as the Dock allows.
enum BarLayout {
    static let edge: CGFloat = 6

    /// The black strip on screen, and the picture inside it.
    static func frames(screen: CGRect, visible: CGRect, bar: CGSize) -> (strip: CGRect, picture: CGRect) {
        // On very wide screens the bar would get too tall, so there the picture stops growing and is centred.
        let scale = min((screen.width - 2 * edge) / bar.width, screen.height * 0.06 / bar.height)
        let picture = CGSize(width: bar.width * scale, height: bar.height * scale)
        // A hidden Dock can still keep a few points for itself.
        let bottom = visible.minY - screen.minY < 10 ? screen.minY : visible.minY
        return (CGRect(x: screen.minX, y: bottom, width: screen.width, height: picture.height + 2 * edge),
                CGRect(x: (screen.width - picture.width) / 2, y: edge, width: picture.width, height: picture.height))
    }
}

/// Stays above every app and never takes the keyboard focus, so the bar keeps showing the
/// buttons of the app you are working in.
final class BarPanel: NSPanel {
    private let barSize: CGSize

    init(engine: TouchBarEngine) {
        barSize = engine.size
        super.init(contentRect: CGRect(origin: .zero, size: engine.size),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        // Just below the Dock, so a hidden Dock slides over the bar and stays usable.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) - 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        backgroundColor = .black
        hasShadow = false
        hidesOnDeactivate = false
        isMovable = false
        contentView = NSView()
        contentView?.wantsLayer = true
        contentView?.layer?.backgroundColor = NSColor.black.cgColor
        contentView?.addSubview(BarView(engine: engine))
        fit()
    }

    override var canBecomeKey: Bool { false }

    var bar: BarView? { contentView?.subviews.first as? BarView }

    func fit() {
        guard let screen = NSScreen.screens.first else { return }
        let (strip, picture) = BarLayout.frames(screen: screen.frame, visible: screen.visibleFrame, bar: barSize)
        if frame != strip { setFrame(strip, display: true) }
        if bar?.frame != picture { bar?.frame = picture }
    }
}
