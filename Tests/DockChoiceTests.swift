import Foundation

/// Stands in for the Dock: counts writes, and can refuse them.
final class FakeDock: DockSetting {
    var autohide: Bool
    var atBottom = true
    var accepts = true
    var writes: [Bool] = []

    init(autohide: Bool) { self.autohide = autohide }

    func setAutohide(_ on: Bool) -> Bool {
        writes.append(on)
        guard accepts else { return false }
        autohide = on
        return true
    }
}

func testDockChoice() {
    let suite = "taprow-dock-tests-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }

    let dock = FakeDock(autohide: false)
    let choice = DockChoice(defaults: defaults, dock: dock)
    check(choice.original == nil, "a fresh store holds no original Dock value")
    check(choice.hide(), "hiding the Dock succeeds")
    check(dock.autohide && dock.writes == [true], "auto-hide turns on once")
    check(choice.original == false, "the value before Taprow, off, is stored")
    choice.restore()
    check(!dock.autohide && choice.original == nil, "unticking puts the stored value back and forgets it")
    check(dock.writes == [true, false], "restoring writes exactly once")

    let crashed = FakeDock(autohide: false)
    DockChoice(defaults: defaults, dock: crashed).hide()
    let relaunched = DockChoice(defaults: defaults, dock: crashed)
    relaunched.restore()
    check(!crashed.autohide && relaunched.original == nil, "after a crash, the next launch puts the stored value back")

    let already = FakeDock(autohide: true)
    let on = DockChoice(defaults: defaults, dock: already)
    check(on.hide(), "auto-hide already on counts as shown")
    check(already.writes.isEmpty && on.original == nil, "auto-hide already on: nothing written, nothing stored")
    on.restore()
    check(already.writes.isEmpty && already.autohide, "auto-hide already on: unticking leaves it alone")

    let refused = FakeDock(autohide: false)
    refused.accepts = false
    let no = DockChoice(defaults: defaults, dock: refused)
    check(!no.hide(), "a refused change reports failure")
    check(!refused.autohide && no.original == nil, "a refused change leaves the Dock and the store as they were")

    let stuck = FakeDock(autohide: false)
    let pending = DockChoice(defaults: defaults, dock: stuck)
    pending.hide()
    stuck.accepts = false
    pending.restore()
    check(pending.original == false, "a refused restore keeps the stored value for the next try")
}

func testDockPlacement() {
    let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
    let hidden = CGRect(x: 0, y: 0, width: 1512, height: 982)
    check(BarLayout.strip(screen: screen, visible: hidden).minY == 0, "a hidden Dock puts the bar on the screen's bottom edge")
    let almostHidden = CGRect(x: 0, y: 4, width: 1512, height: 978)
    check(BarLayout.strip(screen: screen, visible: almostHidden).minY == 0, "a hidden Dock that keeps a few points still puts the bar at the bottom edge")
    let shown = CGRect(x: 0, y: 70, width: 1512, height: 912)
    check(BarLayout.strip(screen: screen, visible: shown).minY == 70, "a visible Dock keeps the bar above it")
}
