# Architecture

| File | What it does |
|---|---|
| `Sources/TouchBarEngine.swift` | Finds Apple's private functions at run time, switches the engine on and off, receives frames, sends touches |
| `Sources/BarPanel.swift` | The floating strip and the view that shows frames and forwards the mouse |
| `Sources/main.swift` | Menu bar item, permissions, login item, clean shutdown |

## What was learned about the engine (macOS 27.3, M5 Pro, no physical Touch Bar)

- `DFRSetStatus(2)` starts `TouchBarServer` and `ControlStrip`; `DFRSetStatus(0)` switches the bar off. icebar always does the latter on quit.
- The virtual display attaches a moment later. Until then `CGDisplayStreamStart` returns 1000, so the app retries.
- Without Screen Recording permission the stream starts without an error, but no frame was ever delivered.
- `DFRFoundationPostEventWithMouseActivity` is refused by `TouchBarServer` without `kTCCServicePostEvent` (Accessibility in System Settings).
- The bar measures 1085 × 30 points.

## Checks

- `build/icebar.app/Contents/MacOS/icebar --snapshot /path/panel.png` draws the panel to a PNG and quits.
- `/usr/bin/log show --last 5m --predicate 'subsystem == "io.github.coachsteff.icebar"'` shows permissions, stream start and first frame.

## Signing

macOS treats an app signed with a revoked certificate as malware. `build.sh` therefore asks Apple about each certificate and falls back to ad hoc signing.
