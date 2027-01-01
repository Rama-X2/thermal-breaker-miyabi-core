# 🌸 Thermal Breaker Miyabi Core

[![Total Downloads](https://img.shields.io/github/downloads/Rama-X2/thermal-breaker-miyabi-core/total?style=flat-square&logo=github&label=Downloads&color=be185d&labelColor=1f2937)](https://github.com/Rama-X2/thermal-breaker-miyabi-core/releases)
[![Latest Release](https://img.shields.io/github/v/release/Rama-X2/thermal-breaker-miyabi-core?style=flat-square&logo=github&label=Release&color=6d28d9&labelColor=1f2937)](https://github.com/Rama-X2/thermal-breaker-miyabi-core/releases/latest)
[![GitHub Stars](https://img.shields.io/github/stars/Rama-X2/thermal-breaker-miyabi-core?style=flat-square&logo=github&label=Stars&color=b45309&labelColor=1f2937)](https://github.com/Rama-X2/thermal-breaker-miyabi-core/stargazers)
[![License](https://img.shields.io/github/license/Rama-X2/thermal-breaker-miyabi-core?style=flat-square&label=License&color=047857&labelColor=1f2937)](https://github.com/Rama-X2/thermal-breaker-miyabi-core/blob/main/LICENSE)
![Android](https://img.shields.io/badge/Android-10--16%2B-15803d?style=flat-square&logo=android&logoColor=white&labelColor=1f2937)
![Root Managers](https://img.shields.io/badge/Root-Magisk%20%7C%20KSU%20%7C%20APatch-0369a1?style=flat-square&logo=linux&logoColor=white&labelColor=1f2937)

Miyabi Core thermal optimizer focused on eliminating aggressive CPU/GPU throttling and maximizing sustained performance across all Android devices, chipsets, ROMs, and root managers, with zero background stutter while keeping battery and charging safety intact.

---

## ✦ Key Features

1. **Universal Root & Chipset Architecture**: Built on the modern unified module standard with full native support for **Magisk (v20.4–v28+)**, **KernelSU**, **KernelSU-Next**, and **APatch** across Qualcomm Snapdragon, MediaTek, Samsung Exynos, Google Tensor, Unisoc, and Kirin chipsets.
2. **Pure Dynamic Kernel Engine**: Dynamically scans `/sys/class/thermal/cooling_device*` and `/sys/class/thermal/thermal_zone*` to lock CPU, GPU (Adreno/Mali/Immortalis/PowerVR), NPU/DSP, and display cooling limiters to performance state (`0`) while strictly protecting battery and charging thermal zones.
3. **Zero-Stutter Guardian Daemon**: Monitors screen state directly from kernel sysfs (`backlight`, `drm`, `fb0`) and enforces cooling states, MediaTek PPM, and Adreno KGSL using pure built-in shell reads with **zero process forks** at `nice 19` priority—eliminating periodic micro-stutters and benchmark dips.
4. **MediaTek Deep Engine (PPM + EARA + FPSGO + GED)**: Dynamically parses `/proc/ppm/policy_status` to disable `PPM_POLICY_THERMAL`, `PPM_POLICY_PWR_THRO`, and `PPM_POLICY_DLPT` on any Helio or Dimensity kernel without hardcoded indices, disables `eara_thermal` and `fpsgo` thermal limits, and enables full GED GPU boost.
5. **Qualcomm Snapdragon & Adreno KGSL Unlock**: Disables `msm_thermal` / `core_control` and unlocks Adreno KGSL GPU throttling (`/sys/class/kgsl/kgsl-3d0/throttling`, `thermal_pwrlevel`, and `bus_split`).
6. **Android 10–16 Framework & Dynamic Daemon Discovery**: Overrides Android's native `IThermalService` (`THERMAL_STATUS_NONE`) and dynamically discovers and stops active OEM thermal daemons across both legacy HIDL and modern Android 13–16 AIDL implementations (Xiaomi `mi_thermald`, Qualcomm `thermal-engine`, OPPO/Realme/OnePlus `horae`, MediaTek `thermal_manager`, Samsung `sec-thermal`, etc.).
7. **One-Tap Action Dashboard & Mode Switcher**: Tap the **Action** button inside Magisk (v28+), KernelSU, or APatch to inspect live CPU/battery temperatures and switch between `FULL` (default maximum performance) and `DAILY` (cooler-free balanced mode) on the fly without rebooting.
8. **Clean system.prop & Anti-Screen Dimming**: Prevents thermal-driven screen dimming and dynamic refresh rate (DFPS) drops without RAM-hogging background limits or GPU profiling overhead.
9. **Detailed Diagnostics & Spotless Uninstall**: Logs full runtime detection to `/data/adb/modules/thermal-breaker-miyabi-core/thermal_breaker.log` and cleanly restores `thermalservice` and persisted properties on uninstall.

---

## ✦ Profile Modes

Default installation runs in **`FULL`** mode for maximum unrestricted performance out of the box. Tap the **Action** button in your Root Manager anytime to switch profiles live without rebooting (persists in `/data/adb/miyabi_thermal.conf`).

| Feature | `FULL` (Default) | `DAILY` (Cooler-Free) |
| :--- | :--- | :--- |
| **Target Use Case** | Maximum sustained gaming & benchmark performance | Everyday use / light gaming without external cooler |
| **CPU / GPU / Display Cooling** | All locked at `state 0` (including BCL & SoC) | CPU / GPU / Display locked; preserves BCL & PMIC |
| **Kernel Thermal Zones** | CPU / GPU / TMU / Skin / PMIC-dimming unlocked | Soft skin / board / virtual zones only; keeps silicon zones enabled |
| **MediaTek PPM & GED** | Disables `THERMAL`, `PWR_THRO`, `DLPT` + full GED | Disables `THERMAL` + clean GED (no forced CPU boost) |
| **Qualcomm KGSL** | Unlocks `throttling`, `thermal_pwrlevel`, `bus_split` | Unlocks `throttling` & `thermal_pwrlevel` |
| **OEM Thermal Daemons** | Stops all OEM throttlers & Thermal HALs (HIDL + AIDL) | Stops aggressive throttlers; keeps Core Thermal HAL alive |
| **Battery / Charging / Critical** | Strictly Protected | Strictly Protected |

---

## ✦ Compatibility

| Category | Supported |
| :--- | :--- |
| **Chipsets** | Qualcomm Snapdragon, MediaTek (Helio & Dimensity), Samsung Exynos, Google Tensor, Unisoc, Kirin |
| **GPUs** | Adreno (KGSL), Mali, Immortalis, PowerVR |
| **Android Versions** | Android 10, 11, 12, 13, 14, 15, 16 (and above) |
| **Architectures** | 64-bit (`arm64-v8a`) and 32-bit (`armeabi-v7a`) |
| **ROMs** | All Custom ROMs (LineageOS, Yaoyoro, Superior OS, Evolution X, PixelOS, crDroid, etc.) and Stock OEM ROMs (HyperOS, MIUI, OneUI, Pixel, ColorOS, OxygenOS, OriginOS, HiOS, XOS) |
| **Root Managers** | Magisk (v20.4–v28+), KernelSU, KernelSU-Next, APatch |

---

## ✦ How to Install

1. Download the latest `.zip` module (`Thermal-Breaker-Miyabi-Core-v5.0.0.zip`) from the [Releases](https://github.com/Rama-X2/thermal-breaker-miyabi-core/releases/latest) page.
2. Open your Root Manager (**Magisk**, **KernelSU**, or **APatch**) and select **Install from storage**.
3. Flash the `.zip` file and wait for the installer to complete environment detection.
4. **Reboot your device** to activate Miyabi Core.
5. **Live Telemetry & Mode Switching**:
   - Tap the **Action** button on the module card in Magisk (v28+), KernelSU, or APatch to check live temperatures and toggle `FULL` <-> `DAILY`.
   - Inspect status via terminal (read-only):
     ```bash
     su -c /data/adb/modules/thermal-breaker-miyabi-core/action.sh status
     ```
   - Inspect full boot log:
     ```bash
     su -c cat /data/adb/modules/thermal-breaker-miyabi-core/thermal_breaker.log
     ```

---

## ✦ Warning & Disclaimer

> [!WARNING]
> **Use at your own risk (DWYOR).** Removing software throttling limits allows your device to run noticeably hotter under sustained heavy loads (3D gaming, emulation, or benchmarking).

- **Cooling Recommendation**: It is **strongly recommended** to use an external fan or semiconductor (TEC) phone cooler during extended gaming sessions in `FULL` mode. Switch to `DAILY` mode via the Action button when gaming without a cooler.
- **Hardware Protection**: Battery, BMS, charger, USB, and hardware emergency thermal shutdown zones are strictly protected to keep fast charging and critical failsafes intact.

---

## ✦ Credits & Source

- **Developer**: [Rama-X2 (Rama Armytha)](https://github.com/Rama-X2)
- **Source Code**: [GitHub Repository](https://github.com/Rama-X2/thermal-breaker-miyabi-core)
- **Downloads**: [GitHub Releases](https://github.com/Rama-X2/thermal-breaker-miyabi-core/releases)
- **Issues & Feedback**: [GitHub Issues](https://github.com/Rama-X2/thermal-breaker-miyabi-core/issues)
