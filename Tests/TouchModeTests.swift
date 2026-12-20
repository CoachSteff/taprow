import Foundation

func testTouchMode() {
    check(!TouchMode.forwards(.essentials, helperAllowed: true), "with access and the essentials chosen, a click stays with Taprow")
    check(!TouchMode.forwards(.everyButton, helperAllowed: false), "without access a click stays with Taprow")
    check(TouchMode.forwards(.everyButton, helperAllowed: true), "with access and every button chosen, a click goes to the helper")

    let suite = "taprow-tests-\(getpid())"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    check(TouchModeStore(defaults: defaults).mode == .everyButton, "nothing stored means every button")
    TouchModeStore(defaults: defaults).mode = .essentials
    check(TouchModeStore(defaults: UserDefaults(suiteName: suite)!).mode == .essentials, "the essentials are read back after a relaunch")

    // Back to every button: the access that is already there is used again, no new grant.
    TouchModeStore(defaults: defaults).mode = .everyButton
    let mode = TouchModeStore(defaults: UserDefaults(suiteName: suite)!).mode
    check(mode == .everyButton && TouchMode.forwards(mode, helperAllowed: true), "every button forwards again with the same access")
}
