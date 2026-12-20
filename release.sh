#!/bin/bash
# Makes the download: build/Taprow-<version>.zip, signed with a Developer ID and notarized by Apple,
# so it opens on other Macs without a warning. It publishes nothing.
# Needs once: a "Developer ID Application" certificate (Xcode > Settings > Accounts > Manage
# Certificates) and a notary login stored in the Keychain:
#   xcrun notarytool store-credentials taprow-notary
set -euo pipefail
cd "$(dirname "$0")"
PROFILE="${NOTARY_PROFILE:-taprow-notary}"
APP="build/Taprow.app"
ZIP="build/Taprow-$(cat VERSION).zip"

security find-identity -v -p codesigning | grep -q '"Developer ID Application:' \
  || { echo "No Developer ID Application certificate in the Keychain."; exit 1; }
xcrun notarytool history --keychain-profile "$PROFILE" >/dev/null \
  || { echo "The notary login \"$PROFILE\" does not work."; exit 1; }

rm -f "$ZIP"
SIGN_WITH="Developer ID Application" ./build.sh

UPLOAD="$(mktemp -d)"
trap 'rm -rf "$UPLOAD"' EXIT
ditto -c -k --keepParent "$APP" "$UPLOAD/Taprow.zip"
xcrun notarytool submit "$UPLOAD/Taprow.zip" --keychain-profile "$PROFILE" --wait
xcrun stapler staple "$APP"

# Check what people will actually get: the app as it comes out of the zip.
ditto -c -k --keepParent "$APP" "$UPLOAD/final.zip"
ditto -x -k "$UPLOAD/final.zip" "$UPLOAD/out"
codesign --verify --strict --deep "$UPLOAD/out/Taprow.app"
xcrun stapler validate "$UPLOAD/out/Taprow.app"
spctl -a -vv "$UPLOAD/out/Taprow.app"
mv "$UPLOAD/final.zip" "$ZIP"
echo "Ready: $ZIP"
