# Realme 5 Pro (RMX1971) PixelOS 17 Manifest & Patches

Local manifest and minimal patch set for building **PixelOS 17** (`custom_RMX1971-cp2a-userdebug`) on **Realme 5 Pro (RMX1971)**.

---

## Architecture

- **Device / Vendor / Kernel / HALs**: Tracked directly from `gaurav-paul9/device_realme_RMX1971` (`seventeen`), `kaderbava/vendor_realme_RMX1971`, `kaderbava/android_kernel_realme_sdm710` (`17-bpf-r5p`), `kaderbava`, `LineageOS-LD`, and `LineageOS`.
- **Forked POS Repos on `gaurav-paul9`** (tracked in `local_manifests/rmx1971.xml`):
  - `frameworks/av` -> `gaurav-paul9/frameworks_av` (`pos-17`)
  - `frameworks/native` -> `gaurav-paul9/frameworks_native` (`pos-17`)
  - `kernel/configs` -> `gaurav-paul9/pos_kernel_configs` (`seventeen`)
  - `packages/modules/Connectivity` -> `gaurav-paul9/android_packages_modules_Connectivity` (`seventeen`)
  - `system/bpf` -> `gaurav-paul9/pos_system_bpf` (`seventeen`)
  - `system/extras` -> `gaurav-paul9/pos_system_extras` (`seventeen`)
  - `system/netd` -> `gaurav-paul9/pos_system_netd` (`seventeen`)
  - `system/security` -> `gaurav-paul9/pos_system_security` (`seventeen`)
  - `system/vold` -> `gaurav-paul9/pos_system_vold` (`seventeen`)
- **Patch Set (`patches/`)**:
  - `frameworks/base` (1 DT2W mic fix patch, kept as patch to avoid mirroring the 7.3 GiB repo)
  - `build/make`, `hardware/interfaces`, `packages/modules/Wifi`, `system/core`, `system/sepolicy`, `vendor/lineage` (44 commits exported cleanly on top of PixelOS `seventeen`)

---

## Quick Start

```bash
# 1. Initialize and sync base PixelOS 17 sources
repo init -u https://github.com/PixelOS-AOSP/android_manifest -b seventeen --git-lfs
repo sync -c -j$(nproc --all) --force-sync --no-clone-bundle --no-tags

# 2. Clone this repository and apply manifest + remaining patches
git clone https://github.com/gaurav-paul9/RMX1971-patches.git
bash RMX1971-patches/apply_patches.sh /path/to/pos

# 3. Build PixelOS
cd /path/to/pos
source build/envsetup.sh
lunch custom_RMX1971-cp2a-userdebug
m pixelos
```
