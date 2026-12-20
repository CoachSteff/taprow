# Architecture

| File | What it does |
|---|---|
| `Helper/main.swift` | "Taprow Touch", a separate program: runs the simulated Touch Bar and passes touches on, nothing else |
| `Sources/TouchHelper.swift` | Starts the helper and talks to it over a private pipe |
| `Sources/TouchBarEngine.swift` | Captures the picture, sends touches to the helper |
| `Sources/Controls.swift` | Brightness, volume, mute and Siri, done by Taprow itself, and the slider |
| `Sources/BarPanel.swift` | The strip on screen and the view that shows the picture and handles clicks |
| `Sources/BarLayout.swift` | Place of the strip, and how the picture is spread over its width: esc left, Control Strip right, the app's buttons centred between |
| `Sources/SetupWindow.swift` | The setup window and its four steps |
| `Sources/SettingsWindow.swift` | The Settings window: sidebar panes (General, Touch Bar, Control Strip, Dock, Permissions); every switch calls the action the menu uses |
| `Sources/main.swift` | Menu bar item, setup, permissions, login item, clean shutdown, checks |
| `Resources/draw-icons.swift` | Draws both icons |
| `Tests/`, `test.sh` | The tests, run with `./test.sh` |

## What was learned about the engine (macOS 27.3, M5 Pro, no physical Touch Bar)

- `DFRTouchBarSimulatorCreate(2, nil)` starts a simulated Touch Bar: `TouchBarServer` and `ControlStrip` wake up and running apps register their buttons. `DFRTouchBarSimulatorInvalidate` ends it; Taprow does that when hidden and on quit.
- The older `DFRSetStatus` / `SLSDFRDisplayStreamCreate` route only gets a Touch Bar for apps built with an SDK older than 10.15.2.
- **No live stream for third parties.** `TouchBarServer` checks the caller for Apple's private right `com.apple.private.touchbar.display.stream` and silently drops the request without it. The stream then starts without an error and never delivers a frame, with or without Screen Recording.
- Apple's own `screencapture -b` (documented in its man page) captures the simulated bar, in about 21 ms, and works under Taprow's Screen Recording permission. That is the picture Taprow shows.
- **No touches without full trust.** `DFRTouchBarSimulatorPostEventWithMouseActivity` works only with `kTCCServicePostEvent`, which belongs to Accessibility. macOS 27.3 calls that "System & App Protection Override" and it opens all data on the Mac. The new per-app variants (`…PerTarget`) need a target app; `TouchBarServer` passes none, so they don't apply (read from its code, not tried).
- Until the helper has that access, Taprow carries out the four default Control Strip buttons itself: CoreAudio for sound, `DisplayServices` for the display, and opening Siri. It finds them by position from the right edge: four buttons of 72 points, or five of 57.6 when an app has added its own, which only the picture shows. It follows the user's own order in `com.apple.controlstrip`. It acts only when the picture clearly shows the collapsed strip with four or five buttons; on the full strip, a slider or anything unclear a click does nothing. `Tests/fixtures/` holds real frames of each case.
- A slider or the full strip can cover the middle of the bar. So Taprow spreads the picture over the screen width only when it sees the collapsed Control Strip.
- The bar measures 1085 × 30 points, 2170 × 60 pixels.

## Setup

- macOS gives a running program the same answer about a permission for as long as it lives. So while the setup window waits, Taprow asks a fresh copy every 1.5 seconds: itself with `--probe-screen`, the helper with `check`. New access for the helper restarts the helper, not Taprow.
- The step is remembered, because macOS may offer to quit and reopen Taprow halfway.
- The limited version is the default. Full access is a separate choice that says what it opens.
- Once Taprow Touch has access, setup and the menu offer the essentials again. That choice (`touchMode` in the defaults) is read on every click, so forwarding stops at once and comes back without a new grant. Taprow cannot take the access back; only System Settings can, and the screen says so.
- The window moves to the left edge while System Settings is open, so it doesn't cover the macOS warning.

## Dock

macOS never lets an app draw under a visible Dock, so with the Dock always shown the bar sits right above it. The menu item "Hide the Dock while Taprow shows" (only offered with the Dock at the bottom) turns on the Dock's auto-hide through System Events, which asks for Automation permission once. The bar's window sits just below the Dock's level, so a hidden Dock slides over it and the bar moves to the screen's bottom edge. Taprow records the value it found, and puts it back on untick, on quit and on the next launch after a crash. When auto-hide was already on, Taprow never writes the setting.

## Pace

Each capture costs about 40 ms of processor time. Taprow captures once a second when idle, five times a second while you type, and continuously for 1.5 seconds after a click or an app switch.

A capture that fails (screencapture ends with an error, leaves no file or no picture, or runs past its 3-second limit and is stopped) is logged as `capture failed`. Three in a row and the bar says the picture stopped updating, with a Retry button, and ignores clicks; the next good capture brings it back. For the first 2 seconds after start the simulated bar may not exist yet, so failures then do not count.

## Checks

`./test.sh` compiles the code in `Sources/` (without its `main.swift`) together with `Tests/` and runs every test. It needs no permission and leaves the running app alone. A new test file adds its function to the list in `Tests/main.swift`.

For the live checks, quit Taprow first, then:

```bash
open -W ~/Applications/Taprow.app --args --snapshot /tmp/bar.png --tap 905 --selftest
```

This saves the strip with the volume slider open, logs the idle processor use and quits. `--tap x` clicks at x (0 to 1085; 833 brightness, 905 volume, 977 mute, 1049 Siri). `--selftest` changes mute, volume and brightness for an instant and puts them back. It also asks fresh copies of both programs for their permissions. Start it with `open`, so macOS applies Taprow's own permission. Read the log with:

```bash
/usr/bin/log show --last 5m --predicate 'subsystem == "io.github.coachsteff.taprow"'
```

To see every setup screen, light and dark, without touching a permission (the folder must exist):

```bash
build/Taprow.app/Contents/MacOS/Taprow --render-setup /tmp/setup
```

To see every Settings pane, light and dark, title bar included (the folder must exist). The window draws its own sidebar, switches, buttons and colours in SwiftUI rather than through AppKit, so `ImageRenderer` can draw it off screen exactly as it shows, without Screen Recording. Keep it that way: a system `List`, `Toggle` switch, `Picker` or `ScrollView` in the panes would come out blank or grey in the render.

```bash
build/Taprow.app/Contents/MacOS/Taprow --render-settings /tmp/settings
```

The bar is one picture, so without Taprow Touch it gives VoiceOver its own buttons for brightness, volume, mute and Siri, placed where they are drawn; one this Mac can't change is off, with the reason as help. The keyboard gets the same four in the status menu under Essentials, so the bar itself never takes the focus. To check both with the Accessibility permission, start Taprow with `open -g build/Taprow.app --args --essentials`, then run the live check, which presses every button, clicks the bar, walks the menu with arrow keys and puts every value back:

```bash
swiftc -swift-version 5 -o build/live-check Sources/Controls.swift Sources/BarLayout.swift Sources/Essentials.swift Tests/live/main.swift && build/live-check
```

## The helper

Full access goes to the smallest possible program.

- It has its own identity, `io.github.coachsteff.taprow.touch`. Taprow starts it with `responsibility_spawnattrs_setdisclaim`, a private call; without that, macOS would count it as Taprow and Taprow itself would need the access.
- It checks that its parent is Taprow, signed by the same developer. A build without a developer certificate can't check that, so there the helper only runs the bar: it refuses every touch, whatever access it has.
- It accepts only touch positions and a request for the permission, and limits positions to the bar.
- Both programs use the hardened runtime, so other software can't load code into them.
- What remains: whoever can sign as this developer, or finds a flaw in the helper, gets that access too. Keep the helper small.

## Signing

macOS treats an app signed with a revoked certificate as malware. `build.sh` therefore asks Apple about each certificate and falls back to ad hoc signing. That build shows the bar with the essentials only, and needs its permission again after each build. `SIGN_WITH=- ./build.sh` makes one on purpose.

`./release.sh` makes the download: Developer ID signature, notarized and stapled by Apple, zipped, and checked as it comes out of the zip. It publishes nothing. What it needs once is at the top of the script.
