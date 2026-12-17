#!/usr/bin/env bash
set -euo pipefail

MONITORS_CONF="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/monitors.conf"

edp_spec() {
  if [[ -r "$MONITORS_CONF" ]]; then
    local spec
    spec="$(awk '/^[[:space:]]*monitor[[:space:]]*=[[:space:]]*eDP-1[[:space:]]*,/ { sub(/^[[:space:]]*monitor[[:space:]]*=[[:space:]]*/, ""); print; exit }' "$MONITORS_CONF")"
    if [[ -n "$spec" && ! "$spec" =~ ^eDP-1[[:space:]]*,[[:space:]]*disable ]]; then
      printf '%s\n' "$spec"
      return 0
    fi
  fi
  printf 'eDP-1, preferred, auto, auto\n'
}

case "${1:-}" in
  close)
    if [[ "$(hyprctl monitors -j | jq length)" -gt 1 ]]; then
      hyprctl keyword monitor "eDP-1, disable"
    else
      hyprctl dispatch 'hl.dsp.dpms({action = "off"})'
    fi
    ;;
  open)
    hyprctl keyword monitor "$(edp_spec)"
    hyprctl dispatch 'hl.dsp.dpms({action = "on"})'
    ;;
esac
