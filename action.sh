#!/system/bin/sh
# Copyright (C) 2026-2027 Rama-X2
# Licensed under the GNU General Public License, Version 3.0
# Source: https://github.com/Rama-X2/thermal-breaker-miyabi-core
# One-Tap Action Dashboard & Live Mode Switcher (Magisk 28+, KernelSU, APatch)

exec 2>&1

MODDIR=${0%/*}
. "$MODDIR/miyabi_core.sh"

detect_root_manager
load_config

ACTION_CMD="$1"
SWITCH_MSG=""

apply_live_mode() {
  NEW_MODE="$1"
  save_config "$NEW_MODE"
  MODE="$NEW_MODE"
  log_info "--- Live Mode Switch via Action: $NEW_MODE ---"
  apply_full_engine

  # Stop previous guardian if running
  if [ -r "$PID_FILE" ]; then
    read_sysfs "$PID_FILE"
    if [ -n "$REPLY" ] && [ -d "/proc/$REPLY" ]; then
      kill "$REPLY" 2>/dev/null
    fi
  fi

  # Spawn detached daemon with closed stdio so manager console never hangs
  sh "$MODDIR/service.sh" --daemon-only </dev/null >/dev/null 2>&1 &
  NEW_PID=$!
  printf '%s\n' "$NEW_PID" > "$PID_FILE"
}

case "$ACTION_CMD" in
  status)
    # Read-only status inspection (CLI usage: action.sh status)
    detect_screen_node
    scan_cooling_targets_readonly
    COUNT_TZ_PROTECTED=0
    for tz in /sys/class/thermal/thermal_zone*; do
      [ -r "$tz/type" ] || continue
      read_sysfs "$tz/type"
      tz_lc=$(printf '%s' "$REPLY" | tr '[:upper:]' '[:lower:]')
      case "$tz_lc" in
        *batt*|*bms*|*chg*|*charg*|*usb*|*vbus*|*typec*|*wlc*|*wireless*|*fg*|*fuel*|*smb*|*crit*|*shutdown*|*flash*)
          COUNT_TZ_PROTECTED=$((COUNT_TZ_PROTECTED + 1))
          ;;
      esac
    done
    ;;
  full|FULL|extreme|EXTREME)
    apply_live_mode "FULL"
    SWITCH_MSG="Mode applied live: FULL (Max Performance, Battery/Charging Protected)"
    ;;
  daily|DAILY|safe|SAFE)
    apply_live_mode "DAILY"
    SWITCH_MSG="Mode applied live: DAILY (Cooler-Free Balanced Mode)"
    ;;
  reload)
    apply_live_mode "$MODE"
    SWITCH_MSG="Engine reloaded live in $MODE mode."
    ;;
  *)
    # Default tap from Root Manager Action button: toggle FULL <-> DAILY live
    if [ "$MODE" = "FULL" ]; then
      apply_live_mode "DAILY"
      SWITCH_MSG="Switched live: FULL -> DAILY (Cooler-Free Balanced Mode)"
    else
      apply_live_mode "FULL"
      SWITCH_MSG="Switched live: DAILY -> FULL (Max Performance Mode)"
    fi
    ;;
esac

# Gather Live Telemetry
BRAND=$(getprop ro.product.brand)
[ -z "$BRAND" ] && BRAND=$(getprop ro.product.manufacturer)
MODEL=$(getprop ro.product.model)
PLATFORM=$(getprop ro.board.platform)
[ -z "$PLATFORM" ] && PLATFORM=$(getprop ro.hardware)
CPU_TEMP=$(get_cpu_temp)
BATT_TEMP=$(get_battery_temp)

DAEMON_STATUS="Stopped"
if [ -r "$PID_FILE" ]; then
  read_sysfs "$PID_FILE"
  if [ -n "$REPLY" ] && [ -d "/proc/$REPLY" ]; then
    DAEMON_STATUS="Running (PID $REPLY, 0-fork sysfs)"
  fi
fi

echo "=============================================="
echo "  Thermal Breaker Miyabi Core $MIYABI_VER"
echo "=============================================="
[ -n "$SWITCH_MSG" ] && echo "  $SWITCH_MSG"
[ -n "$SWITCH_MSG" ] && echo "----------------------------------------------"
echo "  Root Manager    : $ROOT_MGR"
echo "  Device          : $BRAND $MODEL"
echo "  Platform        : $PLATFORM"
echo "  Active Profile  : $MODE"
echo "  Guardian Daemon : $DAEMON_STATUS"
echo "  Screen Monitor  : $SCREEN_TYPE"
echo "----------------------------------------------"
echo "  Live CPU Temp   : $CPU_TEMP"
echo "  Live Batt Temp  : $BATT_TEMP"
echo "  Cooling Locked  : $COUNT_COOLING_TARGETS devices (state 0)"
echo "  Safety Guarded  : $COUNT_COOLING_PROTECTED cooling / $COUNT_TZ_PROTECTED batt zones"
[ -n "$ACTIVE_ENGINES" ] && echo "  Active Engines  : $ACTIVE_ENGINES"
echo "=============================================="
echo "  Tap [Action] again to switch FULL <-> DAILY."
echo "  No reboot required."
echo "=============================================="
