import Foundation

func testBarChoice() {
    check(!BarChoice.showAtLaunch(hidden: true, screenAllowed: true), "hidden by choice: no panel, no capture")
    check(BarChoice.showAtLaunch(hidden: false, screenAllowed: true), "shown by choice: panel and capture")
    check(BarChoice.showAtLaunch(hidden: nil, screenAllowed: true), "nothing stored, screen allowed: shown")
    check(!BarChoice.showAtLaunch(hidden: nil, screenAllowed: false), "no screen recording: nothing to show")

    let suite = "taprow-tests-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let choice = BarChoice(defaults: defaults)
    check(choice.hidden == nil, "a fresh store holds no choice")
    choice.store(hidden: true)
    check(BarChoice(defaults: defaults).hidden == true, "hiding is remembered")
    choice.store(hidden: false)
    check(BarChoice(defaults: defaults).hidden == false, "showing is remembered")
}
