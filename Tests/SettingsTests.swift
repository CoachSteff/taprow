func testSettings() {
    check(SettingsPane.allCases.map(\.title) == ["General", "Touch Bar", "Control Strip", "Dock", "Permissions"], "panes in order")
    check(SettingsPane.dockOffered(atBottom: true, autohide: false, hiddenByTaprow: false), "dock offered at the bottom, shown")
    check(!SettingsPane.dockOffered(atBottom: true, autohide: true, hiddenByTaprow: false), "not offered when the user hides it")
    check(SettingsPane.dockOffered(atBottom: true, autohide: true, hiddenByTaprow: true), "offered to undo Taprow's change")
    check(!SettingsPane.dockOffered(atBottom: false, autohide: false, hiddenByTaprow: false), "not offered with the Dock at the side")
    check(SettingsPane.touchChoiceOffered(touchAllowed: true) && !SettingsPane.touchChoiceOffered(touchAllowed: false), "mode choice needs Taprow Touch")
}
