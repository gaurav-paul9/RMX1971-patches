# Realme 5 Pro (RMX1971) PixelOS 17 Manifest & Patches

Structured after `kaderbava/local_manifests` (`17-infinity`), adapted cleanly for **PixelOS 17** (`custom_RMX1971-cp2a-userdebug`).

---

## Repository Strategy

- **Direct Unforked / Zero-Diff Repos** (tracked directly from `kaderbava`, `LineageOS-LD`, `LineageOS`, `kdrag0n`, `gaurav-paul9` in `local_manifests/rmx1971.xml`):
  - `device/realme/RMX1971` (`gaurav-paul9/device_realme_RMX1971` `seventeen`)
  - `vendor/realme/RMX1971` (`kaderbava/vendor_realme_RMX1971` `17`, GitLab)
  - `kernel/realme/sdm710` (`kaderbava/android_kernel_realme_sdm710` `17-bpf-r5p`)
  - `system/bpf`, `system/extras`, `system/security`, `packages/modules/DnsResolver`, `device/lineage/sepolicy`, `vendor/qcom/opensource/power` (`LineageOS-LD` `lineage-24.0`)
  - `hardware/lineage/compat`, `device/qcom/sepolicy_vndr/legacy-um`, `hardware/qcom/{audio,sdm845/display,sdm845/gps}` (`kaderbava`)
  - `hardware/qcom-caf/sdm845/{audio,display,media}`, GCC 4.9 toolchains, `proton-clang`, and `vendor/lineage-priv/keys`
- **Multi-Commit POS Forks on `gaurav-paul9`** (tracked in `local_manifests/rmx1971.xml`):
  - `frameworks/av` → `pos_frameworks_av` (`seventeen`, 15 commits)
  - `hardware/interfaces` → `pos_hardware_interfaces` (`seventeen`, 10 commits)
  - `kernel/configs` → `pos_kernel_configs` (`seventeen`, 5 commits)
  - `packages/modules/Connectivity` → `android_packages_modules_Connectivity` (`seventeen`, 12 commits)
  - `system/core` → `pos_system_core` (`seventeen`, 12 commits)
  - `system/sepolicy` → `pos_system_sepolicy` (`seventeen`, 15 commits)
  - `system/vold` → `pos_system_vold` (`seventeen`, 4 commits)
- **Minimal Patches (`patches/`)** (1–7 commits on top of PixelOS to avoid unnecessary repo forks):
  - `frameworks/base` (1 patch: DT2W mic mute fix)
  - `vendor/lineage` (1 patch: restore GCC kernel build support)
  - `system/netd` (2 patches: no-bpf + cgroup/bpf non-abort)
  - `build/make` (3 patches: VNDK 28/29/30 sepolicy compat, legacy build props, squashfs image size)
  - `frameworks/native` (7 patches: Surface generation, latch_unsignaled, disable_backpressure, gpuservice BPF check, SensorService, QCOM YUV)

---

## Quick Start

```bash
# 1. Initialize and sync base PixelOS 17 sources
repo init -u https://github.com/PixelOS-AOSP/android_manifest -b seventeen --git-lfs
repo sync -c -j$(nproc --all) --force-sync --no-clone-bundle --no-tags

# 2. Clone this repository and run setup
git clone https://github.com/gaurav-paul9/RMX1971-patches.git
bash RMX1971-patches/apply_patches.sh /path/to/pos

# 3. Build PixelOS
cd /path/to/pos
source build/envsetup.sh
lunch custom_RMX1971-cp2a-userdebug
m pixelos
```
