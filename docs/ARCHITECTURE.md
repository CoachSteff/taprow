# Architecture

| File | What it does |
|---|---|
| `Sources/TouchBarEngine.swift` | Creates the simulated Touch Bar through private functions found at run time, captures its picture, sends touches |
| `Sources/BarPanel.swift` | The floating strip and the view that shows frames and forwards the mouse |
| `Sources/main.swift` | Menu bar item, permissions, login item, clean shutdown |

## What was learned about the engine (macOS 27.3, M5 Pro, no physical Touch Bar)

- `DFRTouchBarSimulatorCreate(2, nil)` starts a simulated Touch Bar: `TouchBarServer` and `ControlStrip` wake up and running apps register their buttons. `DFRTouchBarSimulatorInvalidate` ends it; icebar does that when hidden and on quit.
- The older `DFRSetStatus` / `SLSDFRDisplayStreamCreate` route only gets a Touch Bar for apps built with an SDK older than 10.15.2.
- **No live stream for third parties.** `TouchBarServer` checks the caller for Apple's private right `com.apple.private.touchbar.display.stream` and silently drops the request without it. The stream then starts without an error and never delivers a frame, with or without Screen Recording.
- Apple's own `screencapture -b` (documented in its man page) captures the simulated bar, in about 21 ms, and works under icebar's Screen Recording permission. That is the picture icebar shows.
- Touches go through `DFRTouchBarSimulatorPostEventWithMouseActivity`, which needs `kTCCServicePostEvent` (Accessibility in System Settings).
- The bar measures 1085 × 30 points, 2170 × 60 pixels.

## Pace

Each capture costs about 40 ms of processor time. icebar captures once a second when idle, five times a second while you type, and continuously for 1.5 seconds after a click or an app switch.

## Checks

Quit icebar first, then:

```bash
open -W ~/Applications/icebar.app --args --snapshot /tmp/bar.png --tap 789
```

This taps the bar at x = 789 (the Control Strip arrow), saves the picture, logs the idle processor use and quits. Start it with `open`, so macOS applies icebar's own permissions. Leave out `--tap` for the picture alone. Read the log with:

```bash
/usr/bin/log show --last 5m --predicate 'subsystem == "io.github.coachsteff.icebar"'
```

## Signing

macOS treats an app signed with a revoked certificate as malware. `build.sh` therefore asks Apple about each certificate and falls back to ad hoc signing.
