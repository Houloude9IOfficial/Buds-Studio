#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="../Buds Studio.app"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
mkdir -p "$temp/Studio.iconset" "$app/Contents/MacOS" "$app/Contents/Resources"
clang -mmacosx-version-min=14.2 -fobjc-arc -O2 -c Audio/Route.m -o "$temp/Route.o"
swiftc -target "$(uname -m)-apple-macosx14.2" -import-objc-header Audio/Route.h "$temp/Route.o" -O Driver/*.swift App/*.swift -o "$temp/BudsStudio"
swift Assets/Icon.swift "$temp/Studio.iconset"
iconutil -c icns "$temp/Studio.iconset" -o "$app/Contents/Resources/Studio.icns"
cp Info.plist "$app/Contents/"
cp Assets/Buds.png "$app/Contents/Resources/"
cp "$temp/BudsStudio" "$app/Contents/MacOS/"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
