#!/bin/bash
# Builds HandsDown and assembles a runnable .app bundle in dist/.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release

APP="dist/HandsDown.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/HandsDown "$APP/Contents/MacOS/HandsDown"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

# Signing preference: Developer ID (distribution) > Apple Development (a stable
# local identity, so the camera permission survives rebuilds) > ad-hoc. macOS
# keys the camera grant to the signature, and an ad-hoc signature changes on
# every build, which means re-approving the camera each time.
find_identity() {
    security find-identity -v -p codesigning | grep -o "\"$1[^\"]*\"" | head -1 | tr -d '"' || true
}
ENTITLEMENTS="Resources/HandsDown.entitlements"
IDENTITY=$(find_identity "Developer ID Application")
if [ -n "$IDENTITY" ]; then
    codesign --force --options runtime --timestamp --entitlements "$ENTITLEMENTS" --sign "$IDENTITY" "$APP"
    echo "Signed with: $IDENTITY"
else
    IDENTITY=$(find_identity "Apple Development")
    if [ -n "$IDENTITY" ]; then
        codesign --force --options runtime --entitlements "$ENTITLEMENTS" --sign "$IDENTITY" "$APP"
        echo "Signed with: $IDENTITY"
    else
        codesign --force --entitlements "$ENTITLEMENTS" --sign - "$APP"
        echo "Ad-hoc signed (no signing certificate in keychain)"
    fi
fi

echo "Built $APP"
echo "Install: cp -R $APP /Applications/"
