#!/system/bin/sh
# Copyright (C) 2026-2027 Rama-X2
# Licensed under the GNU General Public License, Version 3.0
# Source: https://github.com/Rama-X2/thermal-breaker-miyabi-core
# Universal Installer (Magisk v20.4+, KernelSU, APatch)

ui_print "______________________________________________________"
ui_print " "
ui_print " Created by : Rama-X2"
ui_print " GitHub     : https://github.com/Rama-X2"
ui_print "⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀"
ui_print "           ╔══════════════════════╗"
ui_print "           ║        (≧◡≦)         ║"
ui_print "           ║     Miyabi Core      ║"
ui_print "           ╚══════════════════════╝"
ui_print "                      ／l、"
ui_print "                    （ﾟ､ ｡ ７"
ui_print "                     l、  ~ヽ"
ui_print "                     じしf_, )ノ"
ui_print "     『 Thermal Breaker Miyabi Core v5.0.0 』"
ui_print "⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀⢀"
ui_print " "

# Detect Root Manager
if [ "$APATCH" = "true" ]; then
  ROOT_MGR="APatch (${APATCH_VER:-$APATCH_VER_CODE})"
elif [ "$KSU" = "true" ]; then
  ROOT_MGR="KernelSU (${KSU_VER:-$KSU_VER_CODE})"
elif [ -n "$MAGISK_VER" ]; then
  ROOT_MGR="Magisk ($MAGISK_VER)"
else
  ROOT_MGR="Generic Root Manager"
fi

# Detect Device Properties
BRAND=$(getprop ro.product.brand)
[ -z "$BRAND" ] && BRAND=$(getprop ro.product.manufacturer)
MODEL=$(getprop ro.product.model)
DEVICE=$(getprop ro.product.device)
PLATFORM=$(getprop ro.board.platform)
[ -z "$PLATFORM" ] && PLATFORM=$(getprop ro.hardware)
ANDROID_VER=$(getprop ro.build.version.release)
SDK_VER=$(getprop ro.build.version.sdk)
ABI=$(getprop ro.product.cpu.abi)
KERNEL_VER=$(uname -r)

ui_print "- Environment Diagnostics:"
ui_print "  • Root Manager : $ROOT_MGR"
ui_print "  • Device       : $BRAND $MODEL ($DEVICE)"
ui_print "  • Platform     : $PLATFORM"
ui_print "  • Android      : $ANDROID_VER (API $SDK_VER)"
ui_print "  • Architecture : $ABI"
ui_print "  • Kernel       : $KERNEL_VER"
ui_print " "

# Initialize persistent configuration (default FULL = full v4.0.0 power + v5.0.0 upgrades)
CONFIG_FILE="/data/adb/miyabi_thermal.conf"
if [ ! -f "$CONFIG_FILE" ]; then
  cat << 'EOF' > "$CONFIG_FILE"
# Thermal Breaker Miyabi Core Configuration
# MODE=FULL  : Full Miyabi Core power (all v4.0.0 + v5.0.0 unlock layers; battery/charging protected).
# MODE=DAILY : Cooler-free daily gaming mode (keeps silicon critical zones, BCL, and core HAL intact).
MODE=FULL
EOF
  ui_print "- Profile initialized: FULL (Max Performance, Battery/Charging Protected)"
else
  CURR_MODE=$(grep '^MODE=' "$CONFIG_FILE" 2>/dev/null | head -n 1 | cut -d'=' -f2)
  case "$CURR_MODE" in
    FULL|DAILY) ;;
    *)
      sed -i 's/^MODE=.*/MODE=FULL/' "$CONFIG_FILE" 2>/dev/null
      CURR_MODE="FULL"
      ;;
  esac
  ui_print "- Existing profile preserved: $CURR_MODE"
fi

ui_print "- Tip: Tap the [Action] button in your Root Manager"
ui_print "       to view live telemetry or toggle FULL / DAILY mode."
ui_print " "

# Clean up any legacy leftover files from older module versions
rm -rf "$MODPATH/common" "$MODPATH/xiaomi_files" "$MODPATH/install.sh" 2>/dev/null

# Set strict permissions for Magisk, KernelSU, and APatch
ui_print "- Setting permissions..."
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/miyabi_core.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755

ui_print "- Installation complete. Please reboot your device."
ui_print "- External phone cooler is strongly recommended for heavy gaming."
ui_print "__________________『 REBOOT DEVICE 』__________________"
