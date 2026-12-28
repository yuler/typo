#!/usr/bin/env bash
# Generate the "Typo Dev" app icon (amber background + DEV banner) from the prod AppIcon.
# Output is committed so Mac builds don't need ImageMagick; rerun after changing the prod icon.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib/ui.sh
source "${ROOT_DIR}/scripts/lib/ui.sh"

ASSETS="${ROOT_DIR}/macos/Typo/Resources/Assets.xcassets"
SRC="${ASSETS}/AppIcon.appiconset"
DST="${ASSETS}/AppIconDev.appiconset"
AMBER="#FFC233"

command -v magick >/dev/null 2>&1 || { ui_err "missing dependency: magick (ImageMagick 7)"; exit 1; }

# First bold sans font ImageMagick knows on this machine (override with DEV_ICON_FONT).
font="${DEV_ICON_FONT:-}"
if [[ -z "$font" ]]; then
  fonts="$(magick -list font | awk '/Font:/ { print $2 }')"
  for candidate in Adwaita-Sans-Bold DejaVu-Sans-Bold Helvetica-Bold Arial-Bold; do
    if grep -qx "$candidate" <<<"$fonts"; then
      font="$candidate"
      break
    fi
  done
fi
[[ -n "$font" ]] || { ui_err "no bold sans font found; set DEV_ICON_FONT"; exit 1; }

ui_header "Generate AppIconDev from AppIcon"
mkdir -p "$DST"
master="$(mktemp -t typo-dev-icon.XXXXXX).png"
trap 'rm -f "$master"' EXIT

# Flood the outer white background with amber (inner white ring stays), then add a DEV banner.
magick "${SRC}/icon_1024.png" \
  -fuzz 12% -fill "$AMBER" -draw 'color 0,0 floodfill' \
  -fill '#1A1A1A' -draw 'rectangle 0,844 1024,1024' \
  -fill "$AMBER" -font "$font" -pointsize 150 -gravity south -annotate +0+10 'DEV' \
  "$master"

for size in 16 32 64 128 256 512 1024; do
  magick "$master" -resize "${size}x${size}" -strip "${DST}/icon_${size}.png"
done
cp "${SRC}/Contents.json" "${DST}/Contents.json"

ui_ok "Wrote ${DST#"${ROOT_DIR}"/}"
