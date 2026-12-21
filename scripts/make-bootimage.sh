#!/usr/bin/env bash
set -euo pipefail

WORK_DIR="${1:-}"
KERNEL_OUT="${2:-${deviceinfo_kernel_out_dir:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." KERNEL_OUT="${2:-/git/nabu-ack/out}"KERNEL_OUT="${2:-/git/nabu-ack/out}" pwd)/nabu-ack/out}}"
BASE_BOOT="${3:-}"
OUT_IMG="${4:-}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/common_functions.sh"
load_deviceinfo

ROOT_DIR="$(repo_root)"
WORK_DIR="${WORK_DIR:-${ROOT_DIR}/out/work}"
OUT_IMG="${OUT_IMG:-${ROOT_DIR}/out/boot.img}"
OUT_DIR="$(dirname "$OUT_IMG")"
BASE_DIR="$(dirname "$BASE_BOOT")"
PREBUILT_KERNEL="${KERNEL_OUT}/arch/arm64/boot/Image"
PREBUILT_DTB="${KERNEL_OUT}/arch/arm64/boot/dts/qcom/sm8150-xiaomi-nabu.dtb"

mkdir -p "$OUT_DIR" "$WORK_DIR"

[ -f "$BASE_BOOT" ] || { print_error "Missing base boot image: $BASE_BOOT"; exit 1; }
print_header "Building $(basename "$OUT_IMG") (custom_kernel=${deviceinfo_use_custom_kernel:-true})"

MKBOOT_DIR="${WORK_DIR}/mkbootimg"
if [ ! -f "${MKBOOT_DIR}/unpack_bootimg.py" ]; then
  print_info "Cloning platform/system/tools/mkbootimg -> ${MKBOOT_DIR}"
  git clone -q --depth 1 https://android.googlesource.com/platform/system/tools/mkbootimg "$MKBOOT_DIR"
fi

TMP_BOOT="$(mktemp -d)"
trap 'rm -rf "$TMP_BOOT"' EXIT

python3 "${MKBOOT_DIR}/unpack_bootimg.py" \
  --boot_img "$BASE_BOOT" \
  --out "${TMP_BOOT}/unpacked" \
  --format=mkbootimg > "${TMP_BOOT}/args.txt"

# Ensure androidboot.selinux=permissive in cmdline (required for One UI on LineageOS vendor)
if ! grep -q "androidboot.selinux=permissive" "${TMP_BOOT}/args.txt"; then
  sed -i "s|--cmdline '|--cmdline 'androidboot.selinux=permissive |" "${TMP_BOOT}/args.txt"
fi

if [ "${deviceinfo_use_custom_kernel:-true}" = "true" ] && [ -f "$PREBUILT_KERNEL" ]; then
  PREBUILT_KERNEL_GZ="${KERNEL_OUT}/arch/arm64/boot/Image.gz"
  if [ -f "$PREBUILT_KERNEL_GZ" ]; then
    print_info "Replacing kernel with prebuilt gzipped image: ${PREBUILT_KERNEL_GZ}"
    cp -f "$PREBUILT_KERNEL_GZ" "${TMP_BOOT}/unpacked/kernel"
  else
    print_info "Replacing kernel with prebuilt: ${PREBUILT_KERNEL}"
    cp -f "$PREBUILT_KERNEL" "${TMP_BOOT}/unpacked/kernel"
  fi
  [ -f "${TMP_BOOT}/unpacked/dtb" ] && [ -f "$PREBUILT_DTB" ] && cp -f "$PREBUILT_DTB" "${TMP_BOOT}/unpacked/dtb"
else
  print_info "Keeping original kernel from $(basename "$BASE_BOOT")"
fi

# ABL safety check for nabu: kernel + ramdisk <= 48 MB (50331648 B)
K_SZ=$(stat -c %s "${TMP_BOOT}/unpacked/kernel" 2>/dev/null || echo 0)
R_SZ=$(stat -c %s "${TMP_BOOT}/unpacked/ramdisk" 2>/dev/null || echo 0)
SUM_SZ=$((K_SZ + R_SZ))
ABL_LIMIT=50331648
print_info "kernel+ramdisk size: $((SUM_SZ / 1024 / 1024)) MB (${SUM_SZ} B / ABL limit 48 MB)"
if [ "$SUM_SZ" -gt "$ABL_LIMIT" ]; then
  print_info "kernel+ramdisk exceeds 48 MB; compressing kernel with gzip -9..."
  gzip -9 -c "${TMP_BOOT}/unpacked/kernel" > "${TMP_BOOT}/unpacked/kernel.gz"
  mv -f "${TMP_BOOT}/unpacked/kernel.gz" "${TMP_BOOT}/unpacked/kernel"
  K_SZ=$(stat -c %s "${TMP_BOOT}/unpacked/kernel")
  SUM_SZ=$((K_SZ + R_SZ))
  print_info "New kernel+ramdisk size: $((SUM_SZ / 1024 / 1024)) MB (${SUM_SZ} B / ABL limit 48 MB)"
  if [ "$SUM_SZ" -gt "$ABL_LIMIT" ]; then
    print_error "Exceeded nabu 48 MB ABL limit even after gzip -9! Trim .config."
    exit 1
  fi
fi

eval python3 "${MKBOOT_DIR}/mkbootimg.py" $(cat "${TMP_BOOT}/args.txt") --output "$OUT_IMG"
truncate -s "$(stat -c %s "$BASE_BOOT")" "$OUT_IMG"

for opt in dtbo.img vbmeta_system.img vendor_boot.img; do
  [ -f "${BASE_DIR}/${opt}" ] && [ ! -f "${OUT_DIR}/${opt}" ] && cp -f "${BASE_DIR}/${opt}" "${OUT_DIR}/${opt}"
done

print_info "Built ${OUT_IMG} ($(stat -c %s "$OUT_IMG") B)"
