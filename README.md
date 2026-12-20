<p align="center">
  <img src="Resources/icon-1024.png" alt="" width="128">
</p>

<h1 align="center">Taprow</h1>

<p align="center">
  The MacBook Touch Bar, back on your screen. By Steff Vanhaverbeke, <a href="https://coachsteff.live">CoachSteff.live</a>.
</p>

<p align="center">
  <a href="https://github.com/CoachSteff/taprow/releases"><img alt="Release" src="https://img.shields.io/github/v/release/CoachSteff/taprow?color=00BFFF&label=release"></a>
  <a href="LICENSE"><img alt="Licence: MIT" src="https://img.shields.io/github/license/CoachSteff/taprow?color=659E2E"></a>
  <a href="TRADEMARKS.md"><img alt="Brand: all rights reserved" src="https://img.shields.io/badge/brand-all%20rights%20reserved-393939"></a>
  <img alt="macOS on Apple silicon" src="https://img.shields.io/badge/macOS-Apple%20silicon-393939?logo=apple&logoColor=white">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-AppKit%20%7C%20SwiftUI-F05138?logo=swift&logoColor=white">
  <br>
  <a href="CONTRIBUTING.md"><img alt="Educational example" src="https://img.shields.io/badge/purpose-educational%20example-7E00FF"></a>
  <a href="CONTRIBUTING.md"><img alt="Contributions: not accepted" src="https://img.shields.io/badge/contributions-not%20accepted-A61C38"></a>
</p>

> **An example for educational purposes.** This is a real app, published so others can learn from it. Copy it freely and make it your own; please do not contribute to it. No issues or pull requests, see [CONTRIBUTING.md](CONTRIBUTING.md).

![The Touch Bar as Taprow shows it: esc, emoji and typing suggestions with the Control Strip, and below it the full Control Strip](docs/images/taprow.png)

MacBook Pros had a Touch Bar from 2016 to 2022. macOS still contains Apple's own engine for it. Taprow switches that on and shows the bar across the bottom of your screen: right above the Dock, or at the very edge when the Dock is hidden or on the side. It is the original, not a copy, so apps that support the Touch Bar bring their own buttons.

## Install

1. Download the zip from the [latest release](https://github.com/CoachSteff/taprow/releases/latest) and unzip it.
2. Move Taprow to your Applications folder and open it.
3. Follow the setup window.

Taprow lives in the menu bar. The download is signed and notarized by Apple.

You need a Mac with Apple silicon and macOS 15 or later. Taprow was built and tested on macOS 27.3; older versions are untested.

## What Taprow asks for, and why

Read this before you allow anything. There are two permissions, and the second is optional.

**Screen Recording, for Taprow.** It needs this to take the picture of the bar. Taprow captures only the Touch Bar, never your screen.

**Full access to your Mac, for Taprow Touch (optional).** Without it, brightness, volume, mute and Siri work, and the other buttons are there to look at. To press esc, emoji, typing suggestions and the buttons of your apps, macOS demands *System & App Protection Override*, called *Accessibility* in older versions. **That permission is very broad: a program that has it can control your Mac and reach all your data.** macOS offers nothing narrower for this.

So Taprow never asks for it itself. It goes to a separate small program, Taprow Touch, that

- only passes your touches on to the bar: no files, no network, no keyboard, no screen;
- refuses to run in the signed app unless Taprow itself started it;
- stops when Taprow stops.

Its whole source is one short file, [Helper/main.swift](Helper/main.swift). If you are not comfortable with this, choose *Use the Essentials*. Never add Taprow itself to that list. You can withdraw both permissions at any time in System Settings › Privacy & Security.

Taprow has no account, no tracking and no network connection.

## Good to know

- The picture refreshes about once a second, and faster while you type, click or switch apps. Moving things look less smooth than on a real Touch Bar.
- The bar lies on top of your windows and can cover the bottom edge of a large one.
- Brightness works on built-in displays, and should on Apple displays. Most other monitors don't let a Mac change it.
- **Taprow uses private Apple functions.** A future macOS can remove them, and then Taprow stops working. For the same reason it can't be in the Mac App Store.

## Build it yourself

You need Xcode.

```bash
git clone https://github.com/CoachSteff/taprow.git
```

```bash
cd taprow && ./build.sh install
```

This builds the app, puts it in `~/Applications` and opens it. Without an Apple developer certificate you get the essentials only: Taprow Touch then can't check who started it, so it refuses every touch. How everything works is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

To remove Taprow, quit it from the menu bar, move it to the Trash, and remove Taprow and Taprow Touch from the lists in System Settings.

## Licence

The code is [MIT](LICENSE). The names and icons are not, see [TRADEMARKS.md](TRADEMARKS.md). Taprow is not affiliated with Apple.
