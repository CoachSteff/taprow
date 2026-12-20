---
title: Backlog — Taprow
project: taprow
next_id: 10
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
- Progress: 2026-12-20, built. Clicks land on the right button with four and with five buttons in the Control Strip.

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
