# Realme 5 Pro (RMX1971) PixelOS 17 Patches & Manifest

Automated local manifest management and compatibility patches for building **PixelOS 17** (Android 17 / lineage-24.0 base) on the **Realme 5 Pro (RMX1971)**.

## 📁 Repository Structure

```
rmx1971-pos-patches/
├── local_manifests/
│   └── rmx1971.xml          # Local manifest with all A17 trees, HALs, Clang & keys
├── patches/
│   ├── frameworks_base/     # DT2W + microphone permission patch
│   │   └── 0001-DT2W-mic-permission-patch.patch
│   ├── hardware_interfaces/ # Multihal conflict removal
│   │   └── 0001-remove-sensors-2.0-multihal.patch
│   └── vendor_lineage/      # Sbox bypass & host ldflags fix for kernel headers
│       └── 0001-fix-kernel-headers-generation-and-host-ldflags.patch
├── apply_patches.sh         # All-in-one automation script
└── README.md
```

---

## 🚀 Quick Start

Run the automated script and pass your ROM source path (or run directly from inside the ROM root):

```bash
# From within the patches directory:
bash apply_patches.sh /path/to/pos

# Or from inside your ROM root directory:
bash /path/to/rmx1971-pos-patches/apply_patches.sh .
```

### What `apply_patches.sh` Does:
1. **Installs Local Manifest**: Copies `rmx1971.xml` to `<ROM_ROOT>/.repo/local_manifests/rmx1971.xml`.
2. **Syncs Trees**: Automatically extracts projects from `rmx1971.xml` and runs a clean, parallel `repo sync`.
3. **Applies Compatibility Patches**:
   - `frameworks/base`: Applies double-tap-to-wake & mic permission patch.
   - `vendor/lineage`: Fixes kernel headers generation sandbox (`generator.go` sbox bypass) and compiler-rt flags on host sysroot.
   - `hardware/interfaces`: Resolves duplicate sensors 2.0 service conflict with device tree sensors HAL.
4. **Idempotent Checks**: Pre-verifies whether each patch is already applied to prevent duplicate commits or conflicts.

---

## ⚙️ Advanced Options

```bash
# Skip repository sync (manifest install & patch application only)
bash apply_patches.sh /path/to/pos --no-sync

# Sync only (copy manifest and sync trees without applying patches)
bash apply_patches.sh /path/to/pos --sync-only

# Sync the entire ROM source tree instead of only manifest trees
bash apply_patches.sh /path/to/pos --sync-all
```

---

## 🛠️ Included Repositories in `rmx1971.xml`

| Project Path | Remote / Repo | Revision | Purpose |
| :--- | :--- | :--- | :--- |
| `device/realme/RMX1971` | `gaurav-paul9/device_realme_RMX1971` | `seventeen` | Device Tree (rebased on kaderbava A17 base with PixelOS bringup) |
| `vendor/realme/RMX1971` | `kaderbava/vendor_realme_RMX1971` (GitLab) | `17` | Vendor proprietary blobs |
| `kernel/realme/sdm710` | `kaderbava/android_kernel_realme_sdm710` | `17-bpf-r5p` | Kernel source (BPF + R5P) |
| `device/realme/RMX1921` | `kaderbava/device_realme_RMX1921` | `lineage-24.0` | Common Realme SDM710 device dependencies |
| `vendor/lineage-priv/keys`| `gaurav-paul9/android_vendor_lineage-priv_keys` | `master` | Private signing keys |
| `hardware/qcom/audio` | `kaderbava/android_hardware_qcom_audio` | `lineage-24.0` | Qualcomm Audio HAL |
| `hardware/qcom/sdm845/display` | `kaderbava/android_hardware_qcom_sdm845_display` | `lineage-24.0` | Qualcomm SDM845 Display HAL |
| `hardware/qcom/sdm845/gps` | `kaderbava/android_hardware_qcom_sdm845_gps` | `lineage-24.0` | Qualcomm SDM845 GPS HAL |
| `hardware/lineage/compat` | `kaderbava/android_hardware_lineage_compat` | `lineage-24.0` | Lineage compat library |
| `device/qcom/sepolicy_vndr/legacy-um` | `kaderbava/android_device_qcom_sepolicy_vndr` | `lineage-24.0-legacy-um` | Vendor sepolicy |
| `prebuilts/clang/host/linux-x86/clang-proton` | `kdrag0n/proton-clang` | `master` | Proton Clang toolchain |
| `hardware/qcom-caf/sdm845/*` | LineageOS CAF HALs | `lineage-23.2-caf-sdm845` | Audio / Display / Media CAF HALs |

---

## 📝 Logs

All patch executions produce detailed logs in the `logs/` directory:
- `logs/apply_<TIMESTAMP>.log`: Full execution output.
- `logs/results_<TIMESTAMP>.txt`: Machine-readable execution status (`APPLIED`, `SKIPPED`, `FAILED`).
