# Realme 5 Pro (RMX1971) PixelOS 17 Patches & Manifest

Automated local manifest management and legacy device (LineageOS-LD) compatibility patches for building **PixelOS 17** (Android 17 / cp2a) on the **Realme 5 Pro (RMX1971)**.

---

## Repository Structure

```
rmx1971-pos-patches/
|-- local_manifests/
|   \-- rmx1971.xml          # Local manifest (Device, Vendor, Kernel, HALs, Clang, Keys)
|-- patches/
|   |-- build_make/          # Envsetup host cross-build check for missing mingw32
|   |   \-- 0001-envsetup-Only-enable-Windows-cross-build-if-mingw32-.patch
|   |-- build_soong/         # Linker fix to exclude libwinpthread from header libraries
|   |   \-- 0001-cc-linker-Do-not-add-libwinpthread-to-header-only-li.patch
|   |-- frameworks_base/     # DT2W + microphone permission patch
|   |   \-- 0001-DT2W-mic-permission-patch.patch
|   |-- frameworks_native/   # SurfaceFlinger latch_unsignaled & surface disconnect gen
|   |   |-- 0001-SF-Restore-debug.sf.latch_unsignaled-sysprop.patch
|   |   |-- 0002-SF-change-LatchUnsignaledConfig-property-precedence.patch
|   |   \-- 0003-Surface-Preserve-generation-number-across-disconnect.patch
|   |-- hardware_interfaces/ # Remove generic multihal in favor of device-specific HAL
|   |   \-- 0001-sensors-Remove-generic-2.0-multihal-in-favor-of-devi.patch
|   |-- system_bpf/          # Legacy kernel <4.15 map/prog bounds & no-bpf fallback
|   |   |-- 0001-bpfloader-map-names-are-only-valid-on-4.15.patch
|   |   |-- 0002-bpfloader-prog-names-are-only-valid-on-4.15.patch
|   |   |-- 0003-Support-no-bpf-usecase.patch
|   |   \-- 0004-Prepare-for-the-future-making-bpfloader.rs-fails-all.patch
|   |-- system_core/         # Fastbootd v1 USB descriptors & session keyring reverts
|   |   |-- 0001-RESTRICT-AUTOMERGE-fastbootd-usb-fallback-to-v1-desc.patch
|   |   |-- 0002-RESTRICT-AUTOMERGE-fastbootd-hacks-for-legacy.patch
|   |   |-- 0003-RESTRICT-AUTOMERGE-Revert-init-remove-session-keyrin.patch
|   |   \-- 0004-RESTRICT-AUTOMERGE-Revert-Remove-libkeyutils.patch
|   |-- system_netd/         # No-BPF support & cgroup/bpf non-abort
|   |   |-- 0001-Support-no-bpf-usecase.patch
|   |   \-- 0002-Don-t-abort-in-case-of-cgroup-bpf-setup-fail-since-s.patch
|   |-- system_security/     # Keystore2 backend retry on slow boot
|   |   \-- 0001-keystore2-Wait-for-the-backend-instead-of-aborting.patch
|   |-- system_sepolicy/     # Kernel <5.10 BPF context, recovery genfs & network_stack
|   |   |-- 0001-sepolicy-Allow-kernel-5.10-that-doesn-t-support-BPF-.patch
|   |   |-- 0002-sepolicy-Include-versioned-genfs-labels-in-recovery.patch
|   |   |-- 0003-sepolicy-Allow-servicemanager-to-send-callbacks-to-u.patch
|   |   \-- 0004-sepolicy-Exempt-network_stack-from-fs_bpf-neverallow.patch
|   |-- system_vold/         # Wrapped keys without metadata & session keyring reverts
|   |   |-- 0001-Revert-vold-remove-session-keyring-workaround-for-ol.patch
|   |   |-- 0002-vold-Allow-deletion-of-symlink.patch
|   |   \-- 0003-vold-Support-wrapped-keys-without-metadata-partition.patch
|   \-- vendor_lineage/      # LineageOS-LD legacy kernel build rules & sbox bypass
|       |-- 0001-vendor_lineage-Import-LineageOS-LD-legacy-kernel-bui.patch
|       \-- 0002-soong-generator-Disable-sbox-sandboxing-for-lineage_.patch
|-- apply_patches.sh         # All-in-one automation script (manifest + sync + patches)
|-- rmx1971.xml              # Standalone copy of local manifest
\-- README.md
```

---

## Quick Start: Restoring on Bare PixelOS Sources

To set up a fresh PixelOS tree for RMX1971:

### 1. Initialize and Sync Bare PixelOS
```bash
repo init -u https://github.com/PixelOS-AOSP/manifest -b fourteen  # (or seventeen when ready)
```

### 2. Run the Patch & Manifest Applicator
```bash
# Clone this patches repository
git clone https://github.com/gaurav-paul9/RMX1971-patches.git

# Run the applicator pointing to your ROM root directory
bash RMX1971-patches/apply_patches.sh /path/to/pos
```

**What `apply_patches.sh` automatically does:**
1. Installs `rmx1971.xml` into `.repo/local_manifests/rmx1971.xml`.
2. Syncs device, vendor, kernel, CAF HALs, toolchains, and private keys.
3. Applies all 25 compatibility patches across 9 core repositories.
4. Performs idempotent pre-flight checks (skips already applied patches).

### 3. Build PixelOS
```bash
cd /path/to/pos
source build/envsetup.sh
lunch custom_RMX1971-cp2a-userdebug
m pixelos
```

---

## Script Options

```bash
# Apply manifest and patches without syncing (useful if you already synced)
bash apply_patches.sh /path/to/pos --no-sync

# Sync only (copy manifest and sync repos without applying patches)
bash apply_patches.sh /path/to/pos --sync-only

# Sync the entire ROM source tree instead of only manifest trees
bash apply_patches.sh /path/to/pos --sync-all
```

---

## Repositories Defined in rmx1971.xml

| Project Path | Remote / Repo | Revision | Purpose |
| :--- | :--- | :--- | :--- |
| `device/realme/RMX1971` | `gaurav-paul9/device_realme_RMX1971` | `seventeen` | Device Tree (rebased on kaderbava A17 base with PixelOS bringup) |
| `vendor/realme/RMX1971` | `kaderbava/vendor_realme_RMX1971` (GitLab) | `17` | Vendor proprietary blobs |
| `kernel/realme/sdm710` | `kaderbava/android_kernel_realme_sdm710` | `17-bpf` | Kernel source (BPF 5.10 backport + Simple LMK) |
| `device/realme/RMX1921` | `kaderbava/device_realme_RMX1921` | `lineage-24.0` | Common Realme SDM710 device dependencies |
| `vendor/lineage-priv/keys` | `gaurav-paul9/android_vendor_lineage-priv_keys` | `master` | Private signing keys |
| `hardware/qcom/audio` | `kaderbava/android_hardware_qcom_audio` | `lineage-24.0` | Qualcomm Audio HAL |
| `hardware/qcom/sdm845/display` | `kaderbava/android_hardware_qcom_sdm845_display` | `lineage-24.0` | Qualcomm SDM845 Display HAL |
| `hardware/qcom/sdm845/gps` | `kaderbava/android_hardware_qcom_sdm845_gps` | `lineage-24.0` | Qualcomm SDM845 GPS HAL |
| `hardware/lineage/compat` | `kaderbava/android_hardware_lineage_compat` | `lineage-24.0` | Lineage compat library |
| `device/qcom/sepolicy_vndr/legacy-um` | `kaderbava/android_device_qcom_sepolicy_vndr` | `lineage-24.0-legacy-um` | Vendor sepolicy |
| `prebuilts/clang/host/linux-x86/clang-proton` | `kdrag0n/proton-clang` | `master` | Proton Clang toolchain |
| `hardware/qcom-caf/sdm845/*` | LineageOS CAF HALs | `lineage-23.2-caf-sdm845` | Audio / Display / Media CAF HALs |

---

## Logs

All patch executions produce detailed logs in the `logs/` directory:
- `logs/apply_<TIMESTAMP>.log`: Full execution output.
- `logs/results_<TIMESTAMP>.txt`: Machine-readable execution status (`APPLIED`, `SKIPPED`, `FAILED`).
