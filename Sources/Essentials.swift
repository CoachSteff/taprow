import AppKit

/// The four Control Strip buttons as Taprow carries them out itself: from a click, VoiceOver or the menu.
extension Control {
    var name: String {
        switch self {
        case .brightness: "Brightness"
        case .volume: "Volume"
        case .mute: "Mute"
        case .siri: "Siri"
        }
    }

    /// Why this Mac can't do it, or nil when it can.
    var unavailable: String? {
        switch self {
        case .brightness: Brightness.value == nil ? "This display doesn’t let your Mac change its brightness." : nil
        case .volume: Sound.volume == nil ? "This sound output has no volume your Mac can change." : nil
        case .mute: Sound.muted == nil ? "Your Mac can’t mute this sound output." : nil
        case .siri: nil
        }
    }

    static func openSiri() {
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Siri.app"), configuration: .init())
    }

    /// The button areas of the collapsed Control Strip in bar points, from the right edge leftwards.
    static func slots(barWidth: CGFloat, buttonWidth: CGFloat) -> [CGRect] {
        (0..<Int((288 / buttonWidth).rounded())).map {
            CGRect(x: barWidth - CGFloat($0 + 1) * buttonWidth, y: 0, width: buttonWidth, height: BarLayout.bar.height)
        }
    }

    /// One step of the brightness and volume keys: a sixteenth.
    static func step(_ value: Float, by steps: Float) -> Float { min(1, max(0, value + steps / 16)) }
}

/// One Control Strip button for VoiceOver: the bar is a single picture, so it has no buttons of its own.
final class EssentialElement: NSAccessibilityElement {
    let control: Control
    private let press: (Control) -> Void

    init(_ control: Control, parent: NSView, press: @escaping (Control) -> Void) {
        self.control = control
        self.press = press
        super.init()
        setAccessibilityParent(parent)
        setAccessibilityRole(.button)
    }

    /// Reads the Mac again, so a display or sound output that changed meanwhile is reported right.
    func update(frame: CGRect) {
        setAccessibilityFrameInParentSpace(frame)
        let reason = control.unavailable
        setAccessibilityEnabled(reason == nil)
        setAccessibilityHelp(reason)
    }

    override func accessibilityLabel() -> String? { control.name }
    override func accessibilityPerformPress() -> Bool { press(control); return true }
}

/// The same four from the keyboard: the menu bar takes the keyboard focus, so the bar never has to.
final class EssentialsMenu: NSObject, NSMenuDelegate {
    let menu = NSMenu(title: "Essentials")

    override init() {
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ control: Control, _ action: Selector, on: Bool = false) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            item.state = on ? .on : .off
            item.isEnabled = control.unavailable == nil
            item.toolTip = control.unavailable
        }
        add("Brightness Up", .brightness, #selector(brighter))
        add("Brightness Down", .brightness, #selector(darker))
        add("Volume Up", .volume, #selector(louder))
        add("Volume Down", .volume, #selector(softer))
        add("Mute", .mute, #selector(mute), on: Sound.muted == true)
        add("Open Siri", .siri, #selector(siri))
    }

    @objc private func brighter() { if let v = Brightness.value { Brightness.value = Control.step(v, by: 1) } }
    @objc private func darker() { if let v = Brightness.value { Brightness.value = Control.step(v, by: -1) } }
    @objc private func louder() { if let v = Sound.volume { Sound.volume = Control.step(v, by: 1) } }
    @objc private func softer() { if let v = Sound.volume { Sound.volume = Control.step(v, by: -1) } }
    @objc private func mute() { if let m = Sound.muted { Sound.muted = !m } }
    @objc private func siri() { Control.openSiri() }
}
