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
        log.notice("launched, screen recording allowed: \(self.allowed)")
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
        else if engine?.touchAllowed == false { add("Make Every Button Work…", #selector(allowTouch)) }
        menu.addItem(.separator())
        add("Open at Login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit icebar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    private func show() {
        panel?.orderFrontRegardless()
        guard allowed else { return }
        engine?.start()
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

    @objc private func allowTouch() {
        let alert = NSAlert()
        alert.messageText = "Give “icebar touch” full access?"
        alert.informativeText = "macOS only lets an app press the buttons on the Touch Bar if it may control your whole Mac and reach all your data. Only the small helper “icebar touch” gets that access, not icebar itself, and it does nothing but pass on your touches.\n\nWithout it, brightness, volume, mute and Siri keep working."
        alert.addButton(withTitle: "Continue")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn {
            engine?.askForTouch()
            openPrivacySettings("Privacy_Accessibility")
        }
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

    /// Saves the strip to a PNG, logs the idle processor use and quits. Optional "--tap x" first
    /// taps the bar at x (0 to 1085). "--selftest" checks sound and brightness, leaving them as they were.
    private func snapshot(to path: String) {
        let args = CommandLine.arguments
        func after(_ seconds: Double, _ work: @escaping () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work) }
        func cpu() -> Double {
            [RUSAGE_SELF, RUSAGE_CHILDREN].reduce(0) { sum, who in
                var u = rusage()
                getrusage(who, &u)
                return sum + Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
            }
        }
        if args.contains("--selftest") {
            if let was = Sound.muted { Sound.muted = !was; let now = Sound.muted; Sound.muted = was
                log.notice("mute: \(was) -> \(now.map(String.init) ?? "none", privacy: .public) -> \(Sound.muted.map(String.init) ?? "none", privacy: .public)") }
            if let was = Sound.volume { Sound.volume = max(0, was - 0.1); let now = Sound.volume ?? -1; Sound.volume = was
                log.notice("volume: \(was) -> \(now) -> \(Sound.volume ?? -1)") }
            if let was = Brightness.value { Brightness.value = max(0.1, was - 0.1); let now = Brightness.value ?? -1; Brightness.value = was
                log.notice("brightness: \(was) -> \(now) -> \(Brightness.value ?? -1)") }
        }
        if let i = args.firstIndex(of: "--tap"), args.count > i + 1, let x = Double(args[i + 1]) {
            after(1) { [self] in panel?.bar?.tap(x: x) }
        }
        after(2.5) { [self] in
            if let view = panel?.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.layoutSubtreeIfNeeded()
                view.cacheDisplay(in: view.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            }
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
