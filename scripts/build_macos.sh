#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bundle="dist/听桥.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
cp app/macos/Info.plist "$bundle/Contents/"
swiftc -O -target "$(uname -m)-apple-macosx14.0" app/macos/*.swift -o "$bundle/Contents/MacOS/TingQiao"

icons=$(mktemp -d)
trap 'rm -rf "$icons"' EXIT
mkdir "$icons/TingQiao.iconset"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" app/static/logo.png --out "$icons/TingQiao.iconset/icon_${size}x${size}.png" >/dev/null
    sips -z "$((size*2))" "$((size*2))" app/static/logo.png --out "$icons/TingQiao.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$icons/TingQiao.iconset" -o "$bundle/Contents/Resources/TingQiao.icns"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
