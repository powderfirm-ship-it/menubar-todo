#!/usr/bin/env bash
# Renders assets/icon.svg into Resources/AppIcon.icns. Only needed when the icon changes.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
qlmanage -t -s 1024 -o "$tmp" assets/icon.svg >/dev/null 2>&1
src="$tmp/icon.svg.png"
set_dir="$tmp/AppIcon.iconset"
mkdir -p "$set_dir"
for size in 16 32 128 256 512; do
  sips -z $size $size "$src" --out "$set_dir/icon_${size}x${size}.png" >/dev/null
  sips -z $((size*2)) $((size*2)) "$src" --out "$set_dir/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$set_dir" -o Resources/AppIcon.icns
echo "Wrote Resources/AppIcon.icns"
