import AppKit

/// The Dock's auto-hide setting, as Taprow reads and writes it.
protocol DockSetting {
    var autohide: Bool { get }
    /// Whether the Dock sits at the bottom, which is where the bar can go under it. A missing value means bottom.
    var atBottom: Bool { get }
    /// Returns false when macOS refuses or the change fails; the reason goes to the log.
    func setAutohide(_ on: Bool) -> Bool
}

/// Hides the Dock while the bar shows. Taprow remembers the value it changed, so quitting, unticking and the
/// next launch after a crash can put it back. A value Taprow did not change is never written.
struct DockChoice {
    var defaults = UserDefaults.standard
    var dock: DockSetting = SystemDock()
    private let key = "dockAutohideBeforeTaprow"

    /// The value to put back: stored only while Taprow has changed the Dock and not yet restored it.
    var original: Bool? { defaults.object(forKey: key) as? Bool }

    /// Turns auto-hide on, unless it is on already. Returns whether Taprow's change is in place.
    @discardableResult
    func hide() -> Bool {
        guard !dock.autohide else { return true }
        defaults.set(false, forKey: key)
        guard dock.setAutohide(true) else {
            defaults.removeObject(forKey: key)
            return false
        }
        return true
    }

    /// Puts back the stored value. Does nothing when Taprow changed nothing; keeps the stored value when the write fails, so the next try repeats it.
    func restore() {
        guard let original else { return }
        guard dock.setAutohide(original) else { return }
        defaults.removeObject(forKey: key)
    }
}

/// The real Dock: its value is read from its preferences and written through System Events, so the Dock reacts at once.
struct SystemDock: DockSetting {
    var autohide: Bool {
        CFPreferencesAppSynchronize("com.apple.dock" as CFString)
        return (CFPreferencesCopyAppValue("autohide" as CFString, "com.apple.dock" as CFString) as? NSNumber)?.boolValue ?? false
    }

    var atBottom: Bool {
        CFPreferencesAppSynchronize("com.apple.dock" as CFString)
        let orientation = CFPreferencesCopyAppValue("orientation" as CFString, "com.apple.dock" as CFString) as? String
        return orientation == nil || orientation == "bottom"
    }

    func setAutohide(_ on: Bool) -> Bool {
        guard let script = NSAppleScript(source: "tell application \"System Events\" to set autohide of dock preferences to \(on)") else {
            log.error("Dock auto-hide not set to \(on): the AppleScript did not compile")
            return false
        }
        var error: NSDictionary?
        script.executeAndReturnError(&error)
        guard let error else { return true }
        // -1743 is the answer when the Automation permission for System Events was refused.
        log.error("Dock auto-hide not set to \(on): \(error[NSAppleScript.errorMessage] as? String ?? "unknown reason", privacy: .public) (\(error[NSAppleScript.errorNumber] as? Int ?? 0))")
        return false
    }
}
