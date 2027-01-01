#!/system/bin/sh
# Copyright (C) 2026-2027 Rama-X2
# Licensed under the GNU General Public License, Version 3.0
# Source: https://github.com/Rama-X2/thermal-breaker-miyabi-core
# Miyabi Core Universal Thermal Engine v5.0.0 (Strict Superset of v4.0.0 + Zero-Fork Engine)

PATH="/system/bin:/system/xbin:/vendor/bin:/data/adb/ksu/bin:/data/adb/ap/bin:/data/adb/magisk:$PATH"

MIYABI_VER="v5.0.0"
MODDIR=${MODDIR:-${0%/*}}
CONFIG_FILE="/data/adb/miyabi_thermal.conf"
LOG_FILE="$MODDIR/thermal_breaker.log"
PID_FILE="$MODDIR/miyabi_guardian.pid"

# Runtime counters & cached paths
MODE="FULL"
TARGET_COOLING_DEVS=""
COUNT_COOLING_TARGETS=0
COUNT_COOLING_PROTECTED=0
COUNT_TZ_TUNED=0
COUNT_TZ_PROTECTED=0
COUNT_SERVICES_STOPPED=0
ACTIVE_ENGINES=""
SCREEN_NODE=""
SCREEN_TYPE="none"

# --- Pure POSIX Built-in Helpers (Zero Fork Overhead) ---

read_sysfs() {
  REPLY=""
  [ -r "$1" ] && IFS= read -r REPLY < "$1" 2>/dev/null
}

write_sysfs() {
  [ -e "$1" ] || return 1
  if [ ! -w "$1" ]; then
    chmod 644 "$1" 2>/dev/null
  fi
  printf '%s\n' "$2" > "$1" 2>/dev/null
}

log_info() {
  printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$1" >> "$LOG_FILE" 2>/dev/null
}

load_config() {
  MODE="FULL"
  if [ -r "$CONFIG_FILE" ]; then
    while IFS= read -r line; do
      case "$line" in
        MODE=DAILY|MODE=daily|MODE=SAFE|MODE=safe) MODE="DAILY" ;;
        MODE=FULL|MODE=full|MODE=EXTREME|MODE=extreme) MODE="FULL" ;;
      esac
    done < "$CONFIG_FILE"
  fi
}

save_config() {
  cat << EOF > "$CONFIG_FILE"
# Thermal Breaker Miyabi Core Configuration
# MODE=FULL  : Full Miyabi Core power (all v4.0.0 + v5.0.0 unlock layers; battery/charging protected).
# MODE=DAILY : Cooler-free daily gaming mode (keeps silicon critical zones, BCL, and core HAL intact).
MODE=$1
EOF
}

detect_root_manager() {
  if [ -d "/data/adb/ap" ] && [ -x "/data/adb/ap/bin/busybox" ]; then
    ROOT_MGR="APatch"
  elif [ -d "/data/adb/ksu" ] && [ -x "/data/adb/ksu/bin/busybox" ]; then
    ROOT_MGR="KernelSU"
  elif [ -d "/data/adb/magisk" ]; then
    ROOT_MGR="Magisk"
  else
    ROOT_MGR="Root"
  fi
}

# --- Zero-Fork Screen State Detection (Replaces heavy dumpsys power) ---

detect_screen_node() {
  SCREEN_NODE=""
  SCREEN_TYPE="none"

  # Pass 1: Prefer active backlight node currently reporting > 0
  for bl in /sys/class/backlight/*/brightness /sys/class/leds/lcd-backlight/brightness; do
    [ -r "$bl" ] || continue
    read_sysfs "$bl"
    case "$REPLY" in
      ''|*[!0-9]*) continue ;;
      0) continue ;;
      *)
        SCREEN_NODE="$bl"
        SCREEN_TYPE="brightness"
        return 0
        ;;
    esac
  done

  # Pass 2: Any valid numeric backlight node (e.g. if phone booted with screen off)
  for bl in /sys/class/backlight/*/brightness /sys/class/leds/lcd-backlight/brightness; do
    [ -r "$bl" ] || continue
    read_sysfs "$bl"
    case "$REPLY" in
      ''|*[!0-9]*) continue ;;
      *)
        SCREEN_NODE="$bl"
        SCREEN_TYPE="brightness"
        return 0
        ;;
    esac
  done

  # Pass 3: DRM display connector state (modern GKI kernels)
  for drm in /sys/class/drm/card*-DSI-*/enabled /sys/class/drm/card*-eDP-*/enabled; do
    [ -r "$drm" ] || continue
    read_sysfs "$drm"
    case "$REPLY" in
      enabled|disabled)
        SCREEN_NODE="$drm"
        SCREEN_TYPE="drm_enabled"
        return 0
        ;;
    esac
  done

  for drm in /sys/class/drm/card*-DSI-*/dpms; do
    [ -r "$drm" ] || continue
    read_sysfs "$drm"
    case "$REPLY" in
      On|Off|Standby|Suspend)
        SCREEN_NODE="$drm"
        SCREEN_TYPE="drm_dpms"
        return 0
        ;;
    esac
  done

  # Pass 4: Legacy framebuffer blank state
  if [ -r "/sys/class/graphics/fb0/blank" ]; then
    SCREEN_NODE="/sys/class/graphics/fb0/blank"
    SCREEN_TYPE="fb_blank"
    return 0
  fi
}

is_screen_on() {
  case "$SCREEN_TYPE" in
    brightness)
      read_sysfs "$SCREEN_NODE"
      case "$REPLY" in
        0|"") return 1 ;;
        *) return 0 ;;
      esac
      ;;
    drm_enabled)
      read_sysfs "$SCREEN_NODE"
      [ "$REPLY" = "enabled" ]
      return $?
      ;;
    drm_dpms)
      read_sysfs "$SCREEN_NODE"
      [ "$REPLY" = "On" ]
      return $?
      ;;
    fb_blank)
      read_sysfs "$SCREEN_NODE"
      [ "$REPLY" = "0" ]
      return $?
      ;;
    *)
      return 0
      ;;
  esac
}

# --- Layer 1: Android Framework ThermalService Override (Android 10-16+) ---

apply_thermalservice_override() {
  if command -v cmd >/dev/null 2>&1; then
    if cmd thermalservice override-status 0 >/dev/null 2>&1; then
      ACTIVE_ENGINES="${ACTIVE_ENGINES}ThermalService(0) "
      log_info "Android ThermalService overridden to THERMAL_STATUS_NONE (0)."
    fi
  fi
}

# --- Layer 2: Universal Cooling Device Engine (100% v4.0.0 keywords + Modern Chips) ---

classify_cooling_device() {
  # Sets $MATCH_RES: 1=target, 2=protected, 0=ignore
  MATCH_RES=0
  t_lc="$1"

  # Strict Battery, Charging & Hardware Shutdown Safety (NEVER unlocked in any mode)
  case "$t_lc" in
    *batt*|*bms*|*chg*|*charg*|*usb*|*vbus*|*typec*|*bcct*|*wlc*|*wireless*|*shutdown*|*kshutdown*|*reset*|*emergency*|*crit*|*flash*)
      MATCH_RES=2
      return 0
      ;;
  esac

  # In DAILY mode, also preserve BCL (brownout limiter) & modem/PMIC cooling
  if [ "$MODE" = "DAILY" ]; then
    case "$t_lc" in
      *bcl*|*modem*|*mdm*|*pa_*|*rf*|*pmic*|*pm8*|*pm6*|*pm7*|*mt63*|*s2mp*|*max77*|*smb*)
        MATCH_RES=2
        return 0
        ;;
    esac
  fi

  # Core performance targets (100% of v4.0.0 keywords + Exynos/Tensor/Dimensity/KGSL/Display)
  case "$t_lc" in
    *cpu*|*proc*|*cluster*|*little*|*mid*|*big*|*prime*|*gold*|*silver*|*core*|*l3*|*cpufreq*|*gpu*|*mali*|*kgsl*|*adreno*|*pvr*|*powervr*|*immortalis*|*devfreq*|*freq*|*state*|*soc*|*npu*|*dsp*|*cdsp*|*apu*|*isp*|*tpu*|*gxp*|*ddr*|*tmu*|*exynos*|*gs-*|*mtk-cl-cpu*|*mtk-cl-gpu*|*mtk-cl-atm*|*mtk-cl-fps*|*backlight*|*lcd*|*panel*|*disp*)
      MATCH_RES=1
      return 0
      ;;
    *bcl*|*pmic*|*skin*|*quiet*|*virt*|*mtk-cl-*)
      [ "$MODE" = "FULL" ] && MATCH_RES=1
      return 0
      ;;
  esac
}

discover_and_lock_cooling_devices() {
  TARGET_COOLING_DEVS=""
  COUNT_COOLING_TARGETS=0
  COUNT_COOLING_PROTECTED=0

  for cdev in /sys/class/thermal/cooling_device*; do
    [ -r "$cdev/type" ] && [ -e "$cdev/cur_state" ] || continue
    read_sysfs "$cdev/type"
    type_lc=$(printf '%s' "$REPLY" | tr '[:upper:]' '[:lower:]')

    classify_cooling_device "$type_lc"
    if [ "$MATCH_RES" -eq 2 ]; then
      COUNT_COOLING_PROTECTED=$((COUNT_COOLING_PROTECTED + 1))
      continue
    elif [ "$MATCH_RES" -eq 1 ]; then
      TARGET_COOLING_DEVS="$TARGET_COOLING_DEVS $cdev"
      COUNT_COOLING_TARGETS=$((COUNT_COOLING_TARGETS + 1))
      chmod 644 "$cdev/cur_state" 2>/dev/null
      printf '0\n' > "$cdev/cur_state" 2>/dev/null
      chmod 444 "$cdev/cur_state" 2>/dev/null
      log_info "Cooling locked [0]: ${cdev##*/} ($type_lc)"
    fi
  done

  if [ "$COUNT_COOLING_TARGETS" -gt 0 ]; then
    ACTIVE_ENGINES="${ACTIVE_ENGINES}Cooling($COUNT_COOLING_TARGETS) "
  fi
}

scan_cooling_targets_readonly() {
  TARGET_COOLING_DEVS=""
  COUNT_COOLING_TARGETS=0
  COUNT_COOLING_PROTECTED=0

  for cdev in /sys/class/thermal/cooling_device*; do
    [ -r "$cdev/type" ] && [ -e "$cdev/cur_state" ] || continue
    read_sysfs "$cdev/type"
    type_lc=$(printf '%s' "$REPLY" | tr '[:upper:]' '[:lower:]')

    classify_cooling_device "$type_lc"
    if [ "$MATCH_RES" -eq 2 ]; then
      COUNT_COOLING_PROTECTED=$((COUNT_COOLING_PROTECTED + 1))
    elif [ "$MATCH_RES" -eq 1 ]; then
      TARGET_COOLING_DEVS="$TARGET_COOLING_DEVS $cdev"
      COUNT_COOLING_TARGETS=$((COUNT_COOLING_TARGETS + 1))
    fi
  done
}

# Zero-fork runtime enforcer (0 process spawns when states remain at 0)
enforce_cooling_states() {
  for cdev in $TARGET_COOLING_DEVS; do
    read_sysfs "$cdev/cur_state"
    case "$REPLY" in
      0|"") continue ;;
      *[!0-9]*) continue ;;
      *)
        chmod 644 "$cdev/cur_state" 2>/dev/null
        printf '0\n' > "$cdev/cur_state" 2>/dev/null
        chmod 444 "$cdev/cur_state" 2>/dev/null
        ;;
    esac
  done
}

# --- Layer 3: Kernel Thermal Zones (Full v4.0.0 Power in FULL, Battery/Charging ALWAYS Protected) ---

apply_thermal_zones() {
  COUNT_TZ_TUNED=0
  COUNT_TZ_PROTECTED=0

  for tz in /sys/class/thermal/thermal_zone*; do
    [ -r "$tz/type" ] || continue
    read_sysfs "$tz/type"
    tz_lc=$(printf '%s' "$REPLY" | tr '[:upper:]' '[:lower:]')

    # ALWAYS PROTECT Battery, BMS, Charger, USB, Fuel Gauge, SMB Charger IC, and Hardware Critical Shutdown
    case "$tz_lc" in
      *batt*|*bms*|*chg*|*charg*|*usb*|*vbus*|*typec*|*wlc*|*wireless*|*fg*|*fuel*|*smb*|*crit*|*shutdown*|*flash*)
        COUNT_TZ_PROTECTED=$((COUNT_TZ_PROTECTED + 1))
        continue
        ;;
    esac

    # Disable strict_eval on non-protected zones if exposed
    [ -e "$tz/strict_eval" ] && write_sysfs "$tz/strict_eval" "0"

    [ -e "$tz/mode" ] || continue

    if [ "$MODE" = "FULL" ]; then
      # FULL mode (Default): Match v4.0.0's full performance unlock across CPU, GPU, TMU, TSENS, Skin, PMIC-dimming
      # while keeping battery/charging zones above strictly untouched!
      write_sysfs "$tz/mode" "disabled"
      read_sysfs "$tz/mode"
      [ "$REPLY" != "disabled" ] && write_sysfs "$tz/mode" "0"
      COUNT_TZ_TUNED=$((COUNT_TZ_TUNED + 1))
    else
      # DAILY mode: Disable only soft skin/board/virtual/display throttling zones; keep silicon & PMIC zones enabled
      case "$tz_lc" in
        *pmic*|*pm8*|*pm6*|*pm7*|*mt63*|*s2mp*|*max77*|*modem*|*mdm*|*pa_*|*rf*)
          COUNT_TZ_PROTECTED=$((COUNT_TZ_PROTECTED + 1))
          read_sysfs "$tz/mode"
          if [ "$REPLY" = "disabled" ] || [ "$REPLY" = "0" ]; then
            write_sysfs "$tz/mode" "enabled"
          fi
          ;;
        *skin*|*shell*|*quiet*|*virt*|*virtual*|*board*|*xo*|*case*|*ambient*|*surface*|*display*|*disp*|*panel*|*backlight*)
          write_sysfs "$tz/mode" "disabled"
          read_sysfs "$tz/mode"
          [ "$REPLY" != "disabled" ] && write_sysfs "$tz/mode" "0"
          COUNT_TZ_TUNED=$((COUNT_TZ_TUNED + 1))
          ;;
        *)
          # Restore silicon CPU/GPU/TMU zones if switching back from FULL -> DAILY
          read_sysfs "$tz/mode"
          if [ "$REPLY" = "disabled" ] || [ "$REPLY" = "0" ]; then
            write_sysfs "$tz/mode" "enabled"
          fi
          ;;
      esac
    fi
  done

  log_info "Thermal Zones [$MODE]: $COUNT_TZ_TUNED tuned, $COUNT_TZ_PROTECTED battery/safety zones protected."
}

# --- Layer 4: Multi-Chipset Deep Engines (100% v4.0.0 + Deep MTK/QCOM/Xiaomi Upgrades) ---

# Pure zero-fork MediaTek PPM enforcer (dynamic index parsing, works on ALL MTK kernels)
enforce_mtk_ppm() {
  [ -r /proc/ppm/policy_status ] || return 0
  while IFS= read -r line; do
    case "$line" in
      *PPM_POLICY_THERMAL*enabled*)
        idx=${line#*[}
        idx=${idx%%]*}
        case "$idx" in ''|*[!0-9]*) ;; *) printf '%s 0\n' "$idx" > /proc/ppm/policy_status 2>/dev/null ;; esac
        ;;
      *PPM_POLICY_PWR_THRO*enabled*|*PPM_POLICY_DLPT*enabled*)
        if [ "$MODE" = "FULL" ]; then
          idx=${line#*[}
          idx=${idx%%]*}
          case "$idx" in ''|*[!0-9]*) ;; *) printf '%s 0\n' "$idx" > /proc/ppm/policy_status 2>/dev/null ;; esac
        fi
        ;;
    esac
  done < /proc/ppm/policy_status
}

restore_mtk_ppm_daily() {
  [ -r /proc/ppm/policy_status ] || return 0
  while IFS= read -r line; do
    case "$line" in
      *PPM_POLICY_PWR_THRO*disabled*|*PPM_POLICY_DLPT*disabled*)
        idx=${line#*[}
        idx=${idx%%]*}
        case "$idx" in ''|*[!0-9]*) ;; *) printf '%s 1\n' "$idx" > /proc/ppm/policy_status 2>/dev/null ;; esac
        ;;
    esac
  done < /proc/ppm/policy_status
}

enforce_kgsl_fast() {
  if [ -r /sys/class/kgsl/kgsl-3d0/throttling ]; then
    read_sysfs /sys/class/kgsl/kgsl-3d0/throttling
    [ "$REPLY" != "0" ] && printf '0\n' > /sys/class/kgsl/kgsl-3d0/throttling 2>/dev/null
  fi
  if [ -r /sys/class/kgsl/kgsl-3d0/thermal_pwrlevel ]; then
    read_sysfs /sys/class/kgsl/kgsl-3d0/thermal_pwrlevel
    [ "$REPLY" != "0" ] && printf '0\n' > /sys/class/kgsl/kgsl-3d0/thermal_pwrlevel 2>/dev/null
  fi
}

apply_chipset_engines() {
  # 4.1 Qualcomm Snapdragon (v4.0.0 msm_thermal + v5.0.0 Adreno KGSL)
  qcom_hit=0
  if [ -d "/sys/module/msm_thermal" ] || [ -d "/sys/kernel/msm_thermal" ]; then
    write_sysfs /sys/module/msm_thermal/parameters/enabled "N"
    write_sysfs /sys/module/msm_thermal/core_control/enabled "0"
    write_sysfs /sys/kernel/msm_thermal/enabled "0"
    qcom_hit=1
  fi
  if [ -d "/sys/class/kgsl/kgsl-3d0" ]; then
    write_sysfs /sys/class/kgsl/kgsl-3d0/throttling "0"
    write_sysfs /sys/class/kgsl/kgsl-3d0/thermal_pwrlevel "0"
    if [ "$MODE" = "FULL" ]; then
      write_sysfs /sys/class/kgsl/kgsl-3d0/bus_split "0"
    else
      write_sysfs /sys/class/kgsl/kgsl-3d0/bus_split "1"
    fi
    qcom_hit=1
  fi
  if [ "$qcom_hit" -eq 1 ]; then
    ACTIVE_ENGINES="${ACTIVE_ENGINES}Snapdragon/KGSL "
    log_info "Qualcomm Snapdragon / Adreno KGSL bypass applied ($MODE)."
  fi

  # 4.2 MediaTek (v4.0.0 GED/thermal_message + v5.0.0 PPM + EARA + FPSGO)
  mtk_hit=0
  if [ -r "/proc/ppm/policy_status" ]; then
    [ "$MODE" = "DAILY" ] && restore_mtk_ppm_daily
    enforce_mtk_ppm
    mtk_hit=1
    log_info "MediaTek PPM thermal policy dynamically unlocked ($MODE)."
  fi
  if [ -e "/sys/kernel/eara_thermal/enable" ]; then
    write_sysfs /sys/kernel/eara_thermal/enable "0"
    mtk_hit=1
    log_info "MediaTek EARA Thermal disabled."
  fi
  for fpsgo_th in /sys/module/mtk_fpsgo/parameters/thermal_enable /sys/kernel/fpsgo/common/thermal_enable; do
    if [ -e "$fpsgo_th" ]; then
      write_sysfs "$fpsgo_th" "0"
      mtk_hit=1
    fi
  done
  if [ -d "/sys/module/ged/parameters" ]; then
    write_sysfs /sys/module/ged/parameters/ged_boost_enable "1"
    write_sysfs /sys/module/ged/parameters/boost_gpu_enable "1"
    write_sysfs /sys/module/ged/parameters/gpu_dvfs_enable "1"
    write_sysfs /sys/module/ged/parameters/ged_smart_boost "1"
    if [ "$MODE" = "FULL" ]; then
      write_sysfs /sys/module/ged/parameters/gx_force_cpu_boost "1"
    else
      write_sysfs /sys/module/ged/parameters/gx_force_cpu_boost "0"
    fi
    mtk_hit=1
    log_info "MediaTek GED GPU boost configured ($MODE)."
  fi
  if [ "$mtk_hit" -eq 1 ]; then
    ACTIVE_ENGINES="${ACTIVE_ENGINES}MediaTek(PPM/GED) "
  fi

  # 4.3 Xiaomi MIUI / HyperOS & MTK thermal_message
  if [ -d "/sys/class/thermal/thermal_message" ]; then
    for mtk_mode in sato sport_mode; do
      [ -e "/sys/class/thermal/thermal_message/$mtk_mode" ] && write_sysfs "/sys/class/thermal/thermal_message/$mtk_mode" "1"
    done
    if [ -e "/sys/class/thermal/thermal_message/sconfig" ]; then
      if [ "$MODE" = "FULL" ]; then
        write_sysfs /sys/class/thermal/thermal_message/sconfig "20"
        read_sysfs /sys/class/thermal/thermal_message/sconfig
        [ "$REPLY" != "20" ] && write_sysfs /sys/class/thermal/thermal_message/sconfig "10"
      else
        write_sysfs /sys/class/thermal/thermal_message/sconfig "10"
      fi
    fi
    ACTIVE_ENGINES="${ACTIVE_ENGINES}Xiaomi(thermal_msg) "
    log_info "Xiaomi thermal_message performance profile applied."
  fi
}

# --- Layer 5: Dynamic OEM Thermal Daemon Discovery (100% v4.0.0 list + Android 13-16 AIDL) ---

apply_thermal_services() {
  COUNT_SERVICES_STOPPED=0

  # Scan ALL active init thermal services dynamically (covers HIDL + AIDL Android 10-16+)
  svc_list=$(getprop 2>/dev/null | grep -i '^\[init\.svc\.' | grep -iE '(thermal|horae)' | grep -E '\[(running|restarting)\]$')

  IFS='
'
  for entry in $svc_list; do
    svc=${entry#\[init.svc.}
    svc=${svc%%\]*}
    [ -z "$svc" ] && continue
    svc_lc=$(printf '%s' "$svc" | tr '[:upper:]' '[:lower:]')

    # Never stop battery/charger/power daemons
    case "$svc_lc" in
      *batt*|*chg*|*charg*|*power*|*usb*) continue ;;
    esac

    should_stop=0
    case "$svc_lc" in
      *thermal-hal*|*hardware.thermal*|*thermal-service*|*thermal-symlinks*)
        # In FULL mode: match v4.0.0 + modern AIDL HAL stopping for max Exynos/QCOM/OEM bypass
        # In DAILY mode: keep core Android Thermal HAL running
        [ "$MODE" = "FULL" ] && should_stop=1
        ;;
      *thermal-engine*|*mi_thermald*|*thermal_manager*|*thermal-manager*|*thermalload*|*thermal_core*|*horae*|*oplus_thermal*|*tran_thermal*|*sec-thermal*|thermal|thermald)
        should_stop=1
        ;;
    esac

    if [ "$should_stop" -eq 1 ]; then
      stop "$svc" 2>/dev/null
      COUNT_SERVICES_STOPPED=$((COUNT_SERVICES_STOPPED + 1))
      log_info "Stopped thermal daemon: $svc"
    fi
  done
  unset IFS
}

# --- Telemetry Helpers (For action.sh Live Dashboard) ---

get_battery_temp() {
  for p in /sys/class/power_supply/battery/temp /sys/class/power_supply/bms/temp; do
    if [ -r "$p" ]; then
      read_sysfs "$p"
      case "$REPLY" in
        ''|*[!0-9]*) continue ;;
        *)
          if [ "$REPLY" -ge 1000 ]; then
            printf '%d.%d C' "$((REPLY / 1000))" "$(((REPLY % 1000) / 100))"
          elif [ "$REPLY" -ge 100 ]; then
            printf '%d.%d C' "$((REPLY / 10))" "$((REPLY % 10))"
          else
            printf '%d C' "$REPLY"
          fi
          return 0
          ;;
      esac
    fi
  done
  printf 'N/A'
}

get_cpu_temp() {
  for tz in /sys/class/thermal/thermal_zone*; do
    [ -r "$tz/type" ] && [ -r "$tz/temp" ] || continue
    read_sysfs "$tz/type"
    tz_lc=$(printf '%s' "$REPLY" | tr '[:upper:]' '[:lower:]')
    case "$tz_lc" in
      *cpu*|*soc*|*tmu*|*tsens*|*mtktscpu*|*ap_*)
        read_sysfs "$tz/temp"
        case "$REPLY" in
          ''|*[!0-9]*) continue ;;
          *)
            if [ "$REPLY" -ge 1000 ]; then
              printf '%d.%d C' "$((REPLY / 1000))" "$(((REPLY % 1000) / 100))"
              return 0
            elif [ "$REPLY" -gt 10 ] && [ "$REPLY" -lt 130 ]; then
              printf '%d C' "$REPLY"
              return 0
            fi
            ;;
        esac
        ;;
    esac
  done
  printf 'N/A'
}

# --- Unified Entrypoint ---

apply_full_engine() {
  ACTIVE_ENGINES=""
  load_config
  detect_screen_node
  apply_thermalservice_override
  discover_and_lock_cooling_devices
  apply_thermal_zones
  apply_chipset_engines
  apply_thermal_services
  log_info "Engine apply complete [Mode: $MODE | Screen: $SCREEN_TYPE | Daemons stopped: $COUNT_SERVICES_STOPPED | Engines: ${ACTIVE_ENGINES:-Universal}]"
}

run_guardian_tick() {
  enforce_cooling_states
  enforce_mtk_ppm
  enforce_kgsl_fast
}
