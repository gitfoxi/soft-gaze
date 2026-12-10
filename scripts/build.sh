#!/bin/zsh
# Builds "build/Soft Gaze.app". The app reads scenes from this repo's scenes folder.
set -e
cd "${0:h}/.."
swift build -c release
app="build/Soft Gaze.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/SoftGaze" "$app/Contents/MacOS/"
cp scripts/Info.plist "$app/Contents/"
plutil -insert SoftGazeScenesDir -string "$PWD/scenes" "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify "$app"
echo "built $PWD/$app"
