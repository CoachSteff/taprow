import Foundation

/// Whether the user hid the bar from the menu, remembered across launches.
struct BarChoice {
    var defaults = UserDefaults.standard

    /// nil until the user first shows or hides the bar.
    var hidden: Bool? { defaults.object(forKey: "barHidden") as? Bool }

    func store(hidden: Bool) { defaults.set(hidden, forKey: "barHidden") }

    /// At launch, by hand or at login: show the panel and start capturing, or leave both off.
    static func showAtLaunch(hidden: Bool?, screenAllowed: Bool) -> Bool {
        screenAllowed && hidden != true
    }
}
