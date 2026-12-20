import AppKit
import os

let log = Logger(subsystem: "io.github.coachsteff.taprow", category: "engine")

/// Shows the Touch Bar that still ships inside macOS. The helper runs it as a simulated one, through
/// private API looked up by name, so a macOS version without it gives `init? == nil` instead of a
/// crash. The picture comes from Apple's `screencapture -b`; docs/ARCHITECTURE.md says why.
class TouchBarEngine {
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
    private(set) var health = CaptureHealth()
    /// The simulated bar appears a moment after the helper starts; until then screencapture finds none.
    var warmingUpUntil = Date.distantPast
    /// Takes one picture into the file. The tests swap it for one that fails on purpose.
    var runCapture: (URL) -> CaptureRun = { Capture.run("/usr/sbin/screencapture", ["-b", "-x", $0.path], timeLimit: 3) }
    var onFrame: ((CGImage) -> Void)?
    /// true when the picture stopped updating, false when it came back.
    var onStale: ((Bool) -> Void)?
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

    /// Without the simulated Touch Bar, for the tests.
    init(size: CGSize) { self.size = size }

    func start() {
        guard !helper.running else { return }
        helper.start()
        guard helper.running else { return }
        warmingUpUntil = Date().addingTimeInterval(2)
        poke()
        capture()
    }

    func stop() {
        next?.cancel()
        next = nil
        helper.stop()
        try? FileManager.default.removeItem(at: file)
    }

    /// Captures right away, when the bar says the picture stopped updating.
    func retry() {
        poke()
        capture()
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
            guard let result = self?.grab() else { return }
            DispatchQueue.main.async {
                guard let self else { return }
                self.capturing = false
                guard self.helper.running else { return }
                self.handle(result)
                let item = DispatchWorkItem { [weak self] in self?.capture() }
                self.next = item
                DispatchQueue.main.asyncAfter(deadline: .now() + self.interval, execute: item)
            }
        }
    }

    func handle(_ result: CaptureResult) {
        if case .failed = result, Date() < warmingUpUntil { return }
        let wasStale = health.stale
        health.record(result)
        switch result {
        case .frame(let image): onFrame?(image)
        case .unchanged: break
        case .failed(let reason):
            if health.failures <= CaptureHealth.limit { log.error("capture failed: \(reason, privacy: .public)") }
        }
        if health.stale != wasStale {
            log.notice("picture \(self.health.stale ? "stopped updating" : "updates again", privacy: .public)")
            onStale?(health.stale)
        }
    }

    /// The old file is removed first, so a capture that leaves nothing is not mistaken for the last picture.
    func grab() -> CaptureResult {
        try? FileManager.default.removeItem(at: file)
        let run = runCapture(file)
        let data = try? Data(contentsOf: file)
        let result = CaptureResult(run, data: data, last: lastData)
        if case .frame = result { lastData = data }
        return result
    }
}
