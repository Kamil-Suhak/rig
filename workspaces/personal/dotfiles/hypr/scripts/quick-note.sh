#!/usr/bin/env bash
set -euo pipefail

text=$("$HOME/code/projects/rig/configs/bin/qs-dmenu" --input --preset input -p "Quick note") || exit 0
[ -n "${text// }" ] || exit 0

if out=$("$HOME/code/projects/rig/configs/bin/note" -a "$text" 2>&1); then
  notify-send "Note saved" "$out"
else
  notify-send -u critical "Note failed" "$out"
fi
