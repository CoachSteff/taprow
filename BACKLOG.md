---
title: Backlog — Taprow
project: taprow
next_id: 20
last_groomed: 2026-12-20
---

## Doing
### B-016 Centre the app's buttons in the space left of the Control Strip  `P2`
- Added: 2026-12-20 · source: Steff (screenshot: typing suggestions sit left, empty middle)
- Done when:
  1. On a screen wider than the bar with the collapsed Control Strip, the app part (right of esc, left of the split) is drawn centred between esc and the Control Strip: a test asserts the gap left and right of it differs by at most 1 point; esc starts at the left edge and the Control Strip ends at the right edge.
  2. Every x in a drawn part maps back through `shift` to the same picture point it was drawn from (test over the esc, app and Control Strip parts at two screen widths); the gaps give nil.
  3. Without a split (slider or full Control Strip open) and on a screen no wider than the bar, `drawn` and `shift` return what they return today (test).
  4. Live in TextEdit, under the lock: a `--snapshot` shows the typing suggestions centred, and a click on a suggestion inserts that word.
  5. `./test.sh` and `./build.sh` pass.
- Cause: the picture is Apple's own 1085-point bar. `BarLayout.drawn` and `shift` keep the left part where Apple drew it and move only the Control Strip to the right edge, so all extra screen width becomes an empty gap in the middle.
- Promoted: 2026-12-20 · by: 261220-polished-birch
- Started: 2026-12-20
- Sprint: 261220-airy-sequoia · worker: 261220-apt-storm · attempt: 1


### B-017 Give Taprow a Settings window in the Dayshade style  `P2`
- Added: 2026-12-20 · source: Steff, reference: CoachSteff/dayshade `Sources/SettingsView.swift`
- Done when:
  1. "Settings…" (⌘,) in the Taprow menu opens one window, brought to the front and reused when already open, with a sidebar of panes, each with a coloured rounded icon, and content in cards with the switch on the right edge, as in Dayshade `Sources/SettingsView.swift`.
  2. Every choice in the menu is there and writes the same defaults key the menu reads: show the bar, Essentials or every button (only with Taprow Touch access, as in the menu), open at login, and the Dock option from B-015. Permissions (Screen Recording, Taprow Touch) show their state with a button that opens the right System Settings pane. If the B-018 investigation finds the Control Strip route works, a placeholder pane for it with no editing.
  3. The menu keeps the quick actions (show the bar, Essentials, quit); with `setupDone` removed, launch still opens setup.
  4. `Taprow --render-settings <folder>` writes a PNG of each pane, light and dark, the way `--render-setup` does.
  5. `./test.sh` and `./build.sh` pass.
- Promoted: 2026-12-20 · by: 261220-polished-birch
- Started: 2026-12-20
- Sprint: 261220-airy-sequoia · worker: 261220-gentle-robin · attempt: 2 (attempt 1, 261220-brisk-chrome on Sonnet, failed criterion 4: renders lose selection, dark mode and accent)

## Ready
### B-003 Guide new users through setup in one window  `P1`
- Added: 2026-12-20 · source: Steff
- Done when:
  1. Someone who has never seen the app completes the setup without help.
  2. Each step ticks itself off when macOS reports the permission.
  3. Dragging the helper into the list works, or is taken out of the instructions.
- Progress: 2026-12-20, the window is built and one person completed it on a Mac that never had Taprow. The icon to drag was overlooked, so adding with + is now the first instruction.

### B-007 Make the buttons right on every Mac, and say why one does nothing  `P2`
- Added: 2026-12-20 · source: Steff
- Done when:
  1. Brightness works on an external Apple display.
  2. The messages for a display or sound output that can't be changed are seen on real hardware.
- Progress: 2026-12-20, built. Clicks land on the right button with four and with five buttons in the Control Strip. The fixture criterion moved to B-014 on 2026-12-20, so this item holds only the hardware checks.
### B-008 Fill the screen width and sit at the bottom  `P2`
- Added: 2026-12-20 · source: Steff
- Done when:
  1. A hidden Dock slides over the bar and stays usable.
  2. The bar follows when screens are added, removed or resized.
- Progress: 2026-12-20, the bar spans the screen at its own height, right above a visible Dock. macOS keeps the Dock at the screen edge, so nothing can go below a visible one.

### B-018 Let users customise the Control Strip, as on a real MacBook Pro  `P3`
- Added: 2026-12-20 · source: Steff
- Done when:
  1. A Control Strip pane in Settings (B-017) adds, removes and reorders up to four buttons from ControlStrip's own list; after Save, `defaults read com.apple.controlstrip MiniCustomized` prints exactly that order.
  2. Within 5 s of Save, `pgrep ControlStrip` gives a new PID and `screencapture -b` shows the chosen buttons (compare the fixture from the investigation, `r1-03-mini-after-killall.png`, added to `Tests/fixtures/`).
  3. Save writes only `MiniCustomized` and `FullCustomized`: a test exports the domain before and after, every other key unchanged.
  4. "Restore defaults" removes both keys; `defaults read com.apple.controlstrip` shows neither and the snapshot shows brightness, volume, mute, Siri.
  5. The ControlStrip restart does not trip "picture stopped updating" (no such log line within 10 s of Save).
  6. `./test.sh`: with the `r1-03` frame and that strip, `Control.at` finds mute at x 1049 and nil for the other three.
  7. In Essentials mode the pane says other buttons work only with Taprow Touch (seen in `--render-settings`, light and dark).
  8. With Taprow Touch access, `--tap 788` (the arrow) then `--snapshot` shows the expanded strip in the `FullCustomized` order.
- Investigation: 2026-12-20, worker 261220-warm-granite, report in sprint 261220-airy-sequoia's data folder (`b018/report.md`). Route 1 (Control Strip): writing `MiniCustomized` and `killall ControlStrip` shows the new strip within 4 s, no permission needed; notifications don't reload it. Restore with `defaults write <domain> <xml>`, because `defaults import` merges. Route 2 (dragging from an app's "Customize Touch Bar…" palette): does not work, the palette covers Taprow's strip and drops never reach the bar; only forwarding the drag through Taprow Touch could, not tried. Checked by the lead: domain identical to the original afterwards, snapshot shows screen lock, Focus, screenshot, mute.
- Promoted: 2026-12-20 · by: sprint

## Open
### B-009 Test on older macOS versions  `P2`
- Added: 2026-12-20 · source: session, README
- Done when:
  1. Taprow ran on macOS 15 and 26, or the README names the oldest version that works.

### B-019 Find out whether an app's Touch Bar buttons can be dragged onto Taprow's bar through Taprow Touch  `P3`
- Added: 2026-12-20 · source: B-018 investigation (route 2)
- Done when: (not yet defined; an experiment that forwards a palette drag as simulator mouse events through Taprow Touch, with full access, says whether a dropped item reaches the simulated bar)
- Checked: 2026-12-20, a drag onto the strip does not work because Safari's palette covers it.

## Blocked
## Done
### B-015 Put the bar at the screen edge when the Dock is always shown  `P2`
- Added: 2026-12-20 · source: Steff (screenshot: bar sits above a visible Dock)
- Done: 2026-12-20 · 1: live under the lock, auto-hide 0 to 1 through the menu's own handler (a throwaway launch argument; the status item is not reachable by accessibility on macOS 27.3), bar frame y 1125 + 44 = screen height 1169, no System Settings opened · 2: untick 1 to 0 while running, quit 1 to 0, `kill -9` left 1 and the next launch restored 0 and removed the stored original; already-on writes nothing (test) · 3: refused write leaves the item unticked and the bar above the Dock (test), log line with the AppleScript error read in code · 4: `./test.sh` 8 groups incl. "dock choice", `./build.sh` ok after the merge · commit 03d3efe
- Notes: the Automation prompt did not show on this Mac (grant likely in place already), so the first-run prompt is unseen. The lead changed the menu so the item ticks only when Taprow hid the Dock and stays away when the user hides it themselves (8d9aad3).

### B-012 Make Essentials controls usable without a mouse  `P2`
- Added: 2026-12-20 · source: app review, session 261220-fresh-elk
- Done: 2026-12-20 · 1: live accessibility script (`Tests/live/`) lists AXButton Brightness, Volume, Mute, Siri with AXPress and presses each, values restored · 2: unavailable state with the reason as help text covered by `./test.sh` "essentials"; on this Mac every control can change, so not seen live · 3: Essentials submenu in the status menu, driven live with arrow keys and Return · 4: frontmost app unchanged after `--tap 905` and after a real click · 5: `./test.sh` 6 groups and `./build.sh` pass after merging all sprint items · commit ecc3ccf
- Notes: on a full menu bar macOS 27 tucks Taprow's icon under "Show Hidden Menu Bar Items"; reaching it with Control-F8 was not tested. A VoiceOver pass by a person is still worth doing.
- Released: v0.2.0

### B-010 Recover when the Touch Bar picture stops updating  `P1`
- Added: 2026-12-20 · source: app review, session 261220-fresh-elk
- Done: 2026-12-20 · 1-3: `./test.sh` "capture" passes after the merge with B-011, B-013 and B-014 (non-zero exit, missing file, non-image, real timeout stopped, unchanged frame; stale overlay blocks clicks and taps; Retry or the next frame restores them) · 4: `./build.sh` ok; worker's three live `--snapshot` runs logged no capture failure · commit 76e7a8d
- Notes: screencapture reports "Touch Bar not available" for about 100 ms after start; failures in the first 2 s after start() are ignored for that reason.
- Released: v0.2.0

### B-014 Act only on Essentials buttons the picture proves are there  `P2`
- Added: 2026-12-20 · source: split from B-007 by sprint 261220-witty-channel
- Done: 2026-12-20 · 1: seven real 2170 x 60 frames in `Tests/fixtures/` with a README (slider frame stands in for "no Control Strip visible"; no app-only full bar could be produced) · 2-3: `./test.sh` "controls" passes after the merge with B-011 and B-013 · 4: `Control.at(x:image:strip:)`, `MiniCustomized` absent before and after · 5: `./build.sh` ok · commit 678c2d2
- Notes: the four/five detection is now strict (clear separator lines required). The fixtures come from one MacBook Pro; a frame from the Mac Studio or an external display that scores in between makes Essentials clicks do nothing. Worth a look under B-007's hardware checks.
- Released: v0.2.0

### B-013 Remember whether the Touch Bar is hidden  `P3`
- Added: 2026-12-20 · source: app review, session 261220-fresh-elk
- Done: 2026-12-20 · 1: `./test.sh` "bar choice" passes (hidden, shown, nothing stored, round trip) · 2: Show/Hide store the choice; launch, at login too, goes through `BarChoice.showAtLaunch` (read in code) · 3: live under the lock, hidden gave no window and no screencapture in 5 s plus the log line, shown gave the bar; choice set with `defaults write`, same key as the menu · 4: `./build.sh` ok · commit 1ceb62b
- Released: v0.2.0

### B-011 Let users switch back to Essentials after enabling Taprow Touch  `P2`
- Added: 2026-12-20 · source: app review, session 261220-fresh-elk
- Done: 2026-12-20 · 1: setup renders the two-option choice with the System Settings sentence, light and dark (9-choice-full-essentials, 8-choice-full); menu radio items shown only with access, read in code · 2-4: `./test.sh` "touch mode" passes (routing, relaunch via fresh UserDefaults suite, back to every button without a new grant) · 5: `./build.sh` ok · commit 3237bb5
- Notes: switching modes while a touch is held down sends no "up" to the helper; harmless via the menu, worth a look if a shortcut is ever added.
- Released: v0.2.0

### B-005 Publish the source to the public-repo standard  `P1`
- Added: 2026-12-20 · source: Steff
- Done: 2026-12-20 · scan of tree and history clean; `gh repo view` says PUBLIC, MIT, issues off; README notice, badges and the private-functions section are live and the badges resolve; an anonymous clone builds with `SIGN_WITH=- ./build.sh`; the release zip downloads without login and matches the notarized build; name check recorded in 9d4079b · https://github.com/CoachSteff/taprow
- Released: v0.1.0

### B-001 Show the real Touch Bar on screen and make it clickable  `P1`
- Added: 2026-12-20 · source: Steff
- Done: 2026-12-20 · the bar shows live, its buttons follow the app in front, and brightness, volume, mute and Siri work without access to control the Mac.
- Released: v0.1.0

### B-002 Make every button on the bar work, through a separate touch helper  `P1`
- Added: 2026-12-20 · source: Steff
- Done: 2026-12-20 · esc, emoji, typing suggestions and the Control Strip react to clicks on two Macs; the helper refuses to run unless Taprow started it.
- Released: v0.1.0

### B-004 Build a signed, notarized app that opens on any Mac  `P1`
- Added: 2026-12-20 · source: Steff
- Done: 2026-12-20 · `./release.sh` makes the zip; macOS reports "Notarized Developer ID" and the app works on a Mac that never built it.
- Released: v0.1.0

### B-006 Settle the public name  `P1`
- Added: 2026-12-20 · source: Steff
- Done: 2026-12-20 · Taprow.
- Released: v0.1.0

## Dropped
