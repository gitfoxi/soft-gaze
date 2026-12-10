#!/bin/zsh
# Downloads the photo scenes' pictures from Wikimedia Commons into scenes/images.
# All are CC0; see the README for who took them. Photos already there are left alone.
set -e
cd "${0:h}/.."
mkdir -p scenes/images
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

get() {  # name, SHA-1 of the original, address
  local photo="scenes/images/$1.jpg"
  [[ -f $photo ]] && { echo "have $1"; return }
  echo "downloading $1"
  curl --fail --silent --show-error --location --retry 3 \
    --user-agent "soft-gaze-installer/1.0" --output "$work/$1.jpg" "https://upload.wikimedia.org/wikipedia/commons/$3"
  if ! echo "$2  $work/$1.jpg" | shasum --check --status; then
    print -u2 "$1 isn't the photo this project expects, so it wasn't used"
    return 1
  fi
  # No wider than 5120, the widest a Mac display is likely to need, and never enlarged.
  local width="$(sips -g pixelWidth "$work/$1.jpg" | awk '/pixelWidth/ { print $2 }')"
  local -a shrink
  (( width > 5120 )) && shrink=(--resampleWidth 5120)
  sips -s format jpeg -s formatOptions 85 $shrink "$work/$1.jpg" --out "$work/$1-ready.jpg" >/dev/null
  mv "$work/$1-ready.jpg" "$photo"
}

get leaves-ivy 993ef6a9d5f2518961a053e77cfc2152bd178a48 \
  'b/b2/Searching_for_leaves_%28Unsplash%29.jpg'
get leaves-green 49d410fb836be0e9538eb9ec104a96ea156f736a \
  'f/f9/Deep_Wild_Green_%28Unsplash%29.jpg'
get leaves-veined d1d5b7b3899b33a341315e3c5d12b7958b8ee8e7 \
  '3/30/Green_and_white_leaf_pattern_%28Unsplash%29.jpg'
get water-silver 1f86f365af6f3b90aebb743c062e9f074800350b \
  'a/a6/Ripples_on_the_surface_of_the_Jacques-Cartier_River.jpg'
get water-sunset e8d060365055828d1b7d74110e3f261d9da824dd \
  'b/be/Rippled_Water_Lake.jpg'
