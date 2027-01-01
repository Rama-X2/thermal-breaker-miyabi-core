#!/system/bin/sh
# Copyright (C) 2026-2027 Rama-X2
# Licensed under the GNU General Public License, Version 3.0
# Source: https://github.com/Rama-X2/thermal-breaker-miyabi-core
# Boot Service & Zero-Overhead Guardian Daemon (v5.0.0)

MODDIR=${0%/*}
trap '' HUP
. "$MODDIR/miyabi_core.sh"

DAEMON_ONLY=0
[ "$1" = "--daemon-only" ] && DAEMON_ONLY=1

if [ "$DAEMON_ONLY" -eq 0 ]; then
  # Wait until Android finishes booting
  until [ "$(getprop sys.boot_completed)" = "1" ]; do
    sleep 2
  done

  # Allow vendor thermal daemons to finish initializing before applying bypasses
  sleep 15
fi

# Prevent duplicate guardian instances
if [ -r "$PID_FILE" ]; then
  read_sysfs "$PID_FILE"
  if [ -n "$REPLY" ] && [ -d "/proc/$REPLY" ] && [ "$REPLY" != "$$" ]; then
    kill "$REPLY" 2>/dev/null
  fi
fi
printf '%s\n' "$$" > "$PID_FILE"

# Lower daemon priority so it never preempts games or benchmarks
renice -n 19 $$ 2>/dev/null
command -v ionice >/dev/null 2>&1 && ionice -c 3 -p $$ 2>/dev/null

if [ "$DAEMON_ONLY" -eq 0 ]; then
  detect_root_manager
  BRAND=$(getprop ro.product.brand)
  [ -z "$BRAND" ] && BRAND=$(getprop ro.product.manufacturer)
  MODEL=$(getprop ro.product.model)
  PLATFORM=$(getprop ro.board.platform)
  [ -z "$PLATFORM" ] && PLATFORM=$(getprop ro.hardware)
  ANDROID_VER=$(getprop ro.build.version.release)

  {
    printf '=== Thermal Breaker Miyabi Core %s ===\n' "$MIYABI_VER"
    printf 'Date         : %s\n' "$(date)"
    printf 'Root Manager : %s\n' "$ROOT_MGR"
    printf 'Device       : %s %s\n' "$BRAND" "$MODEL"
    printf 'Platform     : %s\n' "$PLATFORM"
    printf 'Android      : %s (Kernel %s)\n' "$ANDROID_VER" "$(uname -r)"
    printf '==========================================\n'
  } > "$LOG_FILE"

  # Apply all thermal bypass layers
  apply_full_engine
else
  # Reload cached target lists in-memory after action.sh already applied engine live
  load_config
  detect_screen_node
  scan_cooling_targets_readonly
fi

log_info "Guardian Daemon active (PID $$, nice 19, mode=$MODE, screen=$SCREEN_TYPE)."

# Zero-fork background guardian loop (10s responsive cadence, 0 process forks when steady)
while true; do
  if is_screen_on; then
    run_guardian_tick
    sleep 10
  else
    # Screen is off: conserve battery and allow deep sleep
    sleep 30
  fi
done
