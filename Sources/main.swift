import AppKit
import ServiceManagement
import SwiftUI

// macOS tells a running program about a permission once and then repeats that answer. A fresh copy
// gets the current one, so Taprow starts itself with this argument to ask.
if CommandLine.arguments.contains("--probe-screen") {
    exit(CGPreflightScreenCaptureAccess() ? 0 : 1)
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let engine = TouchBarEngine()
    private var panel: BarPanel?
    private var statusItem: NSStatusItem!
    private var termination: DispatchSourceSignal?
    private var allowed = CGPreflightScreenCaptureAccess()
    private var setup: SetupWindow?
    private var settings: SettingsWindow?
    private var settingsModel: SettingsModel?
    private var settingsPoll: Timer?
    private var model: SetupModel?
    private var poll: Timer?
    private var probing = false
    private let essentials = EssentialsMenu()

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let i = CommandLine.arguments.firstIndex(of: "--render-setup"), CommandLine.arguments.count > i + 1 {
            renderSetup(to: CommandLine.arguments[i + 1])
            return
        }
        if let i = CommandLine.arguments.firstIndex(of: "--render-settings"), CommandLine.arguments.count > i + 1 {
            renderSettings(to: CommandLine.arguments[i + 1])
            return
        }
        // A crash may have left the Dock hidden by Taprow: put back what the user had.
        DockChoice().restore()
        // Quit cleanly on a plain `kill` too, so the Touch Bar engine is always switched off again.
        signal(SIGTERM, SIG_IGN)
        termination = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        termination?.setEventHandler { NSApp.terminate(nil) }
        termination?.resume()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "rectangle.bottomthird.inset.filled", accessibilityDescription: "Taprow")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        guard let engine else {
            let alert = NSAlert()
            alert.messageText = "This version of macOS no longer contains the Touch Bar"
            alert.informativeText = "Taprow shows the Touch Bar that is built into macOS, and it isn't here any more."
            alert.runModal()
            NSApp.terminate(nil)
            return
        }
        log.notice("launched, screen recording allowed: \(self.allowed)")
        panel = BarPanel(engine: engine)
        engine.onClick = { [weak self] in self?.model?.tapped = true }
        engine.onSetup = { [weak self] in self?.openSetup() }
        log.notice("can set: brightness \(Brightness.value != nil), volume \(Sound.volume != nil), mute \(Sound.muted != nil)")
        if BarChoice.showAtLaunch(hidden: BarChoice().hidden, screenAllowed: allowed) { show() }
        else if allowed { log.notice("bar stays hidden by choice") }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            self?.panel?.fit()
        }
        // Another app in front means other buttons, and the Dock may have changed meanwhile.
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            self?.panel?.fit()
            self?.engine?.poke()
        }
        if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), CommandLine.arguments.count > i + 1 {
            snapshot(to: CommandLine.arguments[i + 1])
        } else if !allowed || !UserDefaults.standard.bool(forKey: "setupDone") {
            openSetup()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        engine?.stop()
        DockChoice().restore()
    }

    /// Opening Taprow again from Finder while it runs: show the way in.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openSetup()
        return false
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, on: Bool = false) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            item.state = on ? .on : .off
        }
        add("Show Touch Bar", #selector(toggle), on: panel?.isVisible == true)
        // Only with the Dock at the bottom: a Dock on the side never covers the bar's edge. A Dock the user
        // hides themselves already leaves the edge free, so the item shows only while it can do something.
        let dock = SystemDock(), hiddenByTaprow = DockChoice().original != nil
        if SettingsPane.dockOffered(atBottom: dock.atBottom, autohide: dock.autohide, hiddenByTaprow: hiddenByTaprow) {
            add("Hide the Dock while Taprow shows", #selector(toggleDock), on: hiddenByTaprow)
        }
        menu.addItem(withTitle: "Essentials", action: nil, keyEquivalent: "").submenu = essentials.menu
        menu.addItem(.separator())
        // Only once Taprow Touch has access; before that, setup is the way to every button.
        if let engine, engine.touchAllowed {
            add("Essentials Only", #selector(useEssentials), on: engine.modeStore.mode == .essentials)
            add("Every Button (Taprow Touch)", #selector(useEveryButton), on: engine.modeStore.mode == .everyButton)
            menu.addItem(.separator())
        }
        let settingsItem = menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        add("Set Up Taprow…", #selector(openSetup))
        add("Open at Login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Taprow", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    private func show() {
        guard allowed else { openSetup(); return }
        panel?.orderFrontRegardless()
        engine?.start()
    }

    @objc private func toggle() {
        if panel?.isVisible == true {
            panel?.orderOut(nil)
            engine?.stop()
            BarChoice().store(hidden: true)
        } else {
            show()
            if allowed { BarChoice().store(hidden: false) }
        }
    }

    @objc private func toggleDock() {
        if DockChoice().original != nil { DockChoice().restore() } else { DockChoice().hide() }
        // The Dock changes the visible area a moment after the write, so place the bar again then.
        for delay in [0.3, 1.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.panel?.fit() }
        }
    }

    @objc private func useEssentials() { choose(.essentials) }
    @objc private func useEveryButton() { choose(.everyButton) }

    private func choose(_ mode: TouchMode) {
        engine?.modeStore.mode = mode
        if model?.mode != mode { model?.mode = mode }
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { NSAlert(error: error).runModal() }
    }

    // MARK: Settings

    private func makeSettingsModel() -> SettingsModel {
        let m = SettingsModel()
        m.toggleBar = { [weak self] in self?.toggle() }
        m.toggleLogin = { [weak self] in self?.toggleLogin() }
        m.choose = { [weak self] in self?.choose($0) }
        m.toggleDock = { [weak self] in self?.toggleDock() }
        m.openScreenSettings = { [weak self] in self?.openPrivacySettings("Privacy_ScreenCapture") }
        m.openTouchSettings = { [weak self] in self?.openPrivacySettings("Privacy_Accessibility") }
        m.refresh = { [weak self, weak m] in
            guard let self, let m else { return }
            m.barShown = self.panel?.isVisible == true
            m.login = SMAppService.mainApp.status == .enabled
            m.mode = self.engine?.modeStore.mode ?? .everyButton
            m.touchAllowed = self.engine?.touchAllowed ?? false
            m.screenAllowed = CGPreflightScreenCaptureAccess() || self.allowed
            let dock = SystemDock(), hidden = DockChoice().original != nil
            m.dockHidden = hidden
            m.dockOffered = SettingsPane.dockOffered(atBottom: dock.atBottom, autohide: dock.autohide, hiddenByTaprow: hidden)
        }
        m.refresh()
        return m
    }

    @objc private func openSettings() {
        if let settings { settings.comeBack(); return }
        let model = makeSettingsModel()
        let window = SettingsWindow(model: model)
        window.delegate = self
        settingsModel = model
        settings = window
        settingsPoll = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in model.refresh() }
        window.comeBack()
    }

    // MARK: Setup

    @objc private func openSetup() {
        if let setup { setup.comeBack(); return }
        let touch = engine?.touchAllowed ?? false
        let saved = UserDefaults.standard.string(forKey: "setupStep").flatMap(SetupModel.Step.init)
        // macOS may have quit Taprow halfway: pick up where the user was.
        let step: SetupModel.Step = !allowed ? .welcome
            : UserDefaults.standard.bool(forKey: "setupDone") ? .choice
            : saved == .helper ? .helper : .welcome
        let model = SetupModel(step: step, screenAllowed: allowed, touchAllowed: touch, mode: engine?.modeStore.mode ?? .everyButton)
        model.choose = { [weak self] in self?.engine?.modeStore.mode = $0 }
        model.askScreen = { [weak self] in
            self?.setup?.stepAside()
            // macOS shows its own prompt the first time only; after that the Settings page is the way in.
            if !CGRequestScreenCaptureAccess() { self?.openPrivacySettings("Privacy_ScreenCapture") }
        }
        model.askTouch = { [weak self] in
            self?.setup?.stepAside()
            self?.engine?.askForTouch()
            self?.openPrivacySettings("Privacy_Accessibility")
        }
        model.finish = { [weak self] in self?.setup?.close() }
        self.model = model
        let window = SetupWindow(model: model)
        window.delegate = self
        setup = window
        window.comeBack()
        poll = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in self?.checkPermissions() }
        checkPermissions()
    }

    func windowWillClose(_ notification: Notification) {
        if (notification.object as? NSWindow) === settings {
            settingsPoll?.invalidate()
            settingsPoll = nil
            settings = nil
            settingsModel = nil
            return
        }
        poll?.invalidate()
        poll = nil
        setup = nil
        model = nil
        if allowed { UserDefaults.standard.set(true, forKey: "setupDone") }
    }

    private func checkPermissions() {
        guard let model, !probing else { return }
        if !allowed {
            probing = true
            probeScreen { [weak self] yes in
                self?.probing = false
                guard yes, let self else { return }
                log.notice("screen recording allowed without a restart")
                self.allowed = true
                self.model?.screenAllowed = true
                self.model?.asked = false
                self.show()
                self.setup?.comeBack()
            }
        } else if engine?.touchAllowed == true {
            if !model.touchAllowed { model.touchAllowed = true }
            if model.step == .helper { model.asked = false; model.step = .done; setup?.comeBack() }
        } else if model.step == .helper {
            probing = true
            engine?.recheckTouch { [weak self] in self?.probing = false }
        }
    }

    private func probeScreen(_ answer: @escaping (Bool) -> Void) {
        let probe = Process()
        probe.executableURL = Bundle.main.executableURL
        probe.arguments = ["--probe-screen"]
        probe.terminationHandler = { process in
            let yes = process.terminationStatus == 0
            DispatchQueue.main.async { answer(yes) }
        }
        do { try probe.run() } catch { answer(false) }
    }

    private func openPrivacySettings(_ pane: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
    }

    // MARK: Checks

    /// Draws every setup screen to PNGs, light and dark, without touching any permission.
    private func renderSetup(to folder: String) {
        let states: [(String, SetupModel.Step, Bool, Bool, Bool, Bool)] = [
            ("1-welcome", .welcome, false, false, false, false), ("2-waiting", .welcome, false, false, true, false),
            ("3-allowed", .welcome, true, false, false, false), ("4-choice", .choice, true, false, false, false),
            ("5-helper", .helper, true, false, true, false), ("6-try", .done, true, false, false, false),
            ("7-done", .done, true, true, false, true), ("8-choice-full", .choice, true, true, false, false),
            ("9-choice-full-essentials", .choice, true, true, false, false), ("10-try-full-essentials", .done, true, true, false, false)]
        let saved = UserDefaults.standard.string(forKey: "setupStep")
        for (name, step, screen, touch, asked, tapped) in states {
            for dark in [false, true] {
                let model = SetupModel(step: step, screenAllowed: screen, touchAllowed: touch,
                                       mode: name.hasSuffix("-essentials") ? .essentials : .everyButton)
                model.asked = asked
                model.tapped = tapped
                let window = SetupWindow(model: model)
                window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                guard let view = window.contentView else { continue }
                view.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.05))
                guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
                view.cacheDisplay(in: view.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(folder)/\(name)-\(dark ? "dark" : "light").png"))
            }
        }
        UserDefaults.standard.set(saved, forKey: "setupStep")
        exit(0)
    }

    /// Draws every Settings pane to PNGs, light and dark, without touching any permission or setting.
    private func renderSettings(to folder: String) {
        let states: [(SettingsPane, Bool, Bool)] = [
            (.general, false, false), (.touchBar, false, false), (.touchBar, true, true), (.controlStrip, false, false), (.dock, false, false), (.permissions, true, false)]
        let saved = UserDefaults.standard.string(forKey: "settingsPane")
        for (pane, touch, _) in states {
            for dark in [false, true] {
                let model = SettingsModel()
                model.pane = pane
                model.barShown = true
                model.login = true
                model.screenAllowed = true
                model.touchAllowed = touch
                model.dockOffered = true
                model.dockHidden = pane == .dock
                let window = SettingsWindow(model: model)
                window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                NSApp.activate()
                window.makeKeyAndOrderFront(nil)
                RunLoop.main.run(until: Date().addingTimeInterval(0.6))
                guard let view = window.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
                view.cacheDisplay(in: view.bounds, to: rep)
                let name = pane == .touchBar ? (touch ? "touch-bar-access" : "touch-bar-no-access") : pane.rawValue
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(folder)/\(name)-\(dark ? "dark" : "light").png"))
                window.orderOut(nil)
            }
        }
        UserDefaults.standard.set(saved, forKey: "settingsPane")
        exit(0)
    }

    /// Saves the strip to a PNG, logs the idle processor use and quits. Optional "--tap x" first
    /// taps the bar at x (0 to 1085), with "--essentials" as if the helper had no access. "--selftest" checks sound and brightness, leaving them as they were.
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
            probeScreen { log.notice("fresh copy of Taprow: screen recording \($0)") }
            engine?.probeTouch { log.notice("fresh copy of Taprow Touch: access \($0)") }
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
