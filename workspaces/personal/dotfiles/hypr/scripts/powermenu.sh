#!/usr/bin/env bash
set -euo pipefail

spec_file="$(mktemp /tmp/qs-power-XXXXXX.json)"
trap 'rm -f "$spec_file"' EXIT

cat > "$spec_file" <<'EOF'
{
  "prompt": "Power",
  "preset": "row",
  "items": [
    { "label": "Lock",     "info": "Lock",     "glyph": "󰌾", "accent": "#33ccff" },
    { "label": "Suspend",  "info": "Suspend",  "glyph": "󰤄", "accent": "#00ff99" },
    { "label": "Logout",   "info": "Logout",   "glyph": "󰍃", "accent": "#bb9af7" },
    { "label": "Reboot",   "info": "Reboot",   "glyph": "󰜉", "accent": "#e5c07b" },
    { "label": "Shutdown", "info": "Shutdown", "glyph": "󰐥", "accent": "#f7768e" }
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
