#!/bin/sh
# Packs the already built DockFixo.app into DockFixo.dmg (run ./build.sh first).
set -e
cd "$(dirname "$0")"
codesign --verify --strict DockFixo.app
if [ -e /Volumes/DockFixo ]; then echo "Ejete o volume DockFixo antes." >&2; exit 1; fi
T=$(mktemp -d)
trap 'hdiutil detach /Volumes/DockFixo >/dev/null 2>&1 || true; rm -rf "$T"' EXIT
mkdir -p "$T/root/.background"
ditto DockFixo.app "$T/root/DockFixo.app"
ln -s /Applications "$T/root/Applications"
swift dmg-background.swift "$T/root/.background/bg.png"
hdiutil create -quiet -volname DockFixo -srcfolder "$T/root" -fs HFS+ -format UDRW "$T/rw.dmg"
hdiutil attach -quiet -noautoopen "$T/rw.dmg"
# Only the window layout depends on Finder automation; the DMG works without it.
osascript <<'A' || echo "Aviso: layout da janela não aplicado (permissão de Automação do Finder)." >&2
with timeout of 45 seconds
tell application "Finder" to tell disk "DockFixo"
  open
  set w to container window
  set current view of w to icon view
  set toolbar visible of w to false
  set statusbar visible of w to false
  set sidebar width of w to 0
  set o to icon view options of w
  set arrangement of o to not arranged
  set icon size of o to 112
  set background picture of o to file ".background:bg.png"
  set position of item "DockFixo.app" to {160, 200}
  set position of item "Applications" to {440, 200}
  update without registering applications
  delay 1
  set bounds of w to {200, 150, 800, 578}
  delay 2
  close
end tell
end timeout
A
sync
hdiutil detach -quiet /Volumes/DockFixo || { sleep 3; hdiutil detach -quiet /Volumes/DockFixo; }
hdiutil convert -quiet -ov "$T/rw.dmg" -format UDZO -o DockFixo.dmg
hdiutil verify -quiet DockFixo.dmg
echo "DockFixo.dmg pronto"
