# icebar

The MacBook Touch Bar (2016 to 2022), back on screen, on any Apple silicon Mac.

macOS still contains Apple's own Touch Bar engine. icebar switches it on and shows it in a slim black strip above the Dock. It is the original, not a copy, so apps that support the Touch Bar supply their own buttons.

You can click brightness, volume, mute and Siri. The other buttons are view-only, see below.

## Build and install

```bash
./build.sh install
```

This builds the app, puts it in `~/Applications` and opens it. It lives in the menu bar. You need Xcode.

## Permission

**Screen Recording**, to take the picture of the bar. icebar only captures the Touch Bar, never your screen. That is the only permission it needs.

Do **not** add icebar to System & App Protection Override (the former Accessibility list). macOS would require that full access before letting an app press the other buttons on the Touch Bar, and that is far too much for this.

## Good to know

The picture refreshes about once a second, faster while you type, click or switch apps, so moving things look less smooth than on a real Touch Bar.

The engine is private to Apple: a future macOS can remove it, and an app built this way can't go into the Mac App Store. How it works is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
