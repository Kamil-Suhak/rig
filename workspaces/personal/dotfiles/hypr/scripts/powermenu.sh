#!/usr/bin/env bash
set -euo pipefail

spec_file="$(mktemp /tmp/qs-power-XXXXXX.json)"
trap 'rm -f "$spec_file"' EXIT

cat > "$spec_file" <<'EOF'
{
  "prompt": "Power",
  "preset": "row",
  "items": [
    { "label": "Lock",     "info": "Lock",     "glyph": "󰌾", "accent": "#f59e6b" },
    { "label": "Suspend",  "info": "Suspend",  "glyph": "󰤄", "accent": "#e5c07b" },
    { "label": "Logout",   "info": "Logout",   "glyph": "󰍃", "accent": "#d48ec2" },
    { "label": "Reboot",   "info": "Reboot",   "glyph": "󰜉", "accent": "#ffcb77" },
    { "label": "Shutdown", "info": "Shutdown", "glyph": "󰐥", "accent": "#f7768e" }
  ]
}
EOF

raw=$("$HOME/code/projects/rig/configs/bin/qs-dmenu" --spec-json "$spec_file") || exit 0
choice=$(printf '%s' "$raw" | sed -n 's/.*"info"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')

case "$choice" in
  Lock)     qs ipc call lock lock ;;
  Suspend)  systemctl suspend ;;
  Logout)   hyprshutdown -t 'Logging out...' ;;
  Reboot)   hyprshutdown -t 'Restarting...' --post-cmd 'systemctl reboot' ;;
  Shutdown) hyprshutdown -t 'Shutting down...' --post-cmd 'systemctl poweroff' ;;
esac
