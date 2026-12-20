import AppKit

/// How one run of the capture program ended.
enum CaptureRun: Equatable {
    case exited(Int32, String = "")
    case timedOut
    case notStarted(String)
}

/// What one capture means for the bar. Kept apart from running it, so the tests can feed it anything.
enum CaptureResult {
    case frame(CGImage)
    case unchanged
    case failed(String)

    init(_ run: CaptureRun, data: Data?, last: Data?) {
        switch run {
        case .notStarted(let error): self = .failed("did not start: \(error)")
        case .timedOut: self = .failed("still running after its time limit, stopped")
        case .exited(let status, let said) where status != 0: self = .failed("ended with status \(status)" + (said.isEmpty ? "" : ": \(said)"))
        case .exited:
            guard let data, !data.isEmpty else { self = .failed("left no picture"); return }
            if data == last { self = .unchanged; return }
            guard let image = NSBitmapImageRep(data: data)?.cgImage else { self = .failed("left a file that is not a picture"); return }
            self = .frame(image)
        }
    }
}

enum Capture {
    /// Runs a program and stops it when it takes longer than the time limit. Blocks, so call it off the main thread.
    static func run(_ path: String, _ arguments: [String], timeLimit: TimeInterval) -> CaptureRun {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = arguments
        let done = DispatchSemaphore(value: 0)
        let errors = Pipe()
        p.standardError = errors
        p.terminationHandler = { _ in done.signal() }
        do { try p.run() } catch { return .notStarted(error.localizedDescription) }
        guard done.wait(timeout: .now() + timeLimit) == .success else {
            p.terminate()
            if done.wait(timeout: .now() + 1) == .timedOut {
                kill(p.processIdentifier, SIGKILL)
                done.wait()
            }
            return .timedOut
        }
        let said = String(decoding: errors.fileHandleForReading.availableData.prefix(300), as: UTF8.self)
        return .exited(p.terminationReason == .exit ? p.terminationStatus : 128 + p.terminationStatus,
                       said.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

/// Three failed captures in a row mean the picture stopped updating; any good capture ends that.
struct CaptureHealth {
    static let limit = 3
    private(set) var failures = 0
    var stale: Bool { failures >= Self.limit }

    mutating func record(_ result: CaptureResult) {
        if case .failed = result { failures += 1 } else { failures = 0 }
    }
}
