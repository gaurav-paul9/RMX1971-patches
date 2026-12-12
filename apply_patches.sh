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

    # Ensure git identity exists so git am / commit never fail on fresh machines
    if [ -z "$(git config --get user.name 2>/dev/null)" ]; then
        git config --global user.name "gaurav-paul9"
    fi
    if [ -z "$(git config --get user.email 2>/dev/null)" ]; then
        git config --global user.email "gaurav-paul9@users.noreply.github.com"
    fi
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

    # Extract project and extend-project paths from rmx1971.xml
    while IFS= read -r path; do
        if [ -n "$path" ]; then
            trees+=("$path")
        fi
    done < <(grep -E '<(project|extend-project) ' "$manifest_file" | grep -o 'path="[^"]*"' | sed 's/path="//;s/"//' | sort -u)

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
    GIT_TERMINAL_PROMPT=0 repo sync -c -j$cores --force-sync --no-clone-bundle --no-tags "${trees[@]}"
    local sync_ret=$?
    cd - > /dev/null

    # Ensure private signing keys repo is cloned cleanly if repo sync lacked credentials
    if [ ! -f "$ROM_ROOT/vendor/lineage-priv/keys/releasekey.pk8" ]; then
        if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
            log "${CYAN}  Cloning private keys repo via gh CLI...${NC}"
            rm -rf "$ROM_ROOT/vendor/lineage-priv/keys"
            gh repo clone gaurav-paul9/android_vendor_lineage-priv_keys "$ROM_ROOT/vendor/lineage-priv/keys" || true
        else
            log "${YELLOW}  [!] Private keys missing at vendor/lineage-priv/keys (authenticate git or 'gh auth login' and re-run).${NC}"
        fi
    fi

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

    # 1. Reverse apply check (exact match: changes already present in tree)
    if git apply --reverse --check "$patch_file" 2>/dev/null; then
        cd - > /dev/null 2>/dev/null
        return 0
    fi
    
    # 2. Check if normalized commit subject already exists in recent git log
    local subject=$(grep "^Subject:" "$patch_file" | head -1 | sed -E 's/^Subject:[[:space:]]*//; s/^\[PATCH[^]]*\][[:space:]]*//; s/^\[RESTRICT AUTOMERGE\][[:space:]]*//; s/^[[:space:]]*//' | cut -c1-45)
    if [ -n "$subject" ] && git --no-pager log -60 --format=%s 2>/dev/null | grep -Fq "$subject"; then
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
        local subject=$(grep "^Subject:" "$patch_file" | head -1 | sed -E 's/^Subject:[[:space:]]*//; s/^\[PATCH[^]]*\][[:space:]]*//')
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
        local subject=$(grep "^Subject:" "$patch_file" | head -1 | sed -E 's/^Subject:[[:space:]]*//; s/^\[PATCH[^]]*\][[:space:]]*//')
        if [ -z "$subject" ]; then
            subject="Applied $patch_name"
        fi
        git commit -m "$subject" 2>/dev/null || true
        cd - > /dev/null 2>/dev/null
        return 0
    fi
    
    cd - > /dev/null 2>/dev/null
    return 2
}

#  PATCH QUEUE ======================================================
# Format: "target_repo_path|relative_patch_path|description"
declare -a PATCH_QUEUE=(
    "frameworks/base|patches/frameworks_base/0001-DT2W-mic-permission-patch.patch|DT2W + mic permission patch"
    "vendor/lineage|patches/vendor_lineage/0001-kernel-Restore-GCC-support.patch|kernel: Restore GCC support."
    "build/make|patches/build_make/0001-Include-vndk-v28-v29-and-v30-sepolicy-support.patch|Include vndk v28, v29 and v30 sepolicy support"
    "build/make|patches/build_make/0002-build-Fix-reading-build-props-on-devices-with-legacy.patch|build: Fix reading build props on devices with legacy"
    "build/make|patches/build_make/0003-build_image-get-squashfs-partition-size-from-image-s.patch|build_image: get squashfs partition size from image size"
    "system/netd|patches/system_netd/0001-Don-t-abort-in-case-of-cgroup-bpf-setup-fail-since-s.patch|Don't abort in case of cgroup/bpf setup fail, since some"
    "system/netd|patches/system_netd/0002-Support-no-bpf-usecase.patch|Support no-bpf usecase"
    "frameworks/native|patches/frameworks_native/0001-Surface-Preserve-generation-number-across-disconnect.patch|Surface: Preserve generation number across disconnect"
    "frameworks/native|patches/frameworks_native/0002-SF-Restore-debug.sf.latch_unsignaled-sysprop.patch|SF: Restore debug.sf.latch_unsignaled sysprop"
    "frameworks/native|patches/frameworks_native/0003-SF-change-LatchUnsignaledConfig-property-precedence.patch|SF: change LatchUnsignaledConfig property precedence"
    "frameworks/native|patches/frameworks_native/0004-SF-Bring-back-support-for-disabling-backpressure-pro.patch|SF: Bring back support for disabling backpressure"
    "frameworks/native|patches/frameworks_native/0005-gpuservice-Validate-BPF-map-structures-before-initia.patch|gpuservice: Validate BPF map structures before"
    "frameworks/native|patches/frameworks_native/0006-SensorService-avoid-errors-for-unavailable-Binder-fr.patch|SensorService: avoid errors for unavailable Binder freeze"
    "frameworks/native|patches/frameworks_native/0007-nativewindow-Recognize-Qualcomm-vendor-YUV-formats-i.patch|nativewindow: Recognize Qualcomm vendor YUV formats in"
)

# == Tree Cleanups ====================================================
cleanup_conflicting_dirs() {
    local multihal_dir="$ROM_ROOT/hardware/interfaces/sensors/2.0/multihal"
    if [ -d "$multihal_dir" ]; then
        log "${CYAN}  Removing conflicting hardware/interfaces/sensors/2.0/multihal...${NC}"
        rm -rf "$multihal_dir"
        if [ -d "$ROM_ROOT/hardware/interfaces/.git" ]; then
            git -C "$ROM_ROOT/hardware/interfaces" add -A sensors/2.0/multihal 2>/dev/null || true
            git -C "$ROM_ROOT/hardware/interfaces" commit -m "sensors: Remove generic 2.0 multihal in favor of device HAL" >/dev/null 2>&1 || true
        fi
        log "    ${GREEN}[OK] REMOVED${NC} : hardware/interfaces/sensors/2.0/multihal"
    else
        log "    ${YELLOW}[-] OK${NC}       : hardware/interfaces/sensors/2.0/multihal already removed"
    fi
}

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

    cleanup_conflicting_dirs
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
