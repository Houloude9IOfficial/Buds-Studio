#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
swiftc Driver/Controls.swift Driver/Packets.swift Driver/Settings.swift Tests/main.swift -o "$temp/test"
"$temp/test"
swiftc -target "$(uname -m)-apple-macosx14.2" -import-objc-header Audio/Route.h -warnings-as-errors -typecheck Driver/*.swift App/*.swift
swiftc -target "$(uname -m)-apple-macosx14.2" -D ROOM_TEST Driver/Motion.swift App/Spatial.swift Tests/Spatial/main.swift -o "$temp/room"
"$temp/room"
clang -mmacosx-version-min=14.2 -fobjc-arc Tests/RouteTest.m -framework CoreAudio -framework Foundation -o "$temp/route"
"$temp/route"
