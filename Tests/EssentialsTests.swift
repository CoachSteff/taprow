import AppKit

func testEssentials() {
    let four = Control.slots(barWidth: 1085, buttonWidth: 72)
    check(four.count == 4 && four.map(\.midX) == [1049, 977, 905, 833], "four buttons of 72 sit where --tap expects them")
    check(Control.slots(barWidth: 1085, buttonWidth: 57.6).count == 5, "five buttons share the room when an app adds one")
    check(BarLayout.drawn(four[0], width: 1085) == four[0], "a bar as wide as the picture draws it where it is")
    check(BarLayout.drawn(four[0], width: 1500).minX == 1013 + 415, "a wider bar moves the Control Strip to its right edge")
    check(BarLayout.drawn(four[0], width: 542.5).width == 36, "a narrower bar shrinks the buttons with it")
    check(Control.step(0.5, by: 1) == 0.5625 && Control.step(0.98, by: 1) == 1 && Control.step(0.02, by: -1) == 0, "a key step is a sixteenth, within 0 and 1")
    check([Control.brightness, .volume, .mute, .siri].map(\.name) == ["Brightness", "Volume", "Mute", "Siri"], "the buttons have their names")
    check(Control.siri.unavailable == nil, "Siri always opens")

    let view = NSView()
    for control in [Control.brightness, .mute] {
        let element = EssentialElement(control, parent: view) { _ in }
        element.update(frame: four[0])
        check(element.accessibilityRole() == .button && element.accessibilityLabel() == control.name, "\(control.name) is a button with its name")
        check(element.isAccessibilityEnabled() == (control.unavailable == nil) && element.accessibilityHelp() == control.unavailable,
              "\(control.name) says why it is unavailable, if it is")
    }

    let menu = EssentialsMenu()
    menu.menuNeedsUpdate(menu.menu)
    let items = menu.menu.items
    check(items.map(\.title) == ["Brightness Up", "Brightness Down", "Volume Up", "Volume Down", "Mute", "Open Siri"], "the Essentials menu has all four")
    check(items.allSatisfy { $0.action != nil && $0.target === menu }, "every Essentials item does something")
    check(items[0].isEnabled == (Control.brightness.unavailable == nil) && items[0].toolTip == Control.brightness.unavailable,
          "an Essentials item this Mac can't carry out is off, with the reason")
}
