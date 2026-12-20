import AppKit

/// The live picture. Clicks and drags on it become touches in the Touch Bar.
final class BarView: NSView {
    private let engine: TouchBarEngine

    init(engine: TouchBarEngine) {
        self.engine = engine
        super.init(frame: CGRect(origin: .zero, size: engine.size))
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.contentsGravity = .resizeAspect
        engine.onFrame = { [weak self] image in
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            self?.layer?.contents = image
            CATransaction.commit()
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseDown(with event: NSEvent) { forward(event) }
    override func mouseDragged(with event: NSEvent) { forward(event) }
    override func mouseUp(with event: NSEvent) { forward(event) }

    private func forward(_ event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        engine.send(event.type, at: CGPoint(x: p.x * engine.size.width / bounds.width,
                                            y: p.y * engine.size.height / bounds.height))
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

    var barImage: CGImage? {
        (contentView?.subviews.first as? BarView)?.layer?.contents.map { $0 as! CGImage }
    }

    /// Centres the bar just above the Dock, shrinking it on screens narrower than the bar.
    func fit() {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        let scale = min(1, (screen.width - 2 * Self.edge.width - 16) / barSize.width)
        let size = CGSize(width: barSize.width * scale + 2 * Self.edge.width,
                          height: barSize.height * scale + 2 * Self.edge.height)
        setFrame(CGRect(x: screen.midX - size.width / 2, y: screen.minY + 8, width: size.width, height: size.height), display: true)
    }
}
