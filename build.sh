#!/bin/bash
# Builds Taprow.app into ./build. Pass "install" to also copy it to ~/Applications and launch it.
# SIGN_WITH names the kind of certificate; when set, the build stops if there is no good one (see release.sh).
# SIGN_WITH=- builds without a certificate, as happens by itself when there is none.
set -euo pipefail
cd "$(dirname "$0")"

VERSION="$(cat VERSION)"
APP="build/Taprow.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"

swiftc -O -swift-version 5 -target arm64-apple-macos15 -o "$APP/Contents/MacOS/Taprow" Sources/*.swift &
MAIN_BUILD=$!

TOUCH="$APP/Contents/Helpers/Taprow Touch.app"
mkdir -p "$TOUCH/Contents/MacOS"
swiftc -O -swift-version 5 -target arm64-apple-macos15 -o "$TOUCH/Contents/MacOS/Taprow Touch" Helper/main.swift
wait "$MAIN_BUILD"
cat > "$TOUCH/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Taprow Touch</string>
  <key>CFBundleIdentifier</key><string>io.github.coachsteff.taprow.touch</string>
  <key>CFBundleExecutable</key><string>Taprow Touch</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Taprow</string>
  <key>CFBundleIdentifier</key><string>io.github.coachsteff.taprow</string>
  <key>CFBundleExecutable</key><string>Taprow</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Taprow turns auto-hide on for the Dock, so the bar can sit at the bottom edge of the screen.</string>
</dict>
</plist>
PLIST

icon() { # source png, destination folder
  local set="build/AppIcon.iconset" s
  rm -rf "$set" && mkdir -p "$set" "$2"
  for s in 16 32 128 256 512; do
    sips -z $s $s "$1" --out "$set/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) "$1" --out "$set/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$set" -o "$2/AppIcon.icns"
  rm -rf "$set"
}
icon Resources/icon-1024.png "$APP/Contents/Resources"
icon Resources/icon-touch-1024.png "$TOUCH/Contents/Resources"

# A real identity keeps the privacy permissions across rebuilds; ad hoc signing loses them.
# Only use a certificate Apple confirms is good: macOS treats an app signed with a revoked one as malware.
IDENTITY="-"
KIND="${SIGN_WITH:-Apple Development}"
CERT="$(mktemp)"
trap 'rm -f "$CERT"' EXIT
for hash in $(security find-identity -v -p codesigning | awk -v kind="\"$KIND:" 'index($0, kind){print $2}'); do
  security find-certificate -a -Z -p -c "$KIND" | awk -v h="$hash" '/^SHA-1 hash:/{on=($3==h)} on && /BEGIN CERT/{p=1} p{print} /END CERT/{p=0}' > "$CERT"
  if security verify-cert -c "$CERT" -p codeSign -R ocsp -R require >/dev/null 2>&1; then IDENTITY="$hash"; break; fi
done
STAMP="--timestamp=none"
if [[ -n "${SIGN_WITH:-}" && "$SIGN_WITH" != "-" ]]; then
  [[ "$IDENTITY" != "-" ]] || { echo "No \"$KIND\" certificate that Apple confirms is good."; exit 1; }
  STAMP="--timestamp" # Apple only notarizes signatures with a time from its own server
elif [[ "$IDENTITY" == "-" ]]; then
  echo "No certificate confirmed by Apple, signing ad hoc: only the essentials will work, and permissions must be granted again after each build"
fi
# The hardened runtime keeps other software from loading code into either program.
codesign --force --options runtime "$STAMP" --sign "$IDENTITY" "$TOUCH"
# The app may send Apple events to System Events, which the hardened runtime allows only when it says so.
codesign --force --options runtime --entitlements Resources/Taprow.entitlements "$STAMP" --sign "$IDENTITY" "$APP"
codesign --verify --strict --deep "$APP"
echo "Built $APP"

if [[ "${1:-}" == "install" ]]; then
  mkdir -p ~/Applications
  if pkill -x Taprow; then while pgrep -x Taprow >/dev/null; do sleep 0.1; done; fi
  rm -rf ~/Applications/Taprow.app
  cp -R "$APP" ~/Applications/
  open ~/Applications/Taprow.app
  echo "Installed to ~/Applications and launched"
fi
