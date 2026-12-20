import AppKit
import os

let log = Logger(subsystem: "io.github.coachsteff.icebar", category: "engine")

/// Runs the Touch Bar that still ships inside macOS, as a simulated one. The simulator is private
/// API, looked up by name at run time, so a macOS version without it gives `init? == nil` instead
/// of a crash. The picture comes from Apple's `screencapture -b`; docs/ARCHITECTURE.md says why.
final class TouchBarEngine {
    private typealias CreateSimulator = @convention(c) (Int, CFDictionary?) -> Unmanaged<AnyObject>?
    private typealias Invalidate = @convention(c) (AnyObject) -> Void
    private typealias ScreenSize = @convention(c) () -> CGSize
    private typealias PostMouse = @convention(c) (AnyObject, UInt, CGPoint) -> Void

    /// Each capture costs about 40 ms of processor time, so the pace follows what you are doing.
    private var interval: Double {
        if Date() < busyUntil { return 0.01 }
        let sinceKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        return sinceKey < 1.5 ? 0.2 : 1
    }

    private let createSimulator: CreateSimulator
    private let invalidate: Invalidate
    private let postMouse: PostMouse
    private var simulator: AnyObject?

    private let queue = DispatchQueue(label: "icebar.capture", qos: .userInteractive)
    private let file = FileManager.default.temporaryDirectory.appendingPathComponent("icebar-\(getpid()).png")
    private var lastData: Data?
    private var capturing = false
    private var next: DispatchWorkItem?
    private var busyUntil = Date.distantPast

    let size: CGSize
    private(set) var captures = 0
    var onFrame: ((CGImage) -> Void)?

    init?() {
        dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW)
        func find<T>(_ name: String, _ type: T.Type) -> T? {
            dlsym(UnsafeMutableRawPointer(bitPattern: -2), name).map { unsafeBitCast($0, to: type) }
        }
        guard let create = find("DFRTouchBarSimulatorCreate", CreateSimulator.self),
              let invalidate = find("DFRTouchBarSimulatorInvalidate", Invalidate.self),
              let size = find("DFRGetScreenSize", ScreenSize.self)?(), size.width > 0, size.height > 0,
              let mouse = find("DFRTouchBarSimulatorPostEventWithMouseActivity", PostMouse.self)
        else { return nil }
        createSimulator = create
        self.invalidate = invalidate
        postMouse = mouse
        self.size = size
    }

    func start() {
        guard simulator == nil else { return }
        // Style 2 is what macOS itself uses for its simulated Touch Bar.
        simulator = createSimulator(2, nil)?.takeRetainedValue()
        guard simulator != nil else { log.error("no simulated Touch Bar"); return }
        poke()
        capture()
    }

    func stop() {
        next?.cancel()
        next = nil
        if let simulator { invalidate(simulator) }
        simulator = nil
        try? FileManager.default.removeItem(at: file)
    }

    func send(_ event: NSEvent.EventType, at point: CGPoint) {
        guard let simulator else { return }
        postMouse(simulator, event.rawValue, point)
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
        guard simulator != nil, !capturing else { return }
        capturing = true
        captures += 1
        queue.async { [weak self] in
            let image = self?.grab()
            DispatchQueue.main.async {
                guard let self else { return }
                self.capturing = false
                guard self.simulator != nil else { return }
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
