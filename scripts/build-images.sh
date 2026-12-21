#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/common_functions.sh"
load_deviceinfo

ROOT_DIR="$(repo_root)"
PACKAGES_DIR="${PACKAGES_DIR:-${packages_dir:-${ROOT_DIR}/packages}}"
WORK_DIR="${WORK_DIR:-${work_dir:-${ROOT_DIR}/out/work}}"
OUT_DIR="${OUT_DIR:-${out_dir:-${ROOT_DIR}/out}}"
KERNEL_OUT="${deviceinfo_kernel_out_dir:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." KERNEL_OUT="${deviceinfo_kernel_out_dir:-/git/nabu-ack/out}"KERNEL_OUT="${deviceinfo_kernel_out_dir:-/git/nabu-ack/out}" pwd)/nabu-ack/out}"

DRY_RUN="false"
ONLY_BOOT="false"
ONLY_SUPER="false"
KEEP_WORK="false"

for arg in "$@"; do
  case "$arg" in
    --dry-run)    DRY_RUN="true" ;;
    --only-boot)  ONLY_BOOT="true" ;;
    --only-super) ONLY_SUPER="true" ;;
    --keep-work)  KEEP_WORK="true" ;;
    -h|--help)
      echo "Usage: ./scripts/build-images.sh [--dry-run] [--only-boot] [--only-super] [--keep-work]"
      exit 0
      ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

cleanup_work() {
  if [ "$DRY_RUN" != "true" ] && [ "$KEEP_WORK" != "true" ] && [ -d "$WORK_DIR" ]; then
    echo "=== [CLEANUP] Removing $WORK_DIR ==="
    rm -rf "$WORK_DIR"
  fi
}
trap cleanup_work EXIT

run_step() {
  local label="$1"
  shift
  echo "=== [$label] ==="
  if [ "$DRY_RUN" = "true" ]; then
    echo "[DRY-RUN] $*"
  else
    "$@"
  fi
}

mkdir -p "$PACKAGES_DIR" "$WORK_DIR" "$OUT_DIR"

# 1. Pre-flight consistency check
run_step "1/8 CHECK REPOS" "${SCRIPT_DIR}/debug/check_repos.sh"

# 2. Download missing source archives from config/sources.env
run_step "2/8 FETCH PACKAGES" "${SCRIPT_DIR}/fetch-sources.sh" "$PACKAGES_DIR"

# 3. Unpack .zip sources into ephemeral WORK_DIR
run_step "3/8 UNPACK SOURCES" "${SCRIPT_DIR}/unpack-sources.sh" "$PACKAGES_DIR" "$WORK_DIR"

BASE_WORK="${WORK_DIR}/base-lineage24"
OS_WORK="${WORK_DIR}/os-oneui9"
EXT_DIR="${WORK_DIR}/extracted"
REP_DIR="${WORK_DIR}/repacked"

# 4. Boot & DTBO (always from nabu-ack kernel out)
if [ "$ONLY_SUPER" != "true" ]; then
  if [ -n "${deviceinfo_dtbo:-}" ]; then
    run_step "4a/8 MAKE DTBO" "${SCRIPT_DIR}/make-dtboimage.sh" "$WORK_DIR" "$KERNEL_OUT" "${OUT_DIR}/dtbo.img"
  elif [ -f "${BASE_WORK}/dtbo.img" ]; then
    print_info "4a/8 DTBO: deviceinfo_dtbo unset, copying prebuilt LineageOS dtbo.img"
    cp -f "${BASE_WORK}/dtbo.img" "${OUT_DIR}/dtbo.img"
  else
    print_error "Neither deviceinfo_dtbo nor ${BASE_WORK}/dtbo.img found"
    exit 1
  fi
  run_step "4b/8 MAKE BOOT" "${SCRIPT_DIR}/make-bootimage.sh" "$WORK_DIR" "$KERNEL_OUT" "${BASE_WORK}/boot.lineage.img" "${OUT_DIR}/boot.img" "${WORK_DIR}/modules"
fi

# 5-7. Unpack EROFS -> Apply critical boot patches -> Repack EROFS + lpmake super.img
if [ "$ONLY_BOOT" != "true" ]; then
  run_step "5/8 UNPACK PARTITIONS" "${SCRIPT_DIR}/unpack-partitions.sh" "$OS_WORK" "$BASE_WORK" "$EXT_DIR"
  run_step "6/8 APPLY PATCHES" "${SCRIPT_DIR}/apply-patches.sh" "$EXT_DIR"
  run_step "7/8 MAKE SUPER" "${SCRIPT_DIR}/make-superimage.sh" "$EXT_DIR" "${OS_WORK}:${BASE_WORK}" "$REP_DIR" "${OUT_DIR}/super.img"
  if [ -f "${OUT_DIR}/boot.img" ] && [ -x "${SCRIPT_DIR}/make-flashable-zip.sh" ]; then
    run_step "7b/8 MAKE FLASHABLE ZIP" "${SCRIPT_DIR}/make-flashable-zip.sh" "$OUT_DIR" "${VERSION_TAG:-$(date +%Y%m%d)}"
  fi
fi

# 8. Checksums & artifact summary
run_step "8/8 CHECK ARTIFACTS" "${SCRIPT_DIR}/debug/check_artifacts.sh" "$OUT_DIR"

echo ""
echo "=== FLOW COMPLETE -> $OUT_DIR ==="
