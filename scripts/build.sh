#!/bin/zsh
# Builds build/Joules.app (ad-hoc signed).   ./scripts/build.sh install   also copies it to /Applications and opens it.
set -e
cd ${0:A:h}/..
swift build -c release
APP=build/Joules.app
rm -rf $APP
mkdir -p $APP/Contents/MacOS $APP/Contents/Resources
cp .build/release/Joules $APP/Contents/MacOS/Joules
cp Resources/Info.plist $APP/Contents/Info.plist
cp Resources/AppIcon.icns $APP/Contents/Resources/AppIcon.icns
codesign --force --sign - $APP
echo "built $APP"
if [[ $1 == install ]]; then
  pkill -x Joules 2>/dev/null || true
  rm -rf /Applications/Joules.app
  cp -R $APP /Applications/
  open /Applications/Joules.app
  echo "installed /Applications/Joules.app"
fi
