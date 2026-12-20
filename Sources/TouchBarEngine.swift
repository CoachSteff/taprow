import AppKit
import os

let log = Logger(subsystem: "io.github.coachsteff.taprow", category: "engine")

/// Shows the Touch Bar that still ships inside macOS. The helper runs it as a simulated one, through
/// private API looked up by name, so a macOS version without it gives `init? == nil` instead of a
/// crash. The picture comes from Apple's `screencapture -b`; docs/ARCHITECTURE.md says why.
final class TouchBarEngine {
    private typealias ScreenSize = @convention(c) () -> CGSize

    /// Each capture costs about 40 ms of processor time, so the pace follows what you are doing.
    private var interval: Double {
        if Date() < busyUntil { return 0.01 }
        let sinceKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        return sinceKey < 1.5 ? 0.2 : 1
    }

    private let helper = TouchHelper()

    private let queue = DispatchQueue(label: "taprow.capture", qos: .userInteractive)
    private let file = FileManager.default.temporaryDirectory.appendingPathComponent("taprow-\(getpid()).png")
    private var lastData: Data?
    private var capturing = false
    private var next: DispatchWorkItem?
    private var busyUntil = Date.distantPast

    let size: CGSize
    private(set) var captures = 0
    var onFrame: ((CGImage) -> Void)?
    var onClick: (() -> Void)?
    var onSetup: (() -> Void)?

    init?() {
        dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW)
        func find<T>(_ name: String, _ type: T.Type) -> T? {
            dlsym(UnsafeMutableRawPointer(bitPattern: -2), name).map { unsafeBitCast($0, to: type) }
        }
        guard dlsym(UnsafeMutableRawPointer(bitPattern: -2), "DFRTouchBarSimulatorCreate") != nil,
              let size = find("DFRGetScreenSize", ScreenSize.self)?(), size.width > 0, size.height > 0
        else { return nil }
        self.size = size
    }

    func start() {
        guard !helper.running else { return }
        helper.start()
        guard helper.running else { return }
        poke()
        capture()
    }

    func stop() {
        next?.cancel()
        next = nil
        helper.stop()
        try? FileManager.default.removeItem(at: file)
    }

    /// "--essentials" ignores the helper's access, to check what people without it get.
    var touchAllowed: Bool { helper.allowed && !CommandLine.arguments.contains("--essentials") }
    /// Read on every click, so a new choice applies to the next one.
    let modeStore = TouchModeStore()
    var forwardsTouches: Bool { TouchMode.forwards(modeStore.mode, helperAllowed: touchAllowed) }
    func probeTouch(_ answer: @escaping (Bool) -> Void) { helper.probe(answer) }
    func askForTouch() { helper.send("ask") }

    /// Looks whether the helper was given access since it started, and if so restarts it to use it.
    func recheckTouch(_ finished: @escaping () -> Void) {
        helper.probe { [helper] yes in
            if yes, helper.running, !helper.allowed {
                helper.stop()
                helper.start()
            }
            finished()
        }
    }

    /// kind is "down", "drag" or "up"; the point is in bar points.
    func touch(_ kind: String, at point: CGPoint) {
        helper.send("\(kind) \(point.x) \(point.y)")
        poke()
    }

    /// Something is about to change: refresh at full speed for a moment instead of the idle pace.
    func poke() {
        busyUntil = Date().addingTimeInterval(1.5)
        if next != nil { capture() }
    }

    private func capture() {
        next?.cancel()
        next = nil
        guard helper.running, !capturing else { return }
        capturing = true
        captures += 1
        queue.async { [weak self] in
            let image = self?.grab()
            DispatchQueue.main.async {
                guard let self else { return }
                self.capturing = false
                guard self.helper.running else { return }
                if let image { self.onFrame?(image) }
                let item = DispatchWorkItem { [weak self] in self?.capture() }
                self.next = item
                DispatchQueue.main.asyncAfter(deadline: .now() + self.interval, execute: item)
            }
        }
    }

    /// Returns nil when the picture is the same as last time.
    private func grab() -> CGImage? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        p.arguments = ["-b", "-x", file.path]
        do { try p.run() } catch { log.error("screencapture: \(error.localizedDescription)"); return nil }
        p.waitUntilExit()
        guard let data = try? Data(contentsOf: file), data != lastData else { return nil }
        lastData = data
        return NSBitmapImageRep(data: data)?.cgImage
    }
}
