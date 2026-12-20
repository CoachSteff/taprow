import Foundation

/// What a click on the bar does once Taprow Touch has access: pass it on, or stay with the essentials.
/// Choosing the essentials leaves the macOS permission in place; only System Settings removes it.
enum TouchMode: String {
    case essentials, everyButton

    /// Where a click goes. Without access every click stays with Taprow's own controls.
    static func forwards(_ mode: TouchMode, helperAllowed: Bool) -> Bool { helperAllowed && mode == .everyButton }
}

struct TouchModeStore {
    var defaults: UserDefaults = .standard

    /// Nothing stored means every button, so people who gave access before this choice existed keep it.
    var mode: TouchMode {
        get { defaults.string(forKey: "touchMode").flatMap(TouchMode.init) ?? .everyButton }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "touchMode") }
    }
}
