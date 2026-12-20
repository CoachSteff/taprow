# Fixtures

Real frames of the simulated Touch Bar, 2170 x 60 pixels, captured with `screencapture -b -x` on a
MacBook Pro M5 Pro without a physical Touch Bar (macOS 27.3) on 20 December 2026, while Taprow kept
the bar running. `Tests/ControlTests.swift` replays them.

| File | What it shows | How it was made |
|---|---|---|
| `collapsed-four.png` | Collapsed strip, four buttons in the default order, a text field's buttons on the left | After `killall ControlStrip` with no `MiniCustomized` set: the restart drops the Now Playing button |
| `collapsed-five.png` | Collapsed strip, five buttons: Now Playing on the left | Chrome was playing audio, so macOS added its Now Playing button to the strip |
| `collapsed-five-app.png` | The same five, with a text field's buttons on the left | As above, a moment later with Craft Agents' text field in front |
| `reordered.png` | Collapsed strip, four buttons: Siri, mute, brightness, volume | `defaults write com.apple.controlstrip MiniCustomized -array com.apple.system.siri com.apple.system.mute com.apple.system.brightness com.apple.system.volume`, then `killall ControlStrip`. Afterwards the key was deleted again (it was not set before) and `ControlStrip` restarted |
| `expanded.png` | The full Control Strip | `--snapshot … --tap 789` from a build with Taprow Touch allowed: a tap on the strip's chevron |
| `slider.png` | The volume slider covering the strip, no Control Strip visible | `--snapshot … --tap 941`: a tap on the volume button of the five-button strip |
| `collapsed-three.png` | Collapsed strip with three buttons: neither four nor five | `MiniCustomized` set to brightness, volume, Siri, captured, then deleted again as above |
