#!/bin/bash
# Regenerates Resources/AppIcon.png and Resources/AppIcon.icns from scratch.
# Only needed when the icon design in makeicon.swift changes.
set -euo pipefail
cd "$(dirname "$0")/.."

swift scripts/makeicon.swift Resources/AppIcon.png

WORK=$(mktemp -d)/AppIcon.iconset
mkdir -p "$WORK"
for pair in "16 icon_16x16" "32 icon_16x16@2x" "32 icon_32x32" "64 icon_32x32@2x" \
            "128 icon_128x128" "256 icon_128x128@2x" "256 icon_256x256" \
            "512 icon_256x256@2x" "512 icon_512x512" "1024 icon_512x512@2x"; do
    set -- $pair
    sips -z "$1" "$1" Resources/AppIcon.png --out "$WORK/$2.png" >/dev/null
done

iconutil -c icns "$WORK" -o Resources/AppIcon.icns
rm -rf "$(dirname "$WORK")"
echo "Wrote Resources/AppIcon.png and Resources/AppIcon.icns"
