import AppKit
import IOSurface
import os

let log = Logger(subsystem: "io.github.coachsteff.icebar", category: "engine")

/// Talks to the Touch Bar engine that still ships inside macOS. It is private API, looked up by
/// name at run time, so a macOS version without it gives `init? == nil` instead of a crash.
final class TouchBarEngine {
    private typealias FrameHandler = @convention(block) (Int32, UInt64, IOSurfaceRef?, CGDisplayStreamUpdate?) -> Void
    private typealias CreateStream = @convention(c) (Int32, DispatchQueue, @escaping FrameHandler) -> Unmanaged<CGDisplayStream>?
    private typealias ControlStream = @convention(c) (CGDisplayStream) -> Int32
    private typealias SetStatus = @convention(c) (Int32) -> Void
    private typealias ScreenSize = @convention(c) () -> CGSize
    private typealias PostMouse = @convention(c) (UInt, CGPoint) -> Void

    private let createStream: CreateStream
    private let startStream: ControlStream
    private let stopStream: ControlStream
    private let setStatus: SetStatus
    private let postMouse: PostMouse
    private var stream: CGDisplayStream?
    private var running = false
    private var gotFrame = false

    let size: CGSize
    var onFrame: ((IOSurfaceRef) -> Void)?

    init?() {
        dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW)
        dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW)
        func find<T>(_ name: String, _ type: T.Type) -> T? {
            dlsym(UnsafeMutableRawPointer(bitPattern: -2), name).map { unsafeBitCast($0, to: type) }
        }
        guard let create = find("SLSDFRDisplayStreamCreate", CreateStream.self),
              let start = find("CGDisplayStreamStart", ControlStream.self),
              let stop = find("CGDisplayStreamStop", ControlStream.self),
              let status = find("DFRSetStatus", SetStatus.self),
              let size = find("DFRGetScreenSize", ScreenSize.self)?(), size.width > 0, size.height > 0,
              let mouse = find("DFRFoundationPostEventWithMouseActivity", PostMouse.self)
        else { return nil }
        createStream = create
        startStream = start
        stopStream = stop
        setStatus = status
        postMouse = mouse
        self.size = size
    }

    func start() {
        guard !running else { return }
        running = true
        gotFrame = false
        setStatus(2)
        openStream()
    }

    func stop() {
        guard running else { return }
        running = false
        if let stream { _ = stopStream(stream) }
        stream = nil
        setStatus(0)
    }

    func send(_ event: NSEvent.EventType, at point: CGPoint) {
        postMouse(event.rawValue, point)
    }

    private func openStream(attempt: Int = 1) {
        guard running, stream == nil else { return }
        let new = createStream(0, .main) { [weak self] _, _, surface, _ in
            guard let self, self.running, let surface else { return }
            if !self.gotFrame {
                self.gotFrame = true
                log.notice("first frame \(IOSurfaceGetWidth(surface))x\(IOSurfaceGetHeight(surface))")
            }
            self.onFrame?(surface)
        }?.takeRetainedValue()
        if let new, startStream(new) == 0 {
            stream = new
            log.notice("stream started on attempt \(attempt)")
        } else if attempt < 200 {
            // The virtual display attaches a moment after it is switched on; until then start fails.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.openStream(attempt: attempt + 1) }
        } else {
            log.error("stream never started")
        }
    }
}
