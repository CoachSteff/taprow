import AppKit
import AudioToolbox
import CoreAudio

/// The Control Strip buttons Taprow can carry out itself, without permission to control the Mac.
enum Control: String {
    case brightness = "com.apple.system.brightness"
    case volume = "com.apple.system.volume"
    case mute = "com.apple.system.mute"
    case siri = "com.apple.system.siri"

    /// The button at x, counted from the right edge of the collapsed Control Strip.
    static func at(x: CGFloat, barWidth: CGFloat, image: CGImage?) -> Control? {
        let custom = CFPreferencesCopyAppValue("MiniCustomized" as CFString, "com.apple.controlstrip" as CFString) as? [String]
        let strip = custom ?? [Control.brightness, .volume, .mute, .siri].map(\.rawValue)
        let fromRight = Int((barWidth - x) / buttonWidth(in: image))
        guard x >= 0, x < barWidth, fromRight < strip.count else { return nil }
        return Control(rawValue: strip[strip.count - 1 - fromRight])
    }

    /// The strip has room for four buttons of 72 points. An app can add its own on the left, and then
    /// five share that room. Only the picture tells which: look where the thin lines between buttons are.
    static func buttonWidth(in image: CGImage?) -> CGFloat {
        let width = 2170, height = 60 // 2 pixels per point
        var pixels = [UInt8](repeating: 0, count: width * height)
        guard let image, let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                                 space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return 72 }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        // Above and below the symbols, how much darker is each expected line than the button beside it?
        func lines(_ button: CGFloat) -> Int {
            let dips = (1..<Int((288 / button).rounded())).map { n -> Int in
                let x = width - Int((CGFloat(n) * button * 2).rounded())
                return [6, 53].reduce(0) { sum, y in
                    func at(_ dx: Int) -> Int { Int(context.data!.load(fromByteOffset: y * width + x + dx, as: UInt8.self)) }
                    return sum + min(at(-12), at(12)) - (-4...4).map(at).min()!
                }
            }
            return dips.min() ?? 0
        }
        return lines(57.6) > max(lines(72), 4) ? 57.6 : 72
    }
}

enum Sound {
    private static func device() -> AudioDeviceID? {
        var id = AudioDeviceID(0), size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                                 mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &id)
        return status == noErr && id != 0 ? id : nil
    }
    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    }
    private static func get<T: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, _ start: T) -> T? {
        guard let device = device() else { return nil }
        var a = address(selector), value = start, size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(device, &a, 0, nil, &size, &value) == noErr ? value : nil
    }
    private static func set<T: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, _ new: T) {
        guard let device = device() else { return }
        var a = address(selector), value = new
        AudioObjectSetPropertyData(device, &a, 0, nil, UInt32(MemoryLayout<T>.size), &value)
    }

    /// nil when the output has no volume of its own, as with many external displays.
    static var volume: Float? {
        get { get(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, Float32(0)) }
        set { if let newValue { set(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, Float32(newValue)) } }
    }
    static var muted: Bool? {
        get { get(kAudioDevicePropertyMute, UInt32(0)).map { $0 != 0 } }
        set { if let newValue { set(kAudioDevicePropertyMute, UInt32(newValue ? 1 : 0)) } }
    }
}

/// Brightness of the built-in display, or else of an Apple display that lets the Mac set it.
/// macOS has no public function for it.
enum Brightness {
    private static let library = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
    private static func read(_ display: CGDirectDisplayID) -> Float? {
        typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
        guard let f = dlsym(library, "DisplayServicesGetBrightness") else { return nil }
        var v: Float = 0
        return unsafeBitCast(f, to: Get.self)(display, &v) == 0 ? v : nil
    }
    private static var display: CGDirectDisplayID? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16), count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        let usable = ids.prefix(Int(count)).filter { read($0) != nil }
        return usable.first { CGDisplayIsBuiltin($0) != 0 } ?? usable.first
    }
    /// nil when no display lets the Mac set its brightness, as with most external ones.
    static var value: Float? {
        get { display.flatMap(read) }
        set {
            typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32
            guard let newValue, let display, let f = dlsym(library, "DisplayServicesSetBrightness") else { return }
            _ = unsafeBitCast(f, to: Set.self)(display, newValue)
        }
    }
}

private final class BarSlider: NSSlider {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
}

/// Covers the right half of the bar with a slider, as the Touch Bar does, and leaves again by itself.
final class SliderOverlay: NSView {
    private let change: (Float) -> Void
    private var leave: DispatchWorkItem?

    init(value: Float, low: String, high: String, change: @escaping (Float) -> Void) {
        self.change = change
        super.init(frame: .zero)
        appearance = NSAppearance(named: .darkAqua)
        wantsLayer = true
        layer?.backgroundColor = NSColor(white: 0.2, alpha: 1).cgColor
        layer?.cornerRadius = 6
        let slider = BarSlider(value: Double(value), minValue: 0, maxValue: 1, target: self, action: #selector(moved))
        slider.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let row = NSStackView(views: [icon(low), slider, icon(high)])
        row.spacing = 12
        row.edgeInsets = NSEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([row.leadingAnchor.constraint(equalTo: leadingAnchor),
                                     row.trailingAnchor.constraint(equalTo: trailingAnchor),
                                     row.topAnchor.constraint(equalTo: topAnchor),
                                     row.bottomAnchor.constraint(equalTo: bottomAnchor)])
        stay()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func icon(_ name: String) -> NSImageView {
        let view = NSImageView(image: NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage())
        view.contentTintColor = .white
        return view
    }

    @objc private func moved(_ slider: NSSlider) { change(slider.floatValue); stay() }

    private func stay() {
        leave?.cancel()
        let item = DispatchWorkItem { [weak self] in self?.removeFromSuperview() }
        leave = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: item)
    }
}

/// Covers the bar for a moment to say why a button did nothing.
final class MessageOverlay: NSView {
    private let action: (() -> Void)?

    init(_ text: String, size: CGFloat, button: String? = nil, action: (() -> Void)? = nil) {
        self.action = action
        super.init(frame: .zero)
        appearance = NSAppearance(named: .darkAqua)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        let label = NSTextField(labelWithString: text)
        label.textColor = .white
        label.font = .systemFont(ofSize: size)
        let row = NSStackView(views: [label])
        if let button {
            let b = BarButton(title: button, target: self, action: #selector(pressed))
            b.bezelStyle = .rounded
            b.controlSize = .large
            row.addArrangedSubview(b)
        }
        row.spacing = 14
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([row.centerXAnchor.constraint(equalTo: centerXAnchor), row.centerYAnchor.constraint(equalTo: centerYAnchor)])
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in self?.removeFromSuperview() }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseDown(with event: NSEvent) { removeFromSuperview() }
    @objc private func pressed() { removeFromSuperview(); action?() }
}

private final class BarButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
