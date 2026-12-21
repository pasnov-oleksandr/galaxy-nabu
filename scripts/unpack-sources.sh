#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/common_functions.sh"
load_deviceinfo

ROOT_DIR="$(repo_root)"
PACKAGES_DIR="${1:-${packages_dir:-${ROOT_DIR}/packages}}"
WORK_DIR="${2:-${work_dir:-${ROOT_DIR}/out/work}}"

BASE_WORK="${WORK_DIR}/base-lineage24"
OS_WORK="${WORK_DIR}/os-oneui9"
TMP_EXT="${WORK_DIR}/.tmp_unpack"

rm -rf "$BASE_WORK" "$OS_WORK" "$TMP_EXT"
mkdir -p "$BASE_WORK" "$OS_WORK" "$TMP_EXT"

source "${ROOT_DIR}/config/sources.env"
LINEAGE_ZIP="${PACKAGES_DIR}/${LINEAGE_ZIP_NAME}"
XGSI_ZIP="${PACKAGES_DIR}/${XGSI_ZIP_NAME}"

[ -f "$LINEAGE_ZIP" ] || { echo "Missing $LINEAGE_ZIP" >&2; exit 1; }
[ -f "$XGSI_ZIP" ]    || { echo "Missing $XGSI_ZIP" >&2; exit 1; }

# 1. LineageOS 24.0 base (payload.bin -> base-lineage24/)
print_info "Unpacking LineageOS payload from $(basename "$LINEAGE_ZIP") -> ${BASE_WORK}"
if unzip -l "$LINEAGE_ZIP" | grep -q "payload.bin"; then
  unzip -q -o "$LINEAGE_ZIP" payload.bin -d "$TMP_EXT"
  DUMPER="$(command -v payload-dumper-go || command -v payload_dumper || true)"
  [ -n "$DUMPER" ] || { echo "payload-dumper-go not found in PATH" >&2; exit 1; }
  mkdir -p "${TMP_EXT}/imgs"
  if [[ "$DUMPER" == *"payload-dumper-go"* ]]; then
    "$DUMPER" -o "${TMP_EXT}/imgs" "${TMP_EXT}/payload.bin"
  else
    "$DUMPER" --out "${TMP_EXT}/imgs" "${TMP_EXT}/payload.bin"
  fi
  SRC_IMGS="${TMP_EXT}/imgs"
else
  unzip -q -o "$LINEAGE_ZIP" "*.img" -d "$TMP_EXT"
  SRC_IMGS="$TMP_EXT"
fi

[ -f "${SRC_IMGS}/boot.img" ]          && mv -f "${SRC_IMGS}/boot.img"          "${BASE_WORK}/boot.lineage.img"
[ -f "${SRC_IMGS}/vendor.img" ]        && mv -f "${SRC_IMGS}/vendor.img"        "${BASE_WORK}/vendor_a.img"
[ -f "${SRC_IMGS}/odm.img" ]           && mv -f "${SRC_IMGS}/odm.img"           "${BASE_WORK}/odm_a.img"
[ -f "${SRC_IMGS}/dtbo.img" ]          && mv -f "${SRC_IMGS}/dtbo.img"          "${BASE_WORK}/dtbo.img"
[ -f "${SRC_IMGS}/vendor_boot.img" ]   && mv -f "${SRC_IMGS}/vendor_boot.img"   "${BASE_WORK}/vendor_boot.img"
[ -f "${SRC_IMGS}/vbmeta_system.img" ] && mv -f "${SRC_IMGS}/vbmeta_system.img" "${BASE_WORK}/vbmeta_system.img"
[ -f "${SRC_IMGS}/system_ext.img" ]    && mv -f "${SRC_IMGS}/system_ext.img"    "${OS_WORK}/system_ext_a.img"
[ -f "${SRC_IMGS}/product.img" ]       && mv -f "${SRC_IMGS}/product.img"       "${OS_WORK}/product_a.img"

# 2. One UI / EROFS images -> os-oneui9/
print_info "Unpacking One UI EROFS images from $(basename "$XGSI_ZIP") -> ${OS_WORK}"
unzip -q -o "$XGSI_ZIP" -d "$OS_WORK"
if [ -f "${OS_WORK}/system.img" ] && [ ! -f "${OS_WORK}/system_a.img" ]; then
  mv -f "${OS_WORK}/system.img" "${OS_WORK}/system_a.img"
fi

rm -rf "$TMP_EXT"
print_header "Sources unpacked into ${BASE_WORK} and ${OS_WORK}"
