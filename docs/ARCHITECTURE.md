# Architecture

| File | What it does |
|---|---|
| `Helper/main.swift` | "icebar touch", a separate program: runs the simulated Touch Bar and passes touches on, nothing else |
| `Sources/TouchHelper.swift` | Starts the helper and talks to it over a private pipe |
| `Sources/TouchBarEngine.swift` | Captures the picture, sends touches to the helper |
| `Sources/Controls.swift` | Brightness, volume, mute and Siri, done by icebar itself, and the slider |
| `Sources/BarPanel.swift` | The floating strip and the view that shows the picture and handles clicks |
| `Sources/main.swift` | Menu bar item, permissions, login item, clean shutdown |

## What was learned about the engine (macOS 27.3, M5 Pro, no physical Touch Bar)

- `DFRTouchBarSimulatorCreate(2, nil)` starts a simulated Touch Bar: `TouchBarServer` and `ControlStrip` wake up and running apps register their buttons. `DFRTouchBarSimulatorInvalidate` ends it; icebar does that when hidden and on quit.
- The older `DFRSetStatus` / `SLSDFRDisplayStreamCreate` route only gets a Touch Bar for apps built with an SDK older than 10.15.2.
- **No live stream for third parties.** `TouchBarServer` checks the caller for Apple's private right `com.apple.private.touchbar.display.stream` and silently drops the request without it. The stream then starts without an error and never delivers a frame, with or without Screen Recording.
- Apple's own `screencapture -b` (documented in its man page) captures the simulated bar, in about 21 ms, and works under icebar's Screen Recording permission. That is the picture icebar shows.
- **No touches without full trust.** `DFRTouchBarSimulatorPostEventWithMouseActivity` works only with `kTCCServicePostEvent`, which belongs to Accessibility. macOS 27.3 calls that "System & App Protection Override" and it opens all data on the Mac. The new per-app variants (`…PerTarget`) need a target app; `TouchBarServer` passes none, so they don't apply (read from its code, not tried).
- Until the helper has that access, icebar carries out the four default Control Strip buttons itself: CoreAudio for sound, `DisplayServices` for the built-in display, and opening Siri. It finds them by position, 72 points each from the right edge, following the user's own order in `com.apple.controlstrip`.
- The bar measures 1085 × 30 points, 2170 × 60 pixels.

## Pace

Each capture costs about 40 ms of processor time. icebar captures once a second when idle, five times a second while you type, and continuously for 1.5 seconds after a click or an app switch.

## Checks

Quit icebar first, then:

```bash
open -W ~/Applications/icebar.app --args --snapshot /tmp/bar.png --tap 905 --selftest
```

This saves the strip with the volume slider open, logs the idle processor use and quits. `--tap x` clicks at x (0 to 1085; 833 brightness, 905 volume, 977 mute, 1049 Siri). `--selftest` changes mute, volume and brightness for an instant and puts them back. Start it with `open`, so macOS applies icebar's own permission. Read the log with:

```bash
/usr/bin/log show --last 5m --predicate 'subsystem == "io.github.coachsteff.icebar"'
```

## The helper

Full access goes to the smallest possible program (Steff, 20 December 2026: a complete bar, with the access in a helper).

- It has its own identity, `io.github.coachsteff.icebar.touch`. icebar starts it with `responsibility_spawnattrs_setdisclaim`, a private call; without that, macOS would count it as icebar and icebar itself would need the access.
- It checks that its parent is icebar, signed by the same developer. An ad hoc build therefore has no helper and no Touch Bar.
- It accepts only touch positions and a request for the permission, and limits positions to the bar.
- Both programs use the hardened runtime, so other software can't load code into them.
- What remains: whoever can sign as this developer, or finds a flaw in the helper, gets that access too. Keep the helper small.

## Signing

macOS treats an app signed with a revoked certificate as malware. `build.sh` therefore asks Apple about each certificate and falls back to ad hoc signing, which is enough to compile but not to run the bar.
