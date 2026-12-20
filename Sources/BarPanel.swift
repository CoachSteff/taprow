import AppKit

/// The live picture. With the helper allowed, every click and drag becomes a touch on the real bar.
/// Without it, icebar carries out the Control Strip buttons itself and the rest is view-only.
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
        if let image { NSGraphicsContext.current?.cgContext.draw(image, in: bounds) }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseDown(with event: NSEvent) {
        if engine.touchAllowed { engine.touch("down", at: point(event)) } else { carryOut(x: point(event).x) }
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
        switch Control.at(x: x, barWidth: engine.size.width) {
        case .brightness:
            if let now = Brightness.value { slide(now, "sun.min.fill", "sun.max.fill") { Brightness.value = $0 } }
        case .volume:
            if let now = Sound.volume { slide(now, "speaker.fill", "speaker.wave.3.fill") { Sound.volume = $0 } }
        case .mute:
            if let muted = Sound.muted { Sound.muted = !muted }
        case .siri:
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Siri.app"), configuration: .init())
        case nil:
            return
        }
        engine.poke()
    }

    private func slide(_ value: Float, _ low: String, _ high: String, change: @escaping (Float) -> Void) {
        subviews.forEach { $0.removeFromSuperview() }
        let overlay = SliderOverlay(value: value, low: low, high: high, change: change)
        overlay.frame = CGRect(x: bounds.width / 2, y: 0, width: bounds.width / 2, height: bounds.height)
        overlay.autoresizingMask = [.width, .minXMargin]
        addSubview(overlay)
    }
}

/// Floats above every app and never takes the keyboard focus, so the bar keeps showing the
/// buttons of the app you are working in. Drag it by the black edge.
final class BarPanel: NSPanel {
    static let edge = CGSize(width: 14, height: 7)
    private let barSize: CGSize

    init(engine: TouchBarEngine, needsPermission: Bool, target: AnyObject, allow: Selector) {
        barSize = engine.size
        super.init(contentRect: CGRect(origin: .zero, size: engine.size),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isMovableByWindowBackground = true

        let body = NSView()
        body.wantsLayer = true
        body.layer?.backgroundColor = NSColor.black.cgColor
        body.layer?.cornerRadius = 12
        body.layer?.borderWidth = 1
        body.layer?.borderColor = NSColor(white: 1, alpha: 0.14).cgColor
        contentView = body

        let inner: NSView
        if needsPermission {
            let text = NSTextField(labelWithString: "icebar needs Screen Recording permission to show the Touch Bar. It only looks at the bar, never at your screen.")
            text.textColor = .white
            let button = NSButton(title: "Allow…", target: target, action: allow)
            button.appearance = NSAppearance(named: .darkAqua)
            let row = NSStackView(views: [text, button])
            row.spacing = 14
            inner = NSView()
            row.translatesAutoresizingMaskIntoConstraints = false
            inner.addSubview(row)
            NSLayoutConstraint.activate([row.centerXAnchor.constraint(equalTo: inner.centerXAnchor),
                                         row.centerYAnchor.constraint(equalTo: inner.centerYAnchor)])
        } else {
            inner = BarView(engine: engine)
        }
        inner.autoresizingMask = [.width, .height]
        body.addSubview(inner)
        fit()
        inner.frame = body.bounds.insetBy(dx: Self.edge.width, dy: Self.edge.height)
    }

    override var canBecomeKey: Bool { false }

    var bar: BarView? { contentView?.subviews.first as? BarView }

    /// Centres the bar just above the Dock, shrinking it on screens narrower than the bar.
    func fit() {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        let scale = min(1, (screen.width - 2 * Self.edge.width - 16) / barSize.width)
        let size = CGSize(width: barSize.width * scale + 2 * Self.edge.width,
                          height: barSize.height * scale + 2 * Self.edge.height)
        setFrame(CGRect(x: screen.midX - size.width / 2, y: screen.minY + 8, width: size.width, height: size.height), display: true)
    }
}
