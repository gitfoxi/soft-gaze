#!/bin/zsh
# Draws every scene to an image in build/renders, off screen, to look at.
# Stops with an error if any scene fails to load or comes out blank.
set -e
cd "${0:h}/.."
swift build
mkdir -p build/renders
app="$(swift build --show-bin-path)/SoftGaze"
for file in scenes/*.html; do
  name="${file:t:r}"
  "$app" --render "$name" "build/renders/$name.png"
done
# A second look at drift, two seconds on: it should have barely changed.
"$app" --render drift build/renders/drift-later.png --delay 2
