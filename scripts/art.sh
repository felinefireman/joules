#!/bin/zsh
# Regenerates docs/banner.png, docs/icon.png and Resources/AppIcon.icns from scripts/art.swift.
set -e
cd ${0:A:h}/..
swift scripts/art.swift
iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns
echo "wrote Resources/AppIcon.icns"
