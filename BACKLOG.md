---
title: Backlog — Taprow
project: taprow
next_id: 9
last_groomed: 2026-12-20
---

## Doing
### B-008 Fill the screen width and sit at the bottom  `P1`
- Added: 2026-12-20 · source: Steff
- Done when:
  1. The bar spans the whole screen width at its original height, with the app's buttons at the left and the Control Strip at the right, and follows a change of screen.
  2. It sits right above a visible Dock, and at the very bottom when the Dock is hidden or on the side.
  3. A hidden Dock slides over the bar and stays usable.
- Progress: 20 Dec 2026, built. The first version scaled the whole bar and was too tall for Steff; now the extra width is empty space in the middle. Not yet seen: a hidden Dock sliding over the bar, and the Mac Studio screen.
- Notes: macOS keeps the Dock at the screen edge, so nothing can go below a visible Dock. With a slider or the full strip open, the bar stays in one piece at the right.

### B-007 Make the buttons right on every Mac, and say why one does nothing  `P1`
- Added: 2026-12-20 · source: Steff, first try on another Mac: only Siri responded
- Done when:
  1. Without the helper, esc, emoji and the other view-only buttons say what they need and offer the setup.
  2. Brightness, volume and mute say so when the display or sound output can't be changed.
  3. Brightness also works on external Apple displays.
  4. Clicks land on the right button when an app has added its own to the Control Strip.
  5. Steff confirms it on the Mac Studio.
- Progress: 20 Dec 2026, built. Cause on the Mac Studio: five narrower buttons instead of four, so clicks landed on the wrong one, and a screen whose brightness the Mac cannot set. Criterion 4 passes on the real pictures of both Macs. Criterion 1 checked in a picture; the messages of 2 and the external display of 3 have not been seen on real hardware. Criterion 5: with the helper on, Steff can use all buttons there.

### B-002 Make every button on the bar work, through a separate touch helper  `P1`
- Added: 2026-12-20 · source: Steff
- Done when:
  1. With the access given to "Taprow Touch" only, esc, emoji, typing suggestions and the Control Strip react to clicks.
  2. Taprow itself is not in the System & App Protection Override list.
  3. The helper refuses to run when Taprow did not start it, and ends when Taprow ends.
- Progress: 20 Dec 2026, with the access on, a tap on the Control Strip arrow expanded it. Steff confirmed esc, emoji and typing suggestions the same day, and all buttons on the Mac Studio with the signed build.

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
  3. Before the macOS warning appears, the window shows which name must be on it ("Taprow Touch") and gives a way to add the helper without pasting a path.
  4. Each step ticks itself off when macOS reports the permission; the last step is a tap that visibly works.
  5. The helper notices new access without the user restarting Taprow. On 20 Dec 2026 the running helper never reported it; a fresh one did at once.
  6. The window can be opened again from the menu, and someone who has never seen the app completes it without help.
- Progress: 20 Dec 2026, built; all screens checked as pictures, light and dark, and fresh copies of both programs report their access. Steff completed it on the Mac Studio, but overlooked the icon to drag and added the helper in System Settings instead. So the drag is untested and not obvious enough. Still to prove: the drag, the steps ticking themselves off, and someone new doing it without help.
- Notes: reference is how Raycast does it.

### B-005 Publish the source to the public-repo standard  `P1`
- Added: 2026-12-20 · source: Steff
- Done when:
  0. The name Taprow passed a trademark and domain check.
  1. The `go-public` skill is followed: scan, MIT licence, brand reserved, README notice and badges, issues off, release, then public.
  2. The README says plainly that the app uses private Apple functions, what full access means, and which macOS versions were tested.
  3. Someone without an Apple certificate can build it and see the bar; touches stay off in such a build, because the helper cannot verify who started it. Today such a build shows no bar at all.
- Progress: 20 Dec 2026, criterion 0 met as a first check, not legal advice. TMview (EU, US and other offices) has no trademark "Taprow"; for "tap row" the first 30 of 132 loose matches were read and none is close. App stores: no such app. A design student's shoe shop concept uses the name. Domains: taprow.app, .dev, .eu, .be, .net and .org are free; taprow.com is taken and for sale by Atom (registered until 23 Dec 2026).

## Open

## Blocked

## Done
### B-004 Build a signed, notarized app that opens on any Mac  `P1`
- Added: 2026-12-20 · source: Steff
- Done: 2026-12-20 · `./release.sh` makes the zip. Apple accepted it, `spctl` reports "Notarized Developer ID", and on the Mac Studio, which never built it, the app and the helper both work.
- Notes: the MacBook Pro M5 has the certificate and the notary login `taprow-notary`. Changing certificate or bundle name means granting the permissions again.

### B-006 Settle the public name  `P1`
- Added: 2026-12-20 · source: session, name search
- Done: 2026-12-20 · Steff chose Taprow; app, helper ("Taprow Touch") and identifiers (`io.github.coachsteff.taprow`, `….taprow.touch`) use it. The old working name, icebar, was easily confused with "Ice Bar" in the app Ice.
- Notes: no same-named app or project found on Homebrew, the Mac App Store or GitHub. Trademark and domain check still to do, under B-005. The repository gets the name when it is created.

## Dropped
