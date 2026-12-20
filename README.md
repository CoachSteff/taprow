# icebar

The MacBook Touch Bar (2016 to 2022), back on screen, on any Apple silicon Mac.

macOS still contains Apple's own Touch Bar engine. icebar switches it on and shows it in a slim black strip above the Dock. It is the original, not a copy, so apps that support the Touch Bar supply their own buttons.

Brightness, volume, mute and Siri work right away. To make every button work, see the second permission below.

## Build and install

```bash
./build.sh install
```

This builds the app, puts it in `~/Applications` and opens it. It lives in the menu bar. You need Xcode.

## Permissions

**Screen Recording**, for icebar, to take the picture of the bar. icebar only captures the Touch Bar, never your screen.

**System & App Protection Override** (the former Accessibility list), optional, for the helper **icebar touch** only. macOS lets an app press the buttons on the Touch Bar only with this access, which opens your whole Mac and all your data. So it goes to a separate program that does nothing but pass on touches ([Helper/main.swift](Helper/main.swift)), refuses to run unless icebar started it, and stops when icebar stops. Choose *Make Every Button Work…* in the menu to set it up. Never add icebar itself to that list.

## Good to know

The picture refreshes about once a second, faster while you type, click or switch apps, so moving things look less smooth than on a real Touch Bar.

The engine is private to Apple: a future macOS can remove it, and an app built this way can't go into the Mac App Store. How it works is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
