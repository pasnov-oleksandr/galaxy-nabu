#!/usr/bin/env bash
set -euo pipefail

EXT_DIR="$1"
SRC_SPEC="$2"     # os-oneui9:base-lineage24
REP_DIR="$3"
OUT="$(realpath -m "$4")"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/common_functions.sh"
load_deviceinfo
ROOT_DIR="$(repo_root)"

for cmd in mkfs.erofs dump.erofs lpmake stat; do
  command -v "$cmd" >/dev/null || { echo "Missing tool: $cmd" >&2; exit 1; }
done

GROUP_A="${deviceinfo_super_group_a:-super_group_a}"
GROUP_B="${deviceinfo_super_group_b:-super_group_b}"
META_SIZE="${deviceinfo_super_metadata_size:-65536}"
META_SLOTS="${deviceinfo_super_metadata_slots:-2}"
SUPER_SIZE="${deviceinfo_super_partition_size:-9126805504}"
COMP="${deviceinfo_erofs_compression:-lz4hc,9}"

mkdir -p "$REP_DIR" "$(dirname "$OUT")"

IFS=':' read -r -a SRC_DIRS <<< "$SRC_SPEC"
find_src_img() {
  local name="$1" d
  for d in "${SRC_DIRS[@]}"; do
    if [ -f "$d/${name}.img" ]; then
      echo "$d/${name}.img"
      return 0
    fi
  done
  return 1
}

TOTAL_SIZE=0
LP_ARGS=()

pack_part() {
  local part="$1"
  local base_name="${part%_a}"
  local src_img out_img fc_file uuid size
  src_img="$(find_src_img "$part")" || { echo "Missing original ${part}.img in ${SRC_SPEC}" >&2; exit 1; }
  out_img="${REP_DIR}/${part}.img"
  fc_file="${ROOT_DIR}/fc/${base_name}.fc"

  uuid="$(dump.erofs "$src_img" 2>/dev/null | awk '/Filesystem UUID:/ { print $3 }')"
  local erofs_args=(-z "$COMP" -T 0)
  [ -n "$uuid" ] && erofs_args+=(-U "$uuid")
  [ -f "$fc_file" ] && erofs_args+=(--file-contexts="$fc_file")

  print_info "mkfs.erofs -> ${part}.img (UUID=${uuid:-auto})"
  mkfs.erofs "${erofs_args[@]}" "$out_img" "${EXT_DIR}/${part}" >/dev/null

  size="$(stat -c%s "$out_img")"
  TOTAL_SIZE=$((TOTAL_SIZE + size))
  LP_ARGS+=(
    --partition "${part}:readonly:${size}:${GROUP_A}"
    --image "${part}=${out_img}"
    --partition "${base_name}_b:readonly:0:${GROUP_B}"
  )
}

for part in system_a system_ext_a product_a vendor_a odm_a; do
  pack_part "$part"
done

MAX_GROUP=$((SUPER_SIZE - 4194304))
if [ "$TOTAL_SIZE" -gt "$MAX_GROUP" ]; then
  echo "Total partition size (${TOTAL_SIZE} B) exceeds super limit (${MAX_GROUP} B)" >&2
  exit 1
fi

lpmake \
  --metadata-size "$META_SIZE" \
  --metadata-slots "$META_SLOTS" \
  --super-name super \
  --device "super:${SUPER_SIZE}" \
  --group "${GROUP_A}:${MAX_GROUP}" \
  --group "${GROUP_B}:${MAX_GROUP}" \
  "${LP_ARGS[@]}" \
  --sparse \
  --output "$OUT"

print_header "Built ${OUT} ($(du -h "$OUT" | cut -f1))"
