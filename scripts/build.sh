#!/bin/zsh
# Builds build/Joules.app, ad-hoc signed (not notarized).
#   ./scripts/build.sh           for this Mac
#   ./scripts/build.sh install   and copy it to /Applications and open it
#   ./scripts/build.sh dist      universal (Apple Silicon and Intel), zipped as build/Joules.zip
# VERSION=1.8 ./scripts/build.sh dist   stamps that version into the app (the release workflow does this).
set -e
cd ${0:A:h}/..
APP=build/Joules.app
rm -rf $APP
mkdir -p $APP/Contents/MacOS $APP/Contents/Resources

if [[ $1 == dist ]]; then
  bins=()
  for arch in arm64 x86_64; do
    args=(-c release --triple $arch-apple-macosx14.0 --scratch-path .build/$arch)
    swift build $args
    bins+=("$(swift build $args --show-bin-path)/Joules")
  done
  lipo -create $bins -output $APP/Contents/MacOS/Joules
else
  swift build -c release
  cp "$(swift build -c release --show-bin-path)/Joules" $APP/Contents/MacOS/Joules
fi

cp Resources/Info.plist $APP/Contents/Info.plist
cp Resources/AppIcon.icns $APP/Contents/Resources/AppIcon.icns
if [[ -n $VERSION ]]; then
  plutil -replace CFBundleShortVersionString -string $VERSION $APP/Contents/Info.plist
  plutil -replace CFBundleVersion -string $VERSION $APP/Contents/Info.plist
fi
codesign --force --sign - $APP
echo "built $APP ($(lipo -archs $APP/Contents/MacOS/Joules))"

if [[ $1 == dist ]]; then
  rm -f build/Joules.zip
  ditto -c -k --keepParent $APP build/Joules.zip
  echo "zipped build/Joules.zip"
fi

if [[ $1 == install ]]; then
  pkill -x Joules 2>/dev/null || true
  rm -rf /Applications/Joules.app
  cp -R $APP /Applications/
  open /Applications/Joules.app
  echo "installed /Applications/Joules.app"
fi
