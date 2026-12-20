import AppKit

/// The live picture. With the helper allowed and every button chosen, every click and drag becomes a touch on the real bar.
/// Without it, Taprow carries out the Control Strip buttons itself and the rest is view-only.
final class BarView: NSView {
    private let engine: TouchBarEngine
    private var image: CGImage?
    private var split: CGFloat?
    private var shift: CGFloat? // of the click going on, so a drag stays in one part of the bar
    private var elements: [Control: EssentialElement] = [:]
    /// While the picture is not updating, a click could land on a button that is no longer there.
    private(set) var stale = false

    init(engine: TouchBarEngine) {
        self.engine = engine
        super.init(frame: CGRect(origin: .zero, size: engine.size))
        engine.onFrame = { [weak self] image in
            self?.image = image
            self?.split = BarLayout.split(image)
            self?.needsDisplay = true
        }
        engine.onStale = { [weak self] stale in self?.show(stale: stale) }
    }

    private func show(stale: Bool) {
        self.stale = stale
        subviews.forEach { $0.removeFromSuperview() }
        guard stale else { return }
        let overlay = StaleOverlay { [engine] in engine.retry() }
        overlay.frame = bounds
        overlay.autoresizingMask = [.width, .height]
        addSubview(overlay)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        guard let image, let context = NSGraphicsContext.current?.cgContext else { return }
        let scale = BarLayout.scale(bounds.width), size = BarLayout.bar
        context.interpolationQuality = .high
        context.scaleBy(x: scale, y: scale)
        let room = bounds.width / scale - size.width
        func part(_ from: CGFloat, _ to: CGFloat, at x: CGFloat) {
            let pixels = CGFloat(image.width) / size.width
            let area = CGRect(x: from * pixels, y: 0, width: (to - from) * pixels, height: CGFloat(image.height))
            if let piece = image.cropping(to: area) { context.draw(piece, in: CGRect(x: x, y: 0, width: to - from, height: size.height)) }
        }
        if let split { part(0, split, at: 0) }
        part(split ?? 0, size.width, at: room + (split ?? 0))
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseDown(with event: NSEvent) {
        guard !stale else { shift = nil; return }
        let scale = BarLayout.scale(bounds.width)
        shift = BarLayout.shift(x: convert(event.locationInWindow, from: nil).x / scale, width: bounds.width / scale, split: split)
        guard let point = point(event) else { return }
        if engine.forwardsTouches { engine.touch("down", at: point); engine.onClick?() } else { carryOut(x: point.x) }
    }
    override func mouseDragged(with event: NSEvent) { if engine.forwardsTouches, let point = point(event) { engine.touch("drag", at: point) } }
    override func mouseUp(with event: NSEvent) { if engine.forwardsTouches, let point = point(event) { engine.touch("up", at: point) } }

    private func point(_ event: NSEvent) -> CGPoint? {
        guard let shift else { return nil }
        let p = convert(event.locationInWindow, from: nil), scale = BarLayout.scale(bounds.width)
        return CGPoint(x: min(max(p.x / scale - shift, 0), BarLayout.bar.width - 1), y: min(max(p.y / scale, 0), BarLayout.bar.height - 1))
    }

    /// A short tap, for the checks in --snapshot.
    func tap(x: CGFloat) {
        guard !stale else { return }
        guard engine.forwardsTouches else { return carryOut(x: x) }
        engine.touch("down", at: CGPoint(x: x, y: 15))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [engine] in engine.touch("up", at: CGPoint(x: x, y: 15)) }
    }

    private func control(at x: CGFloat) -> Control? { Control.at(x: x, image: image, strip: Control.strip) }

    private func carryOut(x: CGFloat) { carryOut(control(at: x)) }

    private func carryOut(_ control: Control?) {
        guard let control else {
            if TouchHelper.possible { say("This button needs Taprow Touch.", button: "Set Up…") { [engine] in engine.onSetup?() } }
            else { say("This button only works in a build signed with a developer certificate.") }
            return
        }
        if let reason = control.unavailable { say(reason) } else {
            switch control {
            case .brightness: slide(Brightness.value ?? 0, "sun.min.fill", "sun.max.fill") { Brightness.value = $0 }
            case .volume: slide(Sound.volume ?? 0, "speaker.fill", "speaker.wave.3.fill") { Sound.volume = $0 }
            case .mute: Sound.muted = !(Sound.muted ?? false)
            case .siri: Control.openSiri()
            }
        }
        engine.onClick?()
        engine.poke()
    }

    // MARK: Accessibility

    // Without Taprow Touch, the Control Strip buttons Taprow carries out itself, where they are drawn.
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityLabel() -> String? { "Touch Bar" }
    override func accessibilityChildren() -> [Any]? {
        // Only where the picture clearly shows the collapsed strip; the Essentials menu works regardless.
        guard !engine.forwardsTouches, !stale, let image, let button = Control.buttonWidth(in: image) else { return super.accessibilityChildren() }
        var shown: [EssentialElement] = []
        for slot in Control.slots(barWidth: BarLayout.bar.width, buttonWidth: button).reversed() {
            guard let control = control(at: slot.midX), !shown.contains(where: { $0.control == control }) else { continue }
            let element = elements[control] ?? EssentialElement(control, parent: self) { [weak self] in if self?.stale == false { self?.carryOut($0) } }
            elements[control] = element
            element.update(frame: BarLayout.drawn(slot, width: bounds.width))
            shown.append(element)
        }
        return shown + (super.accessibilityChildren() ?? [])
    }

    private func say(_ text: String, button: String? = nil, action: (() -> Void)? = nil) {
        subviews.forEach { $0.removeFromSuperview() }
        let overlay = MessageOverlay(text, button: button, action: action)
        overlay.frame = bounds
        overlay.autoresizingMask = [.width, .height]
        addSubview(overlay)
    }

    private func slide(_ value: Float, _ low: String, _ high: String, change: @escaping (Float) -> Void) {
        subviews.forEach { $0.removeFromSuperview() }
        let overlay = SliderOverlay(value: value, low: low, high: high, change: change)
        let width = BarLayout.bar.width / 2 * BarLayout.scale(bounds.width)
        overlay.frame = CGRect(x: bounds.width - width, y: 0, width: width, height: bounds.height)
        overlay.autoresizingMask = [.minXMargin]
        addSubview(overlay)
    }
}

/// Says plainly that the picture stopped updating, instead of showing an old one that looks clickable.
/// Only Retry reacts; the rest of the strip ignores clicks.
final class StaleOverlay: NSView {
    private let retry: () -> Void
    let button: NSButton

    init(retry: @escaping () -> Void) {
        self.retry = retry
        button = FirstClickButton(title: "Retry", target: nil, action: nil)
        super.init(frame: .zero)
        appearance = NSAppearance(named: .darkAqua)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        let label = NSTextField(labelWithString: "The Touch Bar picture stopped updating.")
        label.textColor = .white
        button.bezelStyle = .rounded
        button.target = self
        button.action = #selector(pressed)
        let row = NSStackView(views: [label, button])
        row.spacing = 14
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([row.centerXAnchor.constraint(equalTo: centerXAnchor), row.centerYAnchor.constraint(equalTo: centerYAnchor)])
    }
    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseDown(with event: NSEvent) {}
    @objc private func pressed() { retry() }
}

private final class FirstClickButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Stays above every app and never takes the keyboard focus, so the bar keeps showing the
/// buttons of the app you are working in.
final class BarPanel: NSPanel {
    init(engine: TouchBarEngine) {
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
        let strip = BarLayout.strip(screen: screen.frame, visible: screen.visibleFrame)
        if frame != strip { setFrame(strip, display: true) }
        bar?.frame = CGRect(origin: .zero, size: strip.size).insetBy(dx: BarLayout.edge.width, dy: BarLayout.edge.height)
    }
}
