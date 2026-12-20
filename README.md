# icebar

The MacBook Touch Bar (2016 to 2022), back on screen, on any Apple silicon Mac.

macOS still contains Apple's own Touch Bar engine. icebar switches it on and shows it in a slim black strip above the Dock. It is the original, not a copy, so apps that support the Touch Bar supply their own buttons. Click or drag on the strip where you used to tap.

## Build and install

```bash
./build.sh install
```

This builds the app, puts it in `~/Applications` and opens it. It lives in the menu bar. You need Xcode.

## Permissions

- **Screen Recording**, to receive the picture of the bar. icebar only reads the Touch Bar's own display.
- **Accessibility**, to pass your clicks on to the bar.

macOS may ask you to quit and reopen icebar after you allow the first one.

## Good to know

The engine is private to Apple: a future macOS can remove it, and an app built this way can't go into the Mac App Store. How it works is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
