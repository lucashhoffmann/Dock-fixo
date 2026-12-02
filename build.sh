#!/bin/sh
# Builds DockFixo.app. Ad-hoc signed: after a rebuild, remove and re-add it under Accessibility.
set -e
cd "$(dirname "$0")"
A=DockFixo.app/Contents
mkdir -p $A/MacOS $A/Resources
cp AppIcon.icns $A/Resources/
cat > $A/Info.plist <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.dockfixo</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleName</key><string>DockFixo</string>
<key>CFBundleExecutable</key><string>DockFixo</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
swiftc -O -target arm64-apple-macosx14.0 main.swift -o $A/MacOS/DockFixo
codesign --force --sign - DockFixo.app
$A/MacOS/DockFixo --selftest
