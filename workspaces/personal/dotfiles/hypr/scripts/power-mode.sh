#!/usr/bin/env bash
set -euo pipefail

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
STATE_FILE="${RUNTIME_DIR}/power-state"
LOCK_FILE="${RUNTIME_DIR}/power-mode.lock"
SERVER_FLAG="${RUNTIME_DIR}/server-mode"
INHIBIT_UNIT="rig-server-inhibit.service"
HANGAR_UNIT="rig-hangar.service"
HANGAR_DIR="/home/kamils/code/projects/hangar"
HANGAR_ENTRY="${HANGAR_DIR}/dist/server.mjs"

is_on_ac() {
  local f
  for f in /sys/class/power_supply/A*/online; do
    if [[ -r "$f" ]] && [[ "$(cat "$f")" == "1" ]]; then
      return 0
    fi
  done
  return 1
}

battery_info() {
  local bat cap status
  for bat in /sys/class/power_supply/BAT*; do
    [[ -r "$bat/capacity" && -r "$bat/status" ]] || continue
    cap="$(cat "$bat/capacity" 2>/dev/null || echo 100)"
    status="$(cat "$bat/status" 2>/dev/null || echo Unknown)"
    printf '%s %s\n' "$cap" "$status"
    return 0
  done
  printf '100 Unknown\n'
}

wifi_powersave_off() {
  command -v iw >/dev/null 2>&1 || return 0
  local iface state
  iface="$(iw dev 2>/dev/null | awk '$1=="Interface"{print $2; exit}' || true)"
  [[ -n "$iface" ]] || return 0
  state="$(iw dev "$iface" get power_save 2>/dev/null | awk '/Power save:/{print $3; exit}' || true)"
  [[ "$state" == "on" ]] || return 0
  if iw dev "$iface" set power_save off >/dev/null 2>&1 || sudo -n iw dev "$iface" set power_save off >/dev/null 2>&1; then
    echo "[watchdog] Disabled Wi-Fi power_save on ${iface}"
  else
    echo "[watchdog] Failed to disable Wi-Fi power_save on ${iface} (needs sudo)"
  fi
}

start_inhibit() {
  if systemctl --user is-active --quiet "$INHIBIT_UNIT" 2>/dev/null; then
    return 0
  fi
  systemd-run --user --unit="$INHIBIT_UNIT" \
    --description="Rig Server Mode Sleep Inhibitor" \
    systemd-inhibit --what=sleep:handle-lid-switch \
      --who="server-mode" --why="Server/AFK mode" --mode=block \
      sleep infinity >/dev/null 2>&1 || true
}

stop_inhibit() {
  systemctl --user stop "$INHIBIT_UNIT" >/dev/null 2>&1 || true
  systemctl --user reset-failed "$INHIBIT_UNIT" >/dev/null 2>&1 || true
}

start_hangar() {
  [[ -f "$HANGAR_ENTRY" ]] || return 0
  if systemctl --user is-active --quiet "$HANGAR_UNIT" 2>/dev/null; then
    return 0
  fi
  systemctl --user reset-failed "$HANGAR_UNIT" >/dev/null 2>&1 || true
  systemd-run --user --unit="$HANGAR_UNIT" \
    --description="Rig Hangar" \
    --property="WorkingDirectory=${HANGAR_DIR}" \
    --property=Restart=always \
    --property=RestartSec=5 \
    --property=StartLimitIntervalSec=300 \
    --property=StartLimitBurst=10 \
    --property=Environment=HOST=0.0.0.0 \
    --property=Environment=PORT=7070 \
    node "$HANGAR_ENTRY" >/dev/null 2>&1 || true
}

stop_hangar() {
  systemctl --user stop "$HANGAR_UNIT" >/dev/null 2>&1 || true
  systemctl --user reset-failed "$HANGAR_UNIT" >/dev/null 2>&1 || true
}

read_state() {
  MODE="auto"
  MANUAL_TARGET="low"
  if [[ -f "$STATE_FILE" ]]; then
    # shellcheck disable=SC1090
    source "$STATE_FILE" 2>/dev/null || true
  fi
}

write_state() {
  local mode="$1"
  local target="${2:-low}"
  mkdir -p "$RUNTIME_DIR"
  local tmp="${STATE_FILE}.tmp.$$"
  printf 'MODE=%q\nMANUAL_TARGET=%q\n' "$mode" "$target" > "$tmp"
  mv -f "$tmp" "$STATE_FILE"
}

reconcile_unlocked() {
  read_state
  local cap status
  read -r cap status < <(battery_info)

  # Critical battery failsafe (< 15% discharging drops server mode and suspends)
  if [[ "$MODE" == "server" && "$status" == "Discharging" && "$cap" -lt 15 ]]; then
    write_state "auto" "low"
    rm -f "$SERVER_FLAG"
    stop_inhibit
    stop_hangar
    powerprofilesctl set power-saver >/dev/null 2>&1 || true
    notify-send -u critical "Server Mode" "Battery at ${cap}% — dropping server mode and suspending." 2>/dev/null || true
    systemctl suspend >/dev/null 2>&1 || true
    return 0
  fi

  case "$MODE" in
    auto)
      rm -f "$SERVER_FLAG"
      stop_inhibit
      stop_hangar
      if is_on_ac; then
        powerprofilesctl set balanced >/dev/null 2>&1 || true
      else
        powerprofilesctl set power-saver >/dev/null 2>&1 || true
      fi
      ;;
    manual)
      rm -f "$SERVER_FLAG"
      stop_inhibit
      stop_hangar
      if [[ "$MANUAL_TARGET" == "high" ]]; then
        powerprofilesctl set performance >/dev/null 2>&1 || powerprofilesctl set balanced >/dev/null 2>&1 || true
      else
        powerprofilesctl set power-saver >/dev/null 2>&1 || true
      fi
      ;;
    server)
      touch "$SERVER_FLAG"
      powerprofilesctl set power-saver >/dev/null 2>&1 || true
      start_inhibit
      wifi_powersave_off
      start_hangar
      ;;
  esac
}

reconcile() {
  mkdir -p "$RUNTIME_DIR"
  (
    flock -x 9
    reconcile_unlocked
  ) 9>"$LOCK_FILE"
}

set_mode() {
  local req="$1"
  mkdir -p "$RUNTIME_DIR"
  (
    flock -x 9
    read_state
    local prev_mode="$MODE"
    case "$req" in
      auto)   write_state "auto" "low" ;;
      low)    write_state "manual" "low" ;;
      high)   write_state "manual" "high" ;;
      server) write_state "server" "low" ;;
      *)      echo "Usage: power-mode.sh [status|reconcile|watchdog|set <auto|low|high|server>]" >&2; exit 2 ;;
    esac
    reconcile_unlocked
    if [[ "$req" == "server" && "$prev_mode" != "server" && -f "$SERVER_FLAG" ]]; then
      (sleep 1 && hyprctl dispatch 'hl.dsp.dpms({action = "off"})') >/dev/null 2>&1 9>&- &
    fi
  ) 9>"$LOCK_FILE"
}

cmd_watchdog() {
  [[ -f "$SERVER_FLAG" ]] || return 0
  reconcile
  [[ -f "$SERVER_FLAG" ]] || return 0
  if systemctl --user is-active --quiet "$HANGAR_UNIT" 2>/dev/null; then
    if ! curl -sf --max-time 3 http://127.0.0.1:7070/api/health >/dev/null 2>&1; then
      echo "[watchdog] ${HANGAR_UNIT} health check failed — restarting"
      systemctl --user restart "$HANGAR_UNIT" >/dev/null 2>&1 || echo "[watchdog] Failed to restart ${HANGAR_UNIT}"
    fi
  fi
  if ! systemctl --user is-active --quiet antigravity-cli-daemon.service 2>/dev/null; then
    if command -v agy >/dev/null 2>&1; then
      echo "[watchdog] antigravity-cli-daemon.service inactive — starting"
      agy remote-control start >/dev/null 2>&1 || echo "[watchdog] Failed to start antigravity-cli-daemon.service"
    fi
  fi
  # Self-heal upstream Wi-Fi drops (e.g. CONNECTED_SITE) after 2 consecutive failures
  local wifi_fail_file="${RUNTIME_DIR}/rig-wifi-fail-count"
  if ping -c1 -W2 1.1.1.1 >/dev/null 2>&1; then
    if [[ -f "$wifi_fail_file" ]]; then
      local prev
      prev="$(cat "$wifi_fail_file" 2>/dev/null || echo 0)"
      echo "[watchdog] Wi-Fi recovered after ${prev} failed ping check(s)"
      rm -f "$wifi_fail_file"
    fi
  elif command -v nmcli >/dev/null 2>&1; then
    local fails=0
    [[ -r "$wifi_fail_file" ]] && fails="$(cat "$wifi_fail_file" 2>/dev/null || echo 0)"
    [[ "$fails" =~ ^[0-9]+$ ]] || fails=0
    fails=$((fails + 1))
    if (( fails >= 2 )); then
      rm -f "$wifi_fail_file"
      echo "[watchdog] Ping 1.1.1.1 failed (${fails}/2) — toggling Wi-Fi radio off/on"
      nmcli radio wifi off >/dev/null 2>&1 || echo "[watchdog] Failed: nmcli radio wifi off"
      sleep 3
      nmcli radio wifi on >/dev/null 2>&1 || echo "[watchdog] Failed: nmcli radio wifi on"
    else
      printf '%s\n' "$fails" > "$wifi_fail_file"
      echo "[watchdog] Ping 1.1.1.1 failed (${fails}/2) — will reset Wi-Fi on next failure"
    fi
  fi
}

cmd_status() {
  local compact="${1:-0}"
  read_state
  local ac_label profile text icon cls tooltip
  if is_on_ac; then
    ac_label="AC"
  else
    ac_label="Battery"
  fi

  if [[ "$MODE" == "auto" ]]; then
    icon="󰑐"
    text="󰑐 Auto"
    if is_on_ac; then
      cls="auto"
    else
      cls="low"
    fi
  elif [[ "$MODE" == "manual" && "$MANUAL_TARGET" == "high" ]]; then
    icon="󰗑"
    text="󰗑 High"
    cls="high"
  elif [[ "$MODE" == "manual" ]]; then
    icon="󰌪"
    text="󰌪 Low"
    cls="low"
  else
    icon="󰒍"
    text="󰒍 Server"
    cls="server"
  fi

  profile="$(powerprofilesctl get 2>/dev/null || echo unknown)"
  if [[ "$MODE" == "server" ]]; then
    tooltip="Server · ${profile} (${ac_label}) · sleep blocked"
  elif [[ "$MODE" == "auto" ]]; then
    tooltip="Auto · ${profile} (${ac_label})"
  elif [[ "$MANUAL_TARGET" == "high" ]]; then
    tooltip="High · ${profile} (${ac_label})"
  else
    tooltip="Low · ${profile} (${ac_label})"
  fi

  if [[ "$compact" == "1" ]]; then
    local cap bat_status bat_icon bat_time bat_line
    read -r cap bat_status < <(battery_info)
    if [[ "$bat_status" == "Charging" ]]; then
      bat_icon="󰂄"
    elif (( cap <= 15 )); then
      bat_icon="󰁺"
    elif (( cap <= 35 )); then
      bat_icon="󰁼"
    elif (( cap <= 60 )); then
      bat_icon="󰁾"
    elif (( cap <= 85 )); then
      bat_icon="󰂀"
    else
      bat_icon="󰁹"
    fi

    bat_time=""
    if command -v upower >/dev/null 2>&1; then
      local bat_dev
      bat_dev="$(upower -e 2>/dev/null | grep -m1 BAT || true)"
      if [[ -n "$bat_dev" ]]; then
        bat_time="$(upower -i "$bat_dev" 2>/dev/null | awk -F: '/time to (empty|full)/ { gsub(/^[ \t]+/, "", $2); print $2; exit }' || true)"
      fi
    fi

    bat_line="Battery: ${cap}% (${bat_status}"
    [[ -n "$bat_time" ]] && bat_line+=", ${bat_time} remaining"
    bat_line+=")"

    text="${bat_icon}  ${icon}"
    tooltip="${tooltip}\\n${bat_line}"
    if [[ "$bat_status" == "Discharging" && "$cap" -le 12 ]]; then
      cls="critical"
    fi
  fi

  if [[ "$compact" == "icon" ]]; then
    text="$icon"
  fi

  printf '{"text":"%s","tooltip":"%s","class":"%s"}\n' "$text" "$tooltip" "$cls"
}

case "${1:-status}" in
  status)         cmd_status 0 ;;
  status-icon)    cmd_status icon ;;
  status-compact) cmd_status 1 ;;
  reconcile)      reconcile ;;
  watchdog)       cmd_watchdog ;;
  set)            set_mode "${2:-auto}" ;;
  *)              echo "Usage: power-mode.sh [status|reconcile|watchdog|set <auto|low|high|server>]" >&2; exit 2 ;;
esac
