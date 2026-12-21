#!/usr/bin/env bash
set -euo pipefail

OUT_DIR="${1:-}"
VERSION_TAG="${2:-$(date +%Y%m%d)}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/common_functions.sh"
load_deviceinfo

ROOT_DIR="$(repo_root)"
OUT_DIR="${OUT_DIR:-${ROOT_DIR}/out}"
BASE_DIR="${BASE_DIR:-${ROOT_DIR}/out/work/base-lineage24}"

for tool in zip sha256sum; do
  command -v "$tool" >/dev/null 2>&1 || { print_error "Missing required tool: $tool"; exit 1; }
done

print_header "Building flashable Recovery ZIP (${VERSION_TAG}) [gts-verify safe mode]"

ZIP_WORK="$(mktemp -d)"
trap 'rm -rf "$ZIP_WORK"' EXIT

mkdir -p "${ZIP_WORK}/META-INF/com/google/android" "${ZIP_WORK}/images"

[ -f "${OUT_DIR}/super.img" ] || { print_error "Missing ${OUT_DIR}/super.img"; exit 1; }
[ -f "${OUT_DIR}/boot.img" ]  || { print_error "Missing ${OUT_DIR}/boot.img"; exit 1; }

cp -f "${OUT_DIR}/super.img" "${ZIP_WORK}/images/super.img"
cp -f "${OUT_DIR}/boot.img"  "${ZIP_WORK}/images/boot.img"

for opt in dtbo.img vbmeta_system.img vendor_boot.img; do
  if [ -f "${OUT_DIR}/${opt}" ]; then
    cp -f "${OUT_DIR}/${opt}" "${ZIP_WORK}/images/${opt}"
  elif [ -f "${BASE_DIR}/${opt}" ]; then
    cp -f "${BASE_DIR}/${opt}" "${ZIP_WORK}/images/${opt}"
  fi
done

(cd "${ZIP_WORK}/images" && sha256sum *.img > SHA256SUMS)

cat > "${ZIP_WORK}/META-INF/com/google/android/update-binary" << 'UB_EOF'
#!/sbin/sh
OUTFD="$2"
ZIPFILE="$3"

ui_print() { echo "ui_print $1" > "/proc/self/fd/${OUTFD}"; echo "ui_print" > "/proc/self/fd/${OUTFD}"; }
abort()    { ui_print "[ERROR] $1"; rm -rf "$WORK"; exit 1; }

WORK="/tmp/oneui_nabu_flash"
rm -rf "$WORK"
mkdir -p "$WORK"

ui_print "========================================="
ui_print " One UI 9.0 for Xiaomi Pad 5 (nabu)"
ui_print " Platform: LineageOS 24.0 Mainline"
ui_print "========================================="

# 1. Device assert
DEV1="$(getprop ro.product.device)"
DEV2="$(getprop ro.build.product)"
if [ "$DEV1" != "nabu" ] && [ "$DEV2" != "nabu" ]; then
  abort "E3004: This package is for nabu; detected: ${DEV1:-unknown} / ${DEV2:-unknown}"
fi

SLOT="$(getprop ro.boot.slot_suffix)"
[ -z "$SLOT" ] && SLOT="_a"
ui_print "- Device: nabu | Active slot: ${SLOT}"

BYNAME="/dev/block/bootdevice/by-name"
[ -d "$BYNAME" ] || BYNAME="/dev/block/by-name"

# 2. AVB check in vbmeta (flags 2 or 3 = verification disabled)
check_vbmeta() {
  local vbdev="$1"
  [ -e "$vbdev" ] || return 0
  local header
  header=$(od -An -v -tu1 -N256 "$vbdev" 2>/dev/null) || return 1
  set -- $header
  [ "$#" -eq 256 ] || return 1
  [ "$1 $2 $3 $4" = "65 86 66 48" ] || return 1
  shift 4
  [ "$1 $2 $3 $4" = "0 0 0 1" ] || return 1
  shift 116
  [ "$1 $2 $3" = "0 0 0" ] || return 1
  [ "$4" -eq 2 ] || [ "$4" -eq 3 ]
}

VBMETA_DEV="${BYNAME}/vbmeta${SLOT}"
[ -e "$VBMETA_DEV" ] || VBMETA_DEV="${BYNAME}/vbmeta"
ui_print "- Checking AVB (${VBMETA_DEV})..."
check_vbmeta "$VBMETA_DEV" || abort "VBMETA verification must be disabled (flags 2 or 3). Flash vbmeta with --disable-verity --disable-verification."

ui_print "- Unpacking images..."
unzip -o "$ZIPFILE" "images/*" -d "$WORK" >/dev/null || abort "Failed to unpack images from ZIP"

ui_print "- Verifying SHA256 inside package..."
(cd "${WORK}/images" && sha256sum -c SHA256SUMS) || abort "SHA256 mismatch inside ZIP! Aborting."

# 3. Raw flash + readback SHA256 verification
flash_raw_verify() {
  local img="$1" target="$2"
  local name size want got
  name="$(basename "$img")"
  [ -e "$target" ] || abort "Target partition not found: $target"
  size=$(stat -c %s "$img")
  ui_print "- Flashing: ${name} -> $(basename "$target") (${size} B)"
  dd if="$img" of="$target" bs=1M conv=fsync 2>/dev/null || abort "Write error: $target"
  want=$(sha256sum "$img" | cut -d' ' -f1)
  got=$(head -c "$size" "$target" | sha256sum | cut -d' ' -f1)
  [ "$want" = "$got" ] || abort "E3001: Readback SHA256 mismatch for ${name}!"
  ui_print "  [OK] Readback SHA256 verified (${name})"
}

SUPER_IMG="${WORK}/images/super.img"
SUPER_DEV="${BYNAME}/super"
[ -e "$SUPER_DEV" ] || abort "Target super partition not found: $SUPER_DEV"
if command -v simg2img >/dev/null 2>&1 && [ "$(od -An -tx1 -N4 "$SUPER_IMG" | tr -d ' \n')" = "3aff26ed" ]; then
  ui_print "- Flashing (sparse): super.img -> super"
  simg2img "$SUPER_IMG" "$SUPER_DEV" || abort "simg2img failed -> super"
else
  ui_print "- Flashing (raw): super.img -> super"
  dd if="$SUPER_IMG" of="$SUPER_DEV" bs=4M conv=fsync 2>/dev/null || abort "Write error: super"
fi

flash_raw_verify "${WORK}/images/boot.img" "${BYNAME}/boot${SLOT}"
[ -f "${WORK}/images/vendor_boot.img" ]   && flash_raw_verify "${WORK}/images/vendor_boot.img" "${BYNAME}/vendor_boot${SLOT}"
[ -f "${WORK}/images/dtbo.img" ]          && flash_raw_verify "${WORK}/images/dtbo.img" "${BYNAME}/dtbo${SLOT}"
[ -f "${WORK}/images/vbmeta_system.img" ] && flash_raw_verify "${WORK}/images/vbmeta_system.img" "${BYNAME}/vbmeta_system${SLOT}"

sync
rm -rf "$WORK"
ui_print "========================================="
ui_print " DONE! Perform Format Data if switching ROMs."
ui_print "========================================="
exit 0
UB_EOF

echo "# Dummy updater-script (logic is in update-binary)" > "${ZIP_WORK}/META-INF/com/google/android/updater-script"
chmod +x "${ZIP_WORK}/META-INF/com/google/android/update-binary"

OUT_ZIP="${OUT_DIR}/OneUI-${deviceinfo_codename:-nabu}-${VERSION_TAG}.zip"
rm -f "$OUT_ZIP"
(cd "$ZIP_WORK" && zip -1 -r "$OUT_ZIP" META-INF images)

print_info "Flashable Recovery ZIP ready: ${OUT_ZIP} ($(du -h "$OUT_ZIP" | cut -f1))"
