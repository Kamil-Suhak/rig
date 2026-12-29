#!/usr/bin/env bash
set -euo pipefail

dir="$HOME/Pictures/Screenshots"
mkdir -p "$dir"
file="$dir/screenshot-$(date +%Y%m%d-%H%M%S).png"

geom="$(slurp)" || exit 0
grim -g "$geom" "$file"

# Record the file path directly in clipse history (avoids wl-copy race), then copy the image
clipse -a "$file"
wl-copy < "$file"
