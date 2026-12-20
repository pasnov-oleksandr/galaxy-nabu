#!/usr/bin/env bash
set -euo pipefail

OS_DIR="$1"
BASE_DIR="$2"
EXT_DIR="$3"

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common_functions.sh"
load_deviceinfo

command -v extract.erofs >/dev/null || { echo "Missing extract.erofs" >&2; exit 1; }
mkdir -p "$EXT_DIR"

unpack_one() {
  local src_img="$1" part="$2"
  local dst_dir="${EXT_DIR}/${part}"
  rm -rf "$dst_dir"
  mkdir -p "$dst_dir"
  print_info "extract.erofs: ${part}.img -> ${dst_dir}"
  extract.erofs -i "$src_img" -o "$dst_dir" -x >/dev/null
}

for part in system_a system_ext_a product_a; do
  unpack_one "${OS_DIR}/${part}.img" "$part"
done

for part in vendor_a odm_a; do
  unpack_one "${BASE_DIR}/${part}.img" "$part"
done

print_header "Unpacked OS + BASE partitions into ${EXT_DIR}"
