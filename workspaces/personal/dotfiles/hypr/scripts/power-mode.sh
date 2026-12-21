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
  local skip_iw="${1:-0}"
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
      [[ "$skip_iw" == "1" ]] || wifi_powersave_off
      start_hangar
      ;;
  esac
}

reconcile() {
  local skip_iw="${1:-0}"
  mkdir -p "$RUNTIME_DIR"
  (
    flock -x 9
    reconcile_unlocked "$skip_iw"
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

default_gateway() {
  ip route show default 2>/dev/null | awk '/^default/ {print $3; exit}' || true
}

wifi_iface() {
  iw dev 2>/dev/null | awk '$1=="Interface"{print $2; exit}' || true
}

ping_host() {
  ping -c1 -W2 "$1" >/dev/null 2>&1
}

gateway_ok() {
  local gw
  gw="$(default_gateway)"
  [[ -n "$gw" ]] && ping_host "$gw"
}

record_incident() {
  local reason="$1"
  local log_file="${HOME}/.local/state/rig/watchdog-incidents.log"
  mkdir -p "${HOME}/.local/state/rig"
  {
    echo "=== $(date --iso-8601=seconds) | ${reason} ==="
    ip -br addr 2>/dev/null || true
    iw dev wlan0 link 2>/dev/null | head -n 6 || true
    tailscale status --peers=false 2>/dev/null | head -n 3 || true
    systemctl --user show -p MainPID,ActiveState,SubState,ActiveEnterTimestamp antigravity-cli-daemon.service 2>/dev/null | tr '\n' ' ' || true
    echo ""
  } >> "$log_file" 2>/dev/null || true
}

check_services() {
  if systemctl --user is-active --quiet "$HANGAR_UNIT" 2>/dev/null; then
    if ! curl -sf --max-time 3 http://127.0.0.1:7070/api/health >/dev/null 2>&1; then
      echo "[watchdog] ${HANGAR_UNIT} health check failed — restarting"
      record_incident "${HANGAR_UNIT} health check failed"
      systemctl --user restart "$HANGAR_UNIT" >/dev/null 2>&1 || echo "[watchdog] Failed to restart ${HANGAR_UNIT}"
    fi
  fi
  if ! systemctl --user is-active --quiet antigravity-cli-daemon.service 2>/dev/null; then
    if command -v agy >/dev/null 2>&1; then
      echo "[watchdog] antigravity-cli-daemon.service inactive — starting"
      record_incident "antigravity-cli-daemon.service inactive"
      agy remote-control start >/dev/null 2>&1 || echo "[watchdog] Failed to start antigravity-cli-daemon.service"
    fi
  elif command -v agy >/dev/null 2>&1; then
    local rc=0 out=""
    out="$(timeout 10 agy remote-control status 2>&1)" || rc=$?
    if (( rc == 124 )); then
      echo "[watchdog] agy remote-control status timed out (10s) — daemon hung; logging & restarting"
      record_incident "agy remote-control status hung (timeout 10s)"
      systemctl --user restart antigravity-cli-daemon.service >/dev/null 2>&1 || echo "[watchdog] Failed to restart antigravity-cli-daemon.service"
    elif (( rc != 0 )); then
      echo "[watchdog] agy remote-control status failed (rc=${rc}): ${out}"
      record_incident "agy remote-control status failed rc=${rc}"
    fi
  fi
}

cmd_watchdog() {
  [[ -f "$SERVER_FLAG" ]] || return 0
  reconcile 1
  [[ -f "$SERVER_FLAG" ]] || return 0

  local state_file="${RUNTIME_DIR}/rig-wifi-state"
  local now gw iface
  now="$(date +%s)"
  gw="$(default_gateway)"

  local RESETS=0 DOWN_SINCE=0 NEXT_TRY=0 LAST_STATUS="ok"
  if [[ -f "$state_file" ]]; then
    # shellcheck disable=SC1090
    source "$state_file" 2>/dev/null || true
  fi

  save_net_state() {
    local tmp="${state_file}.tmp.$$"
    printf 'RESETS=%q\nDOWN_SINCE=%q\nNEXT_TRY=%q\nLAST_STATUS=%q\n' \
      "$RESETS" "$DOWN_SINCE" "$NEXT_TRY" "$LAST_STATUS" > "$tmp"
    mv -f "$tmp" "$state_file"
  }

  # 1. Check local gateway first (distinguishes dead Wi-Fi/router from ISP outage)
  if [[ -n "$gw" ]] && ping_host "$gw"; then
    if ! ping_host 1.1.1.1; then
      if [[ "$LAST_STATUS" != "isp_down" ]]; then
        echo "[watchdog] LAN OK (gw=${gw}), upstream ISP unreachable — not toggling Wi-Fi"
      fi
      LAST_STATUS="isp_down"
      [[ "$DOWN_SINCE" -eq 0 ]] && DOWN_SINCE="$now"
      save_net_state
      return 0
    fi
    if ! getent hosts google.com >/dev/null 2>&1; then
      if [[ "$LAST_STATUS" != "dns_down" ]]; then
        echo "[watchdog] LAN + 1.1.1.1 OK, DNS lookup failed — not toggling Wi-Fi"
      fi
      LAST_STATUS="dns_down"
      [[ "$DOWN_SINCE" -eq 0 ]] && DOWN_SINCE="$now"
      save_net_state
      return 0
    fi

    # Everything healthy
    if [[ "$LAST_STATUS" != "ok" || "$RESETS" -gt 0 ]]; then
      local mins=0
      [[ "$DOWN_SINCE" -gt 0 ]] && mins=$(( (now - DOWN_SINCE) / 60 ))
      echo "[watchdog] Network recovered (was ${LAST_STATUS}, ~${mins}m down, ${RESETS} reset(s))"
      rm -f "$state_file"
    fi
    check_services
    return 0
  fi

  # 2. Gateway unreachable (driver wedged, Wi-Fi dropped, or router unplugged)
  if [[ "$NEXT_TRY" -gt "$now" ]]; then
    return 0
  fi

  [[ "$DOWN_SINCE" -eq 0 ]] && DOWN_SINCE="$now"
  LAST_STATUS="lan_down"

  # Confirm it isn't a single dropped packet
  sleep 5
  if gateway_ok; then
    echo "[watchdog] Gateway transient blip cleared after 5s retry"
    rm -f "$state_file"
    check_services
    return 0
  fi

  if ! command -v nmcli >/dev/null 2>&1; then
    echo "[watchdog] Gateway unreachable and nmcli not found"
    NEXT_TRY=$((now + 600))
    save_net_state
    return 0
  fi

  iface="$(wifi_iface)"

  # Step 1: Soft disconnect/reconnect
  if [[ -n "$iface" ]]; then
    echo "[watchdog] Gateway unreachable — soft reconnect on ${iface}"
    record_incident "gateway unreachable (soft reconnect)"
    nmcli device disconnect "$iface" >/dev/null 2>&1 || echo "[watchdog] Failed: nmcli device disconnect ${iface}"
    sleep 2
    nmcli device connect "$iface" >/dev/null 2>&1 || echo "[watchdog] Failed: nmcli device connect ${iface}"
    sleep 10
    wifi_powersave_off
    if gateway_ok; then
      echo "[watchdog] Wi-Fi recovered via soft reconnect on ${iface}"
      rm -f "$state_file"
      check_services
      return 0
    fi
  fi

  # Step 2: Hard radio toggle
  echo "[watchdog] Soft reconnect failed — toggling Wi-Fi radio off/on"
  nmcli radio wifi off >/dev/null 2>&1 || echo "[watchdog] Failed: nmcli radio wifi off"
  sleep 3
  nmcli radio wifi on >/dev/null 2>&1 || echo "[watchdog] Failed: nmcli radio wifi on"
  sleep 15
  wifi_powersave_off
  if gateway_ok; then
    echo "[watchdog] Wi-Fi recovered via radio toggle"
    rm -f "$state_file"
    check_services
    return 0
  fi

  # Still down — back off to avoid thrashing an unplugged router
  RESETS=$((RESETS + 1))
  local cooldown=3600
  if (( RESETS == 1 )); then
    cooldown=600
  elif (( RESETS == 2 )); then
    cooldown=1800
  fi
  NEXT_TRY=$((now + cooldown))
  echo "[watchdog] Wi-Fi still down after reset #${RESETS} — standby for $((cooldown / 60))m"
  save_net_state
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
