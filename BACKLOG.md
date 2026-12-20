---
title: Backlog — Taprow
project: taprow
next_id: 15
last_groomed: 2026-12-20
---

## Doing
### B-005 Publish the source to the public-repo standard  `P1`
- Added: 2026-12-20 · source: Steff
- Done when:
  1. The `go-public` skill is followed: scan, MIT licence, brand reserved, README notice and badges, issues off, release, then public.
  2. The README says plainly that the app uses private Apple functions, what full access means, and which macOS version was tested.
  3. Someone without an Apple certificate can build it and see the bar, with touches off.
  4. The name passed a first trademark and app store check.
- Progress: 2026-12-20, criteria 2 to 4 are met. Waiting for Steff's word to publish.

### B-010 Recover when the Touch Bar picture stops updating  `P1`
- Added: 2026-12-20 · source: app review, session 261220-fresh-elk
- Done when:
  1. `./test.sh` passes with cases for: capture exits non-zero, output file missing, output not a valid image, capture still running after its time limit (it is terminated and counts as a failure), and an unchanged valid frame (counts as no failure and no error).
  2. After three failures in a row the bar shows a non-interactive status saying the picture stopped updating, with a Retry action; while it shows, a click on the bar sends no touch and no Essentials action (tested).
  3. A valid frame after failures, from Retry or the next capture, restores the picture and clicks without quitting (tested).
  4. `./build.sh` succeeds, and a live `--snapshot` run on this Mac logs no capture failure.
- Notes: `TouchBarEngine.grab()` does not check the capture exit status or bound its wait; `BarView` keeps the last image. Make the capture command injectable so tests fake it; the timeout must not block the main thread.
- Promoted: 2026-12-20 · by: 261220-fresh-elk
- Sprint: 261220-witty-channel · worker: 261220-wide-titanium · attempt: 1

### B-011 Let users switch back to Essentials after enabling Taprow Touch  `P2`
- Added: 2026-12-20 · source: app review, session 261220-fresh-elk
- Done when:
  1. With helper access granted, the setup window and the menu offer an explicit choice between Essentials and Taprow Touch; the text says only System Settings can take back the macOS permission. Shown in new `--render-setup` PNGs, light and dark.
  2. With access granted and Essentials chosen, a click goes to Taprow's own Essentials controls and never to the helper (`./test.sh`).
  3. The choice is stored and read back after a relaunch (`./test.sh`, with a throwaway `UserDefaults` suite).
  4. Choosing Taprow Touch again restores forwarding without asking for a new grant (`./test.sh`).
  5. `./build.sh` succeeds.
- Notes: setup says the choice can be changed later, but the already-authorised screen only offers Continue. Put the choice in a small type outside `main.swift` so the tests can reach it.
- Promoted: 2026-12-20 · by: 261220-fresh-elk
- Sprint: 261220-witty-channel · worker: 261220-onyx-topaz · attempt: 1

### B-012 Make Essentials controls usable without a mouse  `P2`
- Added: 2026-12-20 · source: app review, session 261220-fresh-elk
- Done when:
  1. With Taprow Touch off, the bar exposes brightness, volume, mute and Siri to accessibility as buttons with those names and a press action; a script that reads the bar's accessibility tree on this Mac lists all four, and pressing each one through accessibility carries it out (values restored afterwards).
  2. A control this Mac cannot change is exposed as unavailable, with the reason as its help text.
  3. The same four controls can be reached from the keyboard without focusing the bar: a menu bar submenu, reachable with the standard menu bar keyboard focus, carries them out.
  4. The panel stays non-activating: after a mouse `--tap`, the frontmost app is the one that was frontmost before (checked with `osascript`).
  5. `./build.sh` and `./test.sh` succeed.
- Notes: the live bar is drawn as an image and its click targets are not exposed as named controls. A VoiceOver pass by a person is still worth doing after this; it is not a criterion here.
- Promoted: 2026-12-20 · by: 261220-fresh-elk
- Sprint: 261220-witty-channel · worker: 261220-onyx-bloom · attempt: 1

### B-013 Remember whether the Touch Bar is hidden  `P3`
- Added: 2026-12-20 · source: app review, session 261220-fresh-elk
- Done when:
  1. The launch decision is a function outside `main.swift`, tested by `./test.sh`: hidden by choice means no panel and no capture; shown by choice means both; nothing stored yet with Screen Recording granted means shown.
  2. Show and Hide from the menu store the choice; a launch from Open at Login goes through the same decision.
  3. Live on this Mac: hide, quit, relaunch with `open`; no panel appears, no `screencapture` process starts within 5 seconds, and the log says the bar stayed hidden by choice. Then show, quit, relaunch: the bar appears.
  4. `./build.sh` succeeds.
- Notes: launch currently calls `show()` whenever capture is allowed, regardless of the previous choice.
- Promoted: 2026-12-20 · by: 261220-fresh-elk
- Sprint: 261220-witty-channel · worker: 261220-quick-grove · attempt: 1

### B-014 Act only on Essentials buttons the picture proves are there  `P2`
- Added: 2026-12-20 · source: split from B-007 by sprint 261220-witty-channel
- Done when:
  1. `Tests/fixtures/` holds real `screencapture -b` frames (2170 x 60) of: the collapsed strip with four buttons, with five buttons, a reordered strip, the expanded strip, and a bar with only an app's buttons. A README there says how each was made.
  2. `./test.sh` replays each: button centres in the four, five and reordered strips give the right control; every position in the expanded and app-only bars gives none.
  3. No picture yet gives none, and a picture that is neither clearly four nor clearly five buttons gives none (`./test.sh`).
  4. The Control Strip order is passed in rather than read inside `Control.at`, so tests do not depend on this Mac's settings; any change made to capture a fixture is put back.
  5. `./build.sh` succeeds.
- Notes: app review found `Control.at` falls back to right-edge positions without checking that the current frame shows the collapsed strip.
- Sprint: 261220-witty-channel · worker: 261220-polished-cliff · attempt: 1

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

## Open
### B-009 Test on older macOS versions  `P2`
- Added: 2026-12-20 · source: session, README
- Done when:
  1. Taprow ran on macOS 15 and 26, or the README names the oldest version that works.

## Blocked

## Done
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
