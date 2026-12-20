import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let engine = TouchBarEngine()
    private var panel: BarPanel?
    private var statusItem: NSStatusItem!
    private var termination: DispatchSourceSignal?
    private let allowed = CGPreflightScreenCaptureAccess()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Quit cleanly on a plain `kill` too, so the Touch Bar engine is always switched off again.
        signal(SIGTERM, SIG_IGN)
        termination = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        termination?.setEventHandler { NSApp.terminate(nil) }
        termination?.resume()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "rectangle.bottomthird.inset.filled", accessibilityDescription: "icebar")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        guard let engine else {
            let alert = NSAlert()
            alert.messageText = "This version of macOS no longer contains the Touch Bar"
            alert.informativeText = "icebar shows the Touch Bar that is built into macOS, and it isn't here any more."
            alert.runModal()
            NSApp.terminate(nil)
            return
        }
        log.notice("launched, screen recording allowed: \(self.allowed), clicks allowed: \(CGPreflightPostEventAccess())")
        panel = BarPanel(engine: engine, needsPermission: !allowed, target: self, allow: #selector(allow))
        show()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            self?.panel?.fit()
        }
        // Another app in front means other buttons.
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            self?.engine?.poke()
        }
        if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), CommandLine.arguments.count > i + 1 {
            snapshot(to: CommandLine.arguments[i + 1])
        }
    }

    func applicationWillTerminate(_ notification: Notification) { engine?.stop() }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, on: Bool = false) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            item.state = on ? .on : .off
        }
        add("Show Touch Bar", #selector(toggle), on: panel?.isVisible == true)
        add("Move Back Above the Dock", #selector(recenter))
        if !allowed { add("Allow Screen Recording…", #selector(allow)) }
        else if !CGPreflightPostEventAccess() { add("Allow Clicks on the Bar…", #selector(allowClicks)) }
        menu.addItem(.separator())
        add("Open at Login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit icebar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    private func show() {
        panel?.orderFrontRegardless()
        guard allowed else { return }
        engine?.start()
        // Second permission, for passing clicks on. macOS lists it under Accessibility.
        if !CGPreflightPostEventAccess() { CGRequestPostEventAccess() }
    }

    @objc private func toggle() {
        if panel?.isVisible == true {
            panel?.orderOut(nil)
            engine?.stop()
        } else {
            show()
        }
    }

    @objc private func recenter() { panel?.fit(); show() }

    // macOS shows its own prompt the first time only; after that the Settings page is the way in.
    @objc private func allow() {
        if !CGRequestScreenCaptureAccess() { openPrivacySettings("Privacy_ScreenCapture") }
    }

    @objc private func allowClicks() {
        if !CGRequestPostEventAccess() { openPrivacySettings("Privacy_Accessibility") }
    }

    private func openPrivacySettings(_ pane: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { NSAlert(error: error).runModal() }
    }

    /// Saves what the bar shows to a PNG and quits: the live Touch Bar, or the permission notice without it.
    private func snapshot(to path: String) {
        func save(_ rep: NSBitmapImageRep?) {
            try? rep?.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        }
        guard allowed else {
            if let view = panel?.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.layoutSubtreeIfNeeded()
                view.cacheDisplay(in: view.bounds, to: rep)
                save(rep)
            }
            NSApp.terminate(nil)
            return
        }
        // Optional "--tap x": touch the bar at x (0 to 1085) first, to check that clicks arrive.
        let tap = CommandLine.arguments.firstIndex(of: "--tap").flatMap { i in
            CommandLine.arguments.count > i + 1 ? Double(CommandLine.arguments[i + 1]) : nil
        }
        func after(_ seconds: Double, _ work: @escaping () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work) }
        func cpu() -> Double {
            [RUSAGE_SELF, RUSAGE_CHILDREN].reduce(0) { sum, who in
                var u = rusage()
                getrusage(who, &u)
                return sum + Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
            }
        }
        if let tap {
            after(1) { [engine] in
                engine?.send(.leftMouseDown, at: CGPoint(x: tap, y: 15))
                after(0.08) { engine?.send(.leftMouseUp, at: CGPoint(x: tap, y: 15)) }
            }
        }
        after(3) { [self] in
            if let image = panel?.barImage { save(NSBitmapImageRep(cgImage: image)) } else { log.error("snapshot: no picture") }
            let before = cpu(), count = engine?.captures ?? 0
            after(5) { [self] in
                log.notice("idle for 5 s: \((self.engine?.captures ?? 0) - count) captures, \(Int((cpu() - before) / 5 * 100))% of one core")
                NSApp.terminate(nil)
            }
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
