---
title: Backlog — icebar
project: icebar
next_id: 7
last_groomed: 2026-12-20
---

## Doing
### B-002 Make every button on the bar work, through a separate touch helper  `P1`
- Added: 2026-12-20 · source: Steff
- Done when:
  1. With the access given to "icebar touch" only, esc, emoji, typing suggestions and the Control Strip react to clicks.
  2. icebar itself is not in the System & App Protection Override list.
  3. The helper refuses to run when icebar did not start it, and ends when icebar ends.

### B-001 Show the real Touch Bar on screen and make it clickable  `P1`
- Added: 2026-12-20 · source: Steff
- Done when:
  1. With Screen Recording allowed, the strip shows the live Touch Bar.
  2. Brightness, volume, mute and Siri work from the strip, without permission to control the Mac (other buttons are view-only: macOS would require full access).
  3. The buttons change with the app in front.
  4. Quitting switches the engine off.

## Ready
### B-003 Guide new users through setup in one window  `P1`
- Added: 2026-12-20 · source: Steff
- Done when:
  1. On first launch one window asks for Screen Recording, says why, and shows the live bar as soon as it is allowed.
  2. Full access is a separate, optional choice that says honestly what it opens; without it brightness, volume, mute and Siri work.
  3. Before the macOS warning appears, the window shows which name must be on it ("icebar touch") and gives a way to add the helper without pasting a path.
  4. Each step ticks itself off when macOS reports the permission; the last step is a tap that visibly works.
  5. The window can be opened again from the menu, and someone who has never seen the app completes it without help.
- Notes: after B-002 is proven with a real tap. Reference: how Raycast does it.

### B-004 Build a signed, notarized app that opens on any Mac  `P1`
- Added: 2026-12-20 · source: Steff
- Done when:
  1. App and helper are signed with a Developer ID Application certificate, hardened runtime and secure timestamp.
  2. Apple notarizes the build, the ticket is stapled, and `spctl --assess` accepts it.
  3. A downloaded copy opens on a Mac that never built it, and the helper starts there.
- Notes: this Mac has no Developer ID certificate yet (20 Dec 2026). Changing certificate or bundle name means granting the permissions again. Example: `biep/scripts/share-app.sh`.

### B-005 Publish the source to the public-repo standard  `P1`
- Added: 2026-12-20 · source: Steff
- Done when:
  1. The `go-public` skill is followed: scan, MIT licence, brand reserved, README notice and badges, issues off, release, then public.
  2. The README says plainly that the app uses private Apple functions, what full access means, and which macOS versions were tested.
  3. Someone without an Apple certificate can build it and see the bar; touches stay off in such a build, because the helper cannot verify who started it. Today such a build shows no bar at all.

### B-006 Settle the public name  `P1`
- Added: 2026-12-20 · source: session, name search
- Done when: Steff has chosen the name, and app name, helper name, bundle identifiers and repository use it.
- Notes: before B-003 and B-004, because the name is on the macOS warning and the permissions hang on the identifier. "Ice Bar" is already a feature of Ice, an open source Mac menu bar app, so "icebar" is easily confused with it.

## Open

## Blocked

## Done

## Dropped
