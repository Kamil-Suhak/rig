#!/usr/bin/env bash
set -euo pipefail

spec_file="$(mktemp /tmp/qs-power-XXXXXX.json)"
trap 'rm -f "$spec_file"' EXIT

cat > "$spec_file" <<'EOF'
{
  "prompt": "Power",
  "preset": "row",
  "items": [
    { "label": "Lock",     "info": "Lock",     "glyph": "󰌾", "accent": "#a78bfa" },
    { "label": "Suspend",  "info": "Suspend",  "glyph": "󰤄", "accent": "#7ce8d0" },
    { "label": "Logout",   "info": "Logout",   "glyph": "󰍃", "accent": "#d2a8ff" },
    { "label": "Reboot",   "info": "Reboot",   "glyph": "󰜉", "accent": "#f2c98a" },
    { "label": "Shutdown", "info": "Shutdown", "glyph": "󰐥", "accent": "#ff6ea9" }
  ]
}
EOF

raw=$("$HOME/code/projects/rig/configs/bin/qs-dmenu" --spec-json "$spec_file") || exit 0
choice=$(printf '%s' "$raw" | sed -n 's/.*"info"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')

case "$choice" in
  Lock)     qs ipc call lock lock ;;
  Suspend)  systemctl suspend ;;
  Logout)
    if [ -n "${XDG_SESSION_ID:-}" ]; then
      loginctl terminate-session "$XDG_SESSION_ID"
    else
      hyprctl dispatch 'hl.dsp.exit()'
    fi
    ;;
  Reboot)   systemctl reboot ;;
  Shutdown) systemctl poweroff ;;
esac
