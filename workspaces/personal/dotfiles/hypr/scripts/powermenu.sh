#!/usr/bin/env bash
set -euo pipefail

choice=$(printf "Lock\nSuspend\nLogout\nReboot\nShutdown" | \
  "$HOME/code/projects/rig/configs/bin/qs-dmenu" --preset compact -p "Power") || exit 0

case "$choice" in
  Lock)     qs ipc call lock lock ;;
  Suspend)  systemctl suspend ;;
  Logout)   hyprctl dispatch exit ;;
  Reboot)   systemctl reboot ;;
  Shutdown) systemctl poweroff ;;
esac
