import Foundation
import Security

/// Starts and talks to the helper in Contents/Helpers. See Helper/main.swift for the messages.
final class TouchHelper {
    private(set) var allowed = false
    private var toHelper: FileHandle?
    private var fromHelper: FileHandle?
    private var exit: DispatchSourceProcess?
    private var pending = ""

    var running: Bool { toHelper != nil }

    /// Without a developer certificate the helper cannot check who starts it, and refuses every touch.
    static let possible: Bool = {
        var me: SecCode?, meStatic: SecStaticCode?, info: CFDictionary?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me,
              SecCodeCopyStaticCode(me, [], &meStatic) == errSecSuccess, let meStatic,
              SecCodeCopySigningInformation(meStatic, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess else { return false }
        return (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] != nil
    }()

    /// Starts the helper and returns its process and our ends of the two pipes.
    private func launch(_ extra: [String] = []) -> (pid: pid_t, input: Int32, output: Int32)? {
        let path = Bundle.main.bundlePath + "/Contents/Helpers/Taprow Touch.app/Contents/MacOS/Taprow Touch"
        var input: [Int32] = [0, 0], output: [Int32] = [0, 0]
        guard pipe(&input) == 0 else { return nil }
        guard pipe(&output) == 0 else { input.forEach { close($0) }; return nil }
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
        var pid: pid_t = 0
        var result: Int32 = -1
        if let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_spawnattrs_setdisclaim"),
           unsafeBitCast(symbol, to: Disclaim.self)(&attributes, 1) == 0 {
            var arguments: [UnsafeMutablePointer<CChar>?] = ([path] + extra).map { strdup($0) } + [nil]
            defer { arguments.forEach { free($0) } }
            result = posix_spawn(&pid, path, &actions, &attributes, &arguments, nil)
        }
        close(input[0])
        close(output[1])
        guard result == 0 else { log.error("helper did not start: \(result)"); close(input[1]); close(output[0]); return nil }
        return (pid, input[1], output[0])
    }

    /// Asks a fresh copy of the helper whether it has access: a running one keeps its first answer.
    func probe(_ answer: @escaping (Bool) -> Void) {
        guard let copy = launch(["check"]) else { answer(false); return }
        DispatchQueue.global().async {
            let said = FileHandle(fileDescriptor: copy.output, closeOnDealloc: true).readDataToEndOfFile()
            close(copy.input)
            var status: Int32 = 0
            waitpid(copy.pid, &status, 0)
            DispatchQueue.main.async { answer(String(decoding: said, as: UTF8.self).hasPrefix("allowed 1")) }
        }
    }

    func start() {
        guard !running, let (pid, input, output) = launch() else { return }
        _ = fcntl(input, F_SETNOSIGPIPE, 1)
        toHelper = FileHandle(fileDescriptor: input, closeOnDealloc: true)
        let from = FileHandle(fileDescriptor: output, closeOnDealloc: true)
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
