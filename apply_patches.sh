#!/bin/bash
# ==============================================================================
# RMX1971 PixelOS 17 (Android 17) Setup & Patch Applicator
# ==============================================================================
# Automates:
#  1. Installing local_manifests (rmx1971.xml) into the ROM source tree
#  2. Syncing required trees (device, kernel, vendor, HALs, clang, keys)
#  3. Applying required device and compatibility patches cleanly
#
# Usage:
#   bash apply_patches.sh [ROM_ROOT] [OPTIONS]
#
# Options:
#   --no-sync     Skip repo sync and only apply manifest + patches
#   --sync-only   Only copy manifest and sync repos, do not apply patches
#   --sync-all    Run repo sync for all projects instead of only manifest trees
#   --help, -h    Show this help message
# ==============================================================================
set +e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATCH_DIR="$SCRIPT_DIR"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
BOLD='\033[1m'
NC='\033[0m'

# Parse arguments
ROM_ROOT=""
DO_SYNC=true
SYNC_ALL=false
DO_PATCHES=true

for arg in "$@"; do
    case "$arg" in
        --no-sync)
            DO_SYNC=false
            ;;
        --sync-only)
            DO_PATCHES=false
            ;;
        --sync-all)
            SYNC_ALL=true
            ;;
        --help|-h)
            echo -e "${BOLD}Usage:${NC} bash apply_patches.sh [ROM_ROOT] [--no-sync | --sync-only | --sync-all]"
            exit 0
            ;;
        *)
            if [ -z "$ROM_ROOT" ]; then
                ROM_ROOT="$arg"
            fi
            ;;
    esac
done

# Auto-detect ROM root if not supplied
if [ -z "$ROM_ROOT" ]; then
    if [ -d ".repo" ]; then
        ROM_ROOT="."
    elif [ -d "/serverhive1/gauravpaul1/pos/.repo" ]; then
        ROM_ROOT="/serverhive1/gauravpaul1/pos"
    else
        ROM_ROOT="."
    fi
fi

# Resolve absolute path for ROM_ROOT
if [ -d "$ROM_ROOT" ]; then
    ROM_ROOT="$(cd "$ROM_ROOT" && pwd)"
fi

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
LOGS_DIR="$PATCH_DIR/logs"
LOG_FILE="$LOGS_DIR/apply_$TIMESTAMP.log"
RESULT_FILE="$LOGS_DIR/results_$TIMESTAMP.txt"
mkdir -p "$LOGS_DIR"

TOTAL=0; APPLIED=0; SKIPPED=0; FAILED=0

log() { echo -e "$1" | tee -a "$LOG_FILE"; }
result() { echo "$1" >> "$RESULT_FILE"; }

print_header() {
    log ""
    log "${BOLD}${BLUE}+==================================================================+${NC}"
    log "${BOLD}${BLUE}|     Realme 5 Pro (RMX1971) PixelOS 17 Patch & Sync Manager       |${NC}"
    log "${BOLD}${BLUE}+==================================================================+${NC}"
    log ""
    log "  Source Dir : $PATCH_DIR"
    log "  ROM Root   : $ROM_ROOT"
    log "  Date       : $(date)"
    log "  Log File   : $LOG_FILE"
    log ""
}

print_progress() {
    local current=$1
    local total=$2
    local name=$3
    local pct=$((current * 100 / total))
    local filled=$((pct / 2))
    local empty=$((50 - filled))
    local bar=$(printf "%${filled}s" | tr ' ' '#')$(printf "%${empty}s" | tr ' ' '-')
    log "${CYAN}  [$bar] $pct%  ($current/$total)  $name${NC}"
}

# == Validate ROM directory =============================
check_rom_root() {
    if [ ! -d "$ROM_ROOT/.repo" ]; then
        log "${RED}[ERROR] '$ROM_ROOT' is not a valid Android repo source root (missing .repo directory).${NC}"
        log "${YELLOW}Please specify the path: bash apply_patches.sh /path/to/rom_root${NC}"
        exit 1
    fi
    log "${GREEN}[OK] Valid Android repo tree detected at:${NC} $ROM_ROOT"
}

# == Manifest Installation =============================
install_manifest() {
    log ""
    log "${BOLD}${CYAN}== Phase 1: Installing Local Manifest =============================${NC}"
    
    local manifest_src=""
    if [ -f "$PATCH_DIR/local_manifests/rmx1971.xml" ]; then
        manifest_src="$PATCH_DIR/local_manifests/rmx1971.xml"
    elif [ -f "$PATCH_DIR/rmx1971.xml" ]; then
        manifest_src="$PATCH_DIR/rmx1971.xml"
    fi

    if [ -z "$manifest_src" ]; then
        log "${RED}[ERROR] rmx1971.xml not found in $PATCH_DIR or $PATCH_DIR/local_manifests/${NC}"
        exit 1
    fi

    local target_manifest_dir="$ROM_ROOT/.repo/local_manifests"
    mkdir -p "$target_manifest_dir"
    local target_manifest="$target_manifest_dir/rmx1971.xml"

    cp -f "$manifest_src" "$target_manifest"
    log "${GREEN}  [OK] Manifest installed:${NC} $target_manifest"
}

# == Sync Local Manifest Repos =============================
sync_manifest_trees() {
    if [ "$DO_SYNC" = false ]; then
        log ""
        log "${YELLOW}== Phase 2: Repository Sync skipped (--no-sync specified) ${NC}"
        return 0
    fi

    log ""
    log "${BOLD}${CYAN}== Phase 2: Syncing Local Manifest Trees ===========================${NC}"
    
    local manifest_file="$ROM_ROOT/.repo/local_manifests/rmx1971.xml"
    local trees=()

    if [ "$SYNC_ALL" = true ]; then
        log "${YELLOW}  Syncing entire ROM source tree...${NC}"
        cd "$ROM_ROOT"
        local cores=$(nproc --all 2>/dev/null || echo 4)
        repo sync -c -j$cores --force-sync --no-clone-bundle --no-tags
        cd - > /dev/null
        return 0
    fi

    # Extract all project paths from rmx1971.xml
    while IFS= read -r path; do
        if [ -n "$path" ]; then
            trees+=("$path")
        fi
    done < <(grep -o 'path="[^"]*"' "$manifest_file" | sed 's/path="//;s/"//' | sort -u)

    if [ ${#trees[@]} -eq 0 ]; then
        log "${YELLOW}  No project paths extracted from manifest. Running standard repo sync...${NC}"
        cd "$ROM_ROOT"
        repo sync -c -j$(nproc --all 2>/dev/null || echo 4) --force-sync --no-clone-bundle --no-tags
        cd - > /dev/null
        return 0
    fi

    log "  Projects to sync (${#trees[@]} total):"
    for t in "${trees[@]}"; do
        log "    * $t"
    done

    cd "$ROM_ROOT"
    local cores=$(nproc --all 2>/dev/null || echo 4)
    log "${CYAN}  Running: repo sync on $cores cores for manifest projects...${NC}"
    repo sync -c -j$cores --force-sync --no-clone-bundle --no-tags "${trees[@]}"
    local sync_ret=$?
    cd - > /dev/null

    if [ $sync_ret -eq 0 ]; then
        log "${GREEN}  [OK] Manifest projects synced successfully!${NC}"
    else
        log "${YELLOW}  [!] Repo sync finished with exit code $sync_ret. Continuing with patch step...${NC}"
    fi
}

# == Patch verification check =============================
is_patch_applied() {
    local repo_path="$1"
    local patch_file="$2"
    local rel_repo="$3"
    
    if [ ! -d "$repo_path" ]; then
        return 1
    fi
    
    cd "$repo_path" 2>/dev/null || return 1
    
    # 1. Special check for hardware/interfaces sensors multihal deletion
    if [ "$rel_repo" = "hardware/interfaces" ]; then
        if [ ! -d "sensors/2.0/multihal" ]; then
            cd - > /dev/null 2>/dev/null
            return 0
        fi
    fi

    # 2. Reverse apply check (exact match: changes already present in tree)
    if git apply --reverse --check "$patch_file" 2>/dev/null; then
        cd - > /dev/null 2>/dev/null
        return 0
    fi
    
    # 3. Check if commit subject already exists in git log
    local subject=$(grep "^Subject:" "$patch_file" | head -1 | sed 's/^Subject: \[PATCH[^]]*\] //' | sed 's/\[RESTRICT AUTOMERGE\] //' | sed 's/^[ ]*//' | cut -c1-30)
    if [ -n "$subject" ] && git --no-pager log -30 --oneline 2>/dev/null | grep -Fq "$subject"; then
        cd - > /dev/null 2>/dev/null
        return 0
    fi
    
    cd - > /dev/null 2>/dev/null
    return 1
}

# == Apply patch ======================================================
apply_patch() {
    local repo_path="$1"
    local patch_file="$2"
    local rel_repo="$3"
    local patch_name=$(basename "$patch_file")
    
    cd "$repo_path" 2>/dev/null || return 2
    
    # Ensure no lingering git am sessions
    git am --abort 2>/dev/null || true
    
    # 1. Try git am with keep-cr
    if git am --keep-cr "$patch_file" 2>/dev/null; then
        cd - > /dev/null 2>/dev/null
        return 0
    fi
    git am --abort 2>/dev/null || true
    
    # 2. Try git apply --3way
    if git apply --3way "$patch_file" 2>/dev/null; then
        git add -A
        local subject=$(grep "^Subject:" "$patch_file" | head -1 | sed 's/^Subject: \[PATCH[^]]*\] //')
        if [ -z "$subject" ]; then
            subject="Applied $patch_name"
        fi
        git commit -m "$subject" 2>/dev/null || true
        cd - > /dev/null 2>/dev/null
        return 0
    fi
    
    # 3. Try git apply --whitespace=fix
    if git apply --whitespace=fix "$patch_file" 2>/dev/null; then
        git add -A
        local subject=$(grep "^Subject:" "$patch_file" | head -1 | sed 's/^Subject: \[PATCH[^]]*\] //')
        if [ -z "$subject" ]; then
            subject="Applied $patch_name"
        fi
        git commit -m "$subject" 2>/dev/null || true
        cd - > /dev/null 2>/dev/null
        return 0
    fi

    # 4. Fallback for delete-only directory patches (like sensors/2.0/multihal)
    if [ "$rel_repo" = "hardware/interfaces" ] && [[ "$patch_name" == *"multihal"* ]]; then
        if [ -d "sensors/2.0/multihal" ]; then
            rm -rf sensors/2.0/multihal
            git add -A sensors/2.0/multihal
            git commit -m "sensors: Remove default 2.0 multihal in favor of device HAL" 2>/dev/null || true
            cd - > /dev/null 2>/dev/null
            return 0
        fi
    fi
    
    cd - > /dev/null 2>/dev/null
    return 2
}

#  PATCH QUEUE ======================================================
# Format: "target_repo_path|relative_patch_path|description"
declare -a PATCH_QUEUE=(
    "build/make|patches/build_make/0001-envsetup-Only-enable-Windows-cross-build-if-mingw32-.patch|Envsetup: Only enable Windows cross-build if mingw32 is present"
    "build/soong|patches/build_soong/0001-cc-linker-Do-not-add-libwinpthread-to-header-only-li.patch|Soong: Do not add libwinpthread to header-only libraries"
    "frameworks/base|patches/frameworks_base/0001-DT2W-mic-permission-patch.patch|DT2W + mic permission patch"
    "vendor/lineage|patches/vendor_lineage/0001-vendor_lineage-Import-LineageOS-LD-legacy-kernel-bui.patch|LineageOS-LD legacy kernel build rules and OpenSSL 3.0 fix"
    "vendor/lineage|patches/vendor_lineage/0002-soong-generator-Disable-sbox-sandboxing-for-lineage_.patch|Soong generator: Disable sbox sandboxing for kernel headers"
    "system/sepolicy|patches/system_sepolicy/0001-sepolicy-Allow-kernel-5.10-that-doesn-t-support-BPF-.patch|Sepolicy: Allow kernel <5.10 without BPF file context"
    "system/sepolicy|patches/system_sepolicy/0002-sepolicy-Include-versioned-genfs-labels-in-recovery.patch|Sepolicy: Include versioned genfs labels in recovery"
    "system/sepolicy|patches/system_sepolicy/0003-sepolicy-Allow-servicemanager-to-send-callbacks-to-u.patch|Sepolicy: Allow servicemanager to send callbacks to usbd"
    "system/sepolicy|patches/system_sepolicy/0004-sepolicy-Exempt-network_stack-from-fs_bpf-neverallow.patch|Sepolicy: Exempt network_stack from fs_bpf neverallow"
    "system/core|patches/system_core/0001-RESTRICT-AUTOMERGE-fastbootd-usb-fallback-to-v1-desc.patch|Fastbootd: Fallback to v1 USB descriptors"
    "system/core|patches/system_core/0002-RESTRICT-AUTOMERGE-fastbootd-hacks-for-legacy.patch|Fastbootd: Hacks for legacy devices"
    "system/core|patches/system_core/0003-RESTRICT-AUTOMERGE-Revert-init-remove-session-keyrin.patch|Init: Revert remove session keyring workaround"
    "system/core|patches/system_core/0004-RESTRICT-AUTOMERGE-Revert-Remove-libkeyutils.patch|Core: Revert remove libkeyutils"
    "system/vold|patches/system_vold/0001-Revert-vold-remove-session-keyring-workaround-for-ol.patch|Vold: Revert remove session keyring workaround"
    "system/vold|patches/system_vold/0002-vold-Allow-deletion-of-symlink.patch|Vold: Allow deletion of symlink"
    "system/vold|patches/system_vold/0003-vold-Support-wrapped-keys-without-metadata-partition.patch|Vold: Support wrapped keys without metadata partition"
    "system/netd|patches/system_netd/0001-Support-no-bpf-usecase.patch|Netd: Support no-bpf usecase"
    "system/netd|patches/system_netd/0002-Don-t-abort-in-case-of-cgroup-bpf-setup-fail-since-s.patch|Netd: Don't abort on cgroup/bpf setup failure"
    "system/bpf|patches/system_bpf/0001-bpfloader-map-names-are-only-valid-on-4.15.patch|Bpf: Map names bounds for kernel <4.15"
    "system/bpf|patches/system_bpf/0002-bpfloader-prog-names-are-only-valid-on-4.15.patch|Bpf: Prog names bounds for kernel <4.15"
    "system/bpf|patches/system_bpf/0003-Support-no-bpf-usecase.patch|Bpf: Support no-bpf usecase"
    "system/bpf|patches/system_bpf/0004-Prepare-for-the-future-making-bpfloader.rs-fails-all.patch|Bpf: Make bpfloader.rs non-panic on failures"
    "frameworks/native|patches/frameworks_native/0001-SF-Restore-debug.sf.latch_unsignaled-sysprop.patch|SF: Restore debug.sf.latch_unsignaled sysprop"
    "frameworks/native|patches/frameworks_native/0002-SF-change-LatchUnsignaledConfig-property-precedence.patch|SF: Change LatchUnsignaledConfig property precedence"
    "frameworks/native|patches/frameworks_native/0003-Surface-Preserve-generation-number-across-disconnect.patch|Surface: Preserve generation number across disconnect"
    "hardware/interfaces|patches/hardware_interfaces/0001-sensors-Remove-generic-2.0-multihal-in-favor-of-devi.patch|Sensors: Remove generic 2.0 multihal in favor of device HAL"
    "system/security|patches/system_security/0001-keystore2-Wait-for-the-backend-instead-of-aborting.patch|Security: Wait for keystore2 backend instead of aborting"
)

# == Main Patch Processing =============================
process_patches() {
    if [ "$DO_PATCHES" = false ]; then
        log ""
        log "${YELLOW}== Phase 3: Patch application skipped (--sync-only specified) ${NC}"
        return 0
    fi

    log ""
    log "${BOLD}${CYAN}== Phase 3: Applying Compatibility Patches =========================${NC}"
    log ""

    TOTAL=${#PATCH_QUEUE[@]}
    local count=0

    for item in "${PATCH_QUEUE[@]}"; do
        count=$((count + 1))
        IFS='|' read -r target_repo patch_rel_path description <<< "$item"
        local patch_file="$PATCH_DIR/$patch_rel_path"
        local full_repo_path="$ROM_ROOT/$target_repo"
        local patch_name=$(basename "$patch_rel_path")

        print_progress $count $TOTAL "$description"

        if [ ! -d "$full_repo_path" ]; then
            log "    ${RED}[X] FAILED${NC} : Target repo '$target_repo' not found in $ROM_ROOT"
            result "FAILED|$target_repo|$patch_name|Target repository not found"
            FAILED=$((FAILED + 1))
            continue
        fi

        if [ ! -f "$patch_file" ]; then
            log "    ${RED}[X] FAILED${NC} : Patch file '$patch_rel_path' not found in $PATCH_DIR"
            result "FAILED|$target_repo|$patch_name|Patch file missing"
            FAILED=$((FAILED + 1))
            continue
        fi

        # Pre-flight check
        if is_patch_applied "$full_repo_path" "$patch_file" "$target_repo"; then
            log "    ${YELLOW}[-] SKIPPED${NC} : Already applied"
            result "SKIPPED|$target_repo|$patch_name|Already applied"
            SKIPPED=$((SKIPPED + 1))
            continue
        fi

        # Apply
        apply_patch "$full_repo_path" "$patch_file" "$target_repo"
        local res=$?

        if [ $res -eq 0 ]; then
            log "    ${GREEN}[OK] APPLIED${NC} : $description"
            result "APPLIED|$target_repo|$patch_name|Applied successfully"
            APPLIED=$((APPLIED + 1))
        else
            log "    ${RED}[X] FAILED${NC}  : Failed to apply ($patch_name)"
            result "FAILED|$target_repo|$patch_name|Patch conflict or error"
            FAILED=$((FAILED + 1))
        fi
    done
}

print_summary() {
    log ""
    log "${BOLD}${BLUE}+==================================================================+${NC}"
    log "${BOLD}${BLUE}|                          SUMMARY                                 |${NC}"
    log "${BOLD}${BLUE}+==================================================================+${NC}"
    printf "|  ${BOLD}%-15s${NC} : %-44s|\n" "Total Patches" "$TOTAL" | tee -a "$LOG_FILE"
    printf "|  ${GREEN}%-15s${NC} : %-44s|\n" "Applied" "$APPLIED" | tee -a "$LOG_FILE"
    printf "|  ${YELLOW}%-15s${NC} : %-44s|\n" "Already Applied" "$SKIPPED" | tee -a "$LOG_FILE"
    printf "|  ${RED}%-15s${NC} : %-44s|\n" "Failed" "$FAILED" | tee -a "$LOG_FILE"
    log "${BOLD}${BLUE}+==================================================================+${NC}"
    log ""
    log "  Full Log : $LOG_FILE"
    log "  Results  : $RESULT_FILE"
    log ""
    if [ $FAILED -gt 0 ]; then
        log "${RED}Some patches failed to apply. Please check the log file above.${NC}"
        return 1
    else
        log "${GREEN}All operations completed successfully! Ready to build.${NC}"
        return 0
    fi
}

# == Execute ==========================================================
print_header
check_rom_root
install_manifest
sync_manifest_trees
process_patches
print_summary
exit $?
