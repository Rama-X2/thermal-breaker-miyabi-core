#!/system/bin/sh
# Copyright (C) 2026-2027 Rama-X2
# Licensed under the GNU General Public License, Version 3.0
# Source: https://github.com/Rama-X2/thermal-breaker-miyabi-core
# Clean Uninstaller (v5.0.0)

PATH="/system/bin:/system/xbin:/vendor/bin:/data/adb/ksu/bin:/data/adb/ap/bin:/data/adb/magisk:$PATH"
MODDIR=${0%/*}

# Stop Guardian Daemon if running
if [ -r "$MODDIR/miyabi_guardian.pid" ]; then
  IFS= read -r GPID < "$MODDIR/miyabi_guardian.pid" 2>/dev/null
  [ -n "$GPID" ] && kill "$GPID" 2>/dev/null
fi

# Restore Android Framework ThermalService immediately
command -v cmd >/dev/null 2>&1 && cmd thermalservice reset >/dev/null 2>&1

# Remove persisted thermal properties if set
if command -v resetprop >/dev/null 2>&1; then
  resetprop --delete persist.sys.thermal.mode >/dev/null 2>&1
  resetprop --delete persist.vendor.thermal.mode >/dev/null 2>&1
fi

# Clean up configuration file
rm -f /data/adb/miyabi_thermal.conf 2>/dev/null
