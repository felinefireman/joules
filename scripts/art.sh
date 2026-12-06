#!/bin/zsh
# Regenerates the artwork: docs/banner.png (scripts/banner.swift, drawn with the app's own gauge),
# docs/icon.png and Resources/AppIcon.icns (scripts/art.swift).
set -e
cd ${0:A:h}/..
mkdir -p build
swiftc -parse-as-library -O scripts/banner.swift Sources/Joules/Gauge.swift -o build/banner
./build/banner
swift scripts/art.swift
iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns
echo "wrote Resources/AppIcon.icns"
