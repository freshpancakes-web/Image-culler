#!/bin/bash
# Builds Culler (Release, signed) and installs it in /Applications.
# Run from anywhere: scripts/install.sh
set -euo pipefail
cd "$(dirname "$0")/.."

xcodegen generate
xcodebuild -project Culler.xcodeproj -scheme Culler -configuration Release \
  -derivedDataPath build/DerivedData -allowProvisioningUpdates build | tail -1

APP=build/DerivedData/Build/Products/Release/Culler.app
# The app icon must be in the build (it went missing once from Finder's view).
[ -s "$APP/Contents/Resources/AppIcon.icns" ] || { echo "AppIcon.icns missing from the build"; exit 1; }
[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconName' "$APP/Contents/Info.plist")" = AppIcon ] \
  || { echo "CFBundleIconName is not AppIcon"; exit 1; }
codesign --verify --strict "$APP"

rm -rf /Applications/Culler.app
ditto "$APP" /Applications/Culler.app
# Give the copy a fresh date and re-register it, so Finder and the Dock
# reread the icon instead of showing an old cached one.
touch /Applications/Culler.app
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/Culler.app
echo "Installed /Applications/Culler.app"
