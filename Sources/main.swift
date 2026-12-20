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

    /// Draws icebar's own panel to a PNG and quits: a layout check without screen recording.
    private func snapshot(to path: String) {
        guard let view = panel?.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(1) }
        view.layoutSubtreeIfNeeded()
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
