# Changelog

All notable changes, in the format of [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow [Semantic Versioning](https://semver.org).

## [Unreleased]

## [0.3.0] - 2026-12-20

### Added

- A menu item hides the Dock while Taprow shows, so the bar can sit at the bottom edge of the screen; your own Dock setting comes back when you untick it, quit, or after a crash (B-015)
- A Settings window (⌘,) with every choice from the menu, the Dock option, the state of each permission and a first look at the Control Strip pane (B-017)

### Changed

- On a wide screen the app's buttons, such as typing suggestions, sit centred between esc and the Control Strip instead of at the left (B-016)

## [0.2.0] - 2026-12-20

### Added

- People who gave Taprow Touch full access can choose the essentials again, from setup or the menu bar; the choice is remembered (B-011)
- Brightness, volume, mute and Siri can be found and pressed with VoiceOver, and reached from the keyboard through an Essentials menu in the menu bar (B-012)

### Fixed

- A bar you hid stays hidden after a restart or a login, and takes no pictures while hidden (B-013)
- In the essentials, a click does something only when the bar clearly shows the button under it; on the full Control Strip or a slider it no longer triggers a hidden one (B-014)
- When the Touch Bar picture stops updating, the bar says so and offers Retry instead of showing an old picture you could click; it recovers by itself on the next good picture (B-010)

## [0.1.0] - 2026-12-20

### Added

- The Touch Bar built into macOS, shown on screen, with working brightness, volume, mute and Siri buttons (B-001)
- Every button on the bar can work, through the separate helper Taprow Touch, the only part that gets full access (B-002)
- A setup window that guides new users through the permissions and starts with the limited version (B-003)
- A download signed with a Developer ID and notarized by Apple (B-004)
- Public source under the MIT licence; builds without a developer certificate show the bar with the essentials (B-005)
- The app is called Taprow and has its own icons (B-006)
- Clicks land on the right button when another app adds its own to the Control Strip, and buttons that cannot work say why (B-007)
- The bar fills the width of the screen and sits right above the Dock, or at the very bottom when the Dock is hidden or on the side (B-008)

[Unreleased]: https://github.com/CoachSteff/taprow/compare/v0.3.0...HEAD
[0.3.0]: https://github.com/CoachSteff/taprow/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/CoachSteff/taprow/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/CoachSteff/taprow/releases/tag/v0.1.0
