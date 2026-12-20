import Foundation

/// Starts and talks to the helper in Contents/Helpers. See Helper/main.swift for the messages.
final class TouchHelper {
    private(set) var allowed = false
    private var toHelper: FileHandle?
    private var fromHelper: FileHandle?
    private var exit: DispatchSourceProcess?
    private var pending = ""

    var running: Bool { toHelper != nil }

    func start() {
        guard !running else { return }
        let path = Bundle.main.bundlePath + "/Contents/Helpers/Taprow Touch.app/Contents/MacOS/Taprow Touch"
        var input: [Int32] = [0, 0], output: [Int32] = [0, 0]
        guard pipe(&input) == 0, pipe(&output) == 0 else { return }
        var attributes: posix_spawnattr_t?, actions: posix_spawn_file_actions_t?
        posix_spawnattr_init(&attributes)
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawnattr_destroy(&attributes); posix_spawn_file_actions_destroy(&actions) }
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_CLOEXEC_DEFAULT))
        posix_spawn_file_actions_adddup2(&actions, input[0], 0)
        posix_spawn_file_actions_adddup2(&actions, output[1], 1)
        posix_spawn_file_actions_addinherit_np(&actions, 2)
        // Without this macOS counts the helper as part of Taprow, and Taprow itself would need the access.
        typealias Disclaim = @convention(c) (UnsafeMutablePointer<posix_spawnattr_t?>, Int32) -> Int32
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_spawnattrs_setdisclaim"),
              unsafeBitCast(symbol, to: Disclaim.self)(&attributes, 1) == 0 else { log.error("cannot separate the helper"); return }
        var pid: pid_t = 0
        var arguments: [UnsafeMutablePointer<CChar>?] = [strdup(path), nil]
        defer { free(arguments[0]) }
        let result = posix_spawn(&pid, path, &actions, &attributes, &arguments, nil)
        close(input[0])
        close(output[1])
        guard result == 0 else { log.error("helper did not start: \(result)"); close(input[1]); close(output[0]); return }
        _ = fcntl(input[1], F_SETNOSIGPIPE, 1)
        toHelper = FileHandle(fileDescriptor: input[1], closeOnDealloc: true)
        let from = FileHandle(fileDescriptor: output[0], closeOnDealloc: true)
        fromHelper = from
        from.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil; return }
            DispatchQueue.main.async { self?.receive(String(decoding: data, as: UTF8.self)) }
        }
        let source = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: .main)
        source.setEventHandler { [weak self] in
            var status: Int32 = 0
            waitpid(pid, &status, 0)
            source.cancel()
            guard let self, self.exit === source else { return }
            log.error("helper ended by itself, status \(status)")
            self.stop()
        }
        source.resume()
        exit = source
    }

    /// Closing the pipe ends the helper, and with it the simulated Touch Bar.
    func stop() {
        exit = nil
        fromHelper?.readabilityHandler = nil
        fromHelper = nil
        toHelper = nil
        allowed = false
        pending = ""
    }

    func send(_ message: String) {
        try? toHelper?.write(contentsOf: Data((message + "\n").utf8))
    }

    private func receive(_ text: String) {
        pending += text
        while let end = pending.firstIndex(of: "\n") {
            if pending[..<end].hasPrefix("allowed ") {
                allowed = pending[..<end].hasSuffix("1")
                log.notice("touches allowed: \(self.allowed)")
            }
            pending.removeSubrange(...end)
        }
    }
}
