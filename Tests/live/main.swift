// Live check of what VoiceOver and the keyboard get, against a running Taprow started with --essentials.
// Needs the Accessibility permission for whatever runs it. Puts back every value it changes.
//   swiftc -swift-version 5 -o build/live-check Sources/Controls.swift Sources/BarLayout.swift Sources/Essentials.swift Tests/live/main.swift && build/live-check
import AppKit
import ApplicationServices

func attr(_ e: AXUIElement, _ name: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
}
func kids(_ e: AXUIElement) -> [AXUIElement] { attr(e, "AXChildren") as? [AXUIElement] ?? [] }
func actions(_ e: AXUIElement) -> [String] { var a: CFArray?; AXUIElementCopyActionNames(e, &a); return a as? [String] ?? [] }
func find(_ e: AXUIElement, _ depth: Int = 6, _ ok: (AXUIElement) -> Bool) -> AXUIElement? {
    if ok(e) { return e }
    guard depth > 0 else { return nil }
    for k in kids(e) { if let f = find(k, depth - 1, ok) { return f } }
    return nil
}
func frame(_ e: AXUIElement) -> CGRect {
    var p = CGPoint.zero, s = CGSize.zero
    if let v = attr(e, "AXPosition") { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
    if let v = attr(e, "AXSize") { AXValueGetValue(v as! AXValue, .cgSize, &s) }
    return CGRect(origin: p, size: s)
}
func wait(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
func front() -> String { NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none" }
var failures = 0
func report(_ ok: Bool, _ what: String) { if !ok { failures += 1 }; print(ok ? "PASS" : "FAIL", what) }
func near(_ a: Float?, _ b: Float?) -> Bool { guard let a, let b else { return false }; return abs(a - b) < 0.01 }

setbuf(stdout, nil)
print("accessibility permission:", AXIsProcessTrusted())
guard let taprow = NSRunningApplication.runningApplications(withBundleIdentifier: "io.github.coachsteff.taprow").first else {
    print("FAIL Taprow is not running"); exit(1)
}
let app = AXUIElementCreateApplication(taprow.processIdentifier)
let windows = attr(app, "AXWindows") as? [AXUIElement] ?? []
guard let bar = windows.lazy.compactMap({ find($0) { attr($0, "AXDescription") as? String == "Touch Bar" } }).first else {
    print("FAIL no Touch Bar group among \(windows.count) windows"); exit(1)
}

let saved = (Brightness.value, Sound.volume, Sound.muted)
func restore() {
    if let v = saved.0 { Brightness.value = v }
    if let v = saved.1 { Sound.volume = v }
    if let v = saved.2 { Sound.muted = v }
}

// 1 and 2: the buttons, as VoiceOver reads them.
var buttons: [String: AXUIElement] = [:]
for k in kids(bar) {
    let role = attr(k, "AXRole") as? String ?? "?", name = attr(k, "AXDescription") as? String ?? attr(k, "AXTitle") as? String ?? ""
    let enabled = attr(k, "AXEnabled") as? Bool ?? false, help = attr(k, "AXHelp") as? String ?? ""
    print("  \(role) \"\(name)\" enabled=\(enabled) actions=\(actions(k)) frame=\(frame(k)) help=\"\(help)\"")
    if role == "AXButton" { buttons[name] = k }
    if !enabled { report(!help.isEmpty, "\(name) is unavailable and says why: \(help)") }
}
for name in ["Brightness", "Volume", "Mute", "Siri"] {
    report(buttons[name].map { actions($0).contains("AXPress") } == true, "\(name) is a button with a press action")
}
func slider() -> AXUIElement? { find(bar, 4) { attr($0, "AXRole") as? String == "AXSlider" } }
func pressSlider(_ name: String, read: () -> Float?, write: (Float) -> Void) {
    guard let button = buttons[name], attr(button, "AXEnabled") as? Bool == true, let was = read() else { return print("skip \(name): unavailable") }
    AXUIElementPerformAction(button, "AXPress" as CFString)
    wait(0.5)
    guard let s = slider() else { return report(false, "pressing \(name) opens its slider") }
    let target = max(0.1, was - 0.1)
    AXUIElementSetAttributeValue(s, "AXValue" as CFString, NSNumber(value: target))
    wait(0.3)
    let now = read()
    write(was)
    wait(0.3)
    report(near(now, target) && near(read(), was), "pressing \(name) opens its slider, which sets it: \(was) -> \(now ?? -1) -> back \(read() ?? -1)")
}
pressSlider("Brightness", read: { Brightness.value }, write: { Brightness.value = $0 })
wait(3.5) // the slider leaves by itself
pressSlider("Volume", read: { Sound.volume }, write: { Sound.volume = $0 })
wait(3.5)
if let mute = buttons["Mute"], let was = Sound.muted {
    AXUIElementPerformAction(mute, "AXPress" as CFString); wait(0.3)
    let now = Sound.muted
    AXUIElementPerformAction(mute, "AXPress" as CFString); wait(0.3)
    report(now == !was && Sound.muted == was, "pressing Mute mutes: \(was) -> \(now.map(String.init) ?? "none") -> back \(Sound.muted.map(String.init) ?? "none")")
}

// 4: a real mouse click on the bar leaves the app in front where it is.
if let volume = buttons["Volume"] {
    let before = front(), at = CGPoint(x: frame(volume).midX, y: frame(volume).midY)
    for type in [CGEventType.leftMouseDown, .leftMouseUp] {
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: at, mouseButton: .left)?.post(tap: .cghidEventTap)
        wait(0.05)
    }
    wait(0.5)
    report(slider() != nil, "a click in the middle of the Volume button's frame opens the volume slider")
    report(front() == before, "after a mouse click on the bar the app in front is still \(before) (now \(front()))")
    wait(3.5)
}

// 3: the status menu, from the keyboard: open it as Control-F8 and Return would, then only keys.
func key(_ code: CGKeyCode) {
    for down in [true, false] { CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)?.post(tap: .cghidEventTap) }
    wait(0.25)
}
let (down, right, enter) = (CGKeyCode(125), CGKeyCode(124), CGKeyCode(36))
// A full menu bar hides some items behind "Show Hidden Menu Bar Items"; Control-F8 reaches that too.
func overflow() -> AXUIElement? {
    let everything = AXUIElementCreateSystemWide()
    for x in stride(from: 0, to: Float(NSScreen.screens[0].frame.width), by: 8) {
        var e: AXUIElement?
        if AXUIElementCopyElementAtPosition(everything, x, 10, &e) == .success, let e,
           attr(e, "AXIdentifier") as? String == "menu-bar-overflow-indicator" { return e }
    }
    return nil
}
func selected(_ menu: AXUIElement) -> String? {
    kids(menu).first { attr($0, "AXSelected") as? Bool == true }.flatMap { attr($0, "AXTitle") as? String }
}
// Opens the status menu, then only arrow keys and Return: down to Essentials, right, down to the item.
func viaMenu(_ title: String) {
    if attr(app, "AXExtrasMenuBar") == nil, let more = overflow() {
        AXUIElementPerformAction(more, "AXPress" as CFString)
        wait(0.8)
    }
    guard let extras = attr(app, "AXExtrasMenuBar"), let item = kids(extras as! AXUIElement).first else { return report(false, "Taprow has a status item") }
    AXUIElementPerformAction(item, "AXPress" as CFString)
    wait(0.5)
    guard let menu = kids(item).first, let essentials = kids(menu).first(where: { attr($0, "AXTitle") as? String == "Essentials" }) else {
        key(53); return report(false, "the status menu has Essentials")
    }
    for _ in 0..<10 where selected(menu) != "Essentials" { key(down) }
    key(right)
    guard let submenu = kids(essentials).first else { key(53); return report(false, "Essentials opens a submenu") }
    print("  Essentials submenu:", kids(submenu).map { "\(attr($0, "AXTitle") as? String ?? "")\(attr($0, "AXEnabled") as? Bool == true ? "" : " (off)")" })
    for _ in 0..<10 where selected(submenu) != title { key(down) }
    print("  Return on:", selected(submenu) ?? "nothing")
    guard selected(submenu) == title else { key(53); key(53); return report(false, "the keyboard reaches \(title)") }
    key(enter)
    wait(0.5)
}
if let was = Sound.volume {
    viaMenu("Volume Down")
    let now = Sound.volume
    Sound.volume = was
    report(near(now, Control.step(was, by: -1)), "Essentials > Volume Down from the keyboard: \(was) -> \(now ?? -1) -> back \(Sound.volume ?? -1)")
}
if let was = Brightness.value {
    viaMenu("Brightness Down")
    let now = Brightness.value
    Brightness.value = was
    report(near(now, Control.step(was, by: -1)), "Essentials > Brightness Down from the keyboard: \(was) -> \(now ?? -1) -> back \(Brightness.value ?? -1)")
}
if let was = Sound.muted {
    viaMenu("Mute")
    let now = Sound.muted
    Sound.muted = was
    report(now == !was, "Essentials > Mute from the keyboard: \(was) -> \(now.map(String.init) ?? "none") -> back \(Sound.muted.map(String.init) ?? "none")")
}

// Siri last, since it comes to the front. Its panel belongs to another process, which takes Escape to close.
func siriWindows() -> [[String: Any]] {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    return list.filter { ($0[kCGWindowOwnerName as String] as? String)?.contains("Siri") == true && ($0[kCGWindowLayer as String] as? Int ?? 0) > 0 }
}
func siriShows() -> Bool { !siriWindows().isEmpty }
func closeSiri() {
    for _ in 0..<6 where siriShows() {
        for pid in Set(siriWindows().compactMap { $0[kCGWindowOwnerPID as String] as? pid_t }) {
            for down in [true, false] { CGEvent(keyboardEventSource: nil, virtualKey: 53, keyDown: down)?.postToPid(pid); wait(0.05) }
        }
        wait(1)
    }
    NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Siri").forEach { $0.terminate() }
    wait(1)
}
if let siri = buttons["Siri"] {
    AXUIElementPerformAction(siri, "AXPress" as CFString)
    wait(2)
    report(siriShows(), "pressing Siri opens Siri")
    closeSiri()
    if siriShows() { print("skip Essentials > Open Siri: Siri is still open") } else {
        viaMenu("Open Siri")
        wait(2)
        report(siriShows(), "Essentials > Open Siri from the keyboard opens Siri")
        closeSiri()
    }
}
restore()
print(failures == 0 ? "all live checks passed" : "\(failures) live checks failed")
exit(failures == 0 ? 0 : 1)
