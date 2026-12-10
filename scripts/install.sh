#!/bin/zsh
# Gets the photos, builds the app and puts it in ~/Applications, replacing only an earlier Soft Gaze.
set -e
cd "${0:h}/.."
scripts/get-photos.sh
scripts/build.sh
# Ends a running Soft Gaze first, or the old one would go on running.
pkill -f "/Soft Gaze.app/Contents/MacOS/SoftGaze" || true
mkdir -p ~/Applications
rm -rf ~/Applications/"Soft Gaze.app"
# Moved, not copied, so Spotlight finds only one.
mv "build/Soft Gaze.app" ~/Applications/
echo "installed ~/Applications/Soft Gaze.app"
