#!/bin/bash
set -e

SYSTEM="$(realpath "${1}")"
PARTS_SPEC="${2}"
OUT="$(realpath -m "${3}")"

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common_functions.sh"
load_deviceinfo

if [ -z "$deviceinfo_super_partition_size" ]; then
    echo "deviceinfo_super_partition_size is not set" 1>&2
    exit 1
fi

LPMAKE="${LPMAKE:-lpmake}"
if ! command -v "$LPMAKE" > /dev/null; then
    echo "lpmake not found in PATH" 1>&2
    exit 1
fi

GROUP="${deviceinfo_super_partition_group:-super_group_a}"
STOCK="${deviceinfo_super_stock_partitions:-system_ext_a product_a vendor_a odm_a}"

IFS=':' read -r -a PARTS_DIRS <<< "$PARTS_SPEC"

find_part_img() {
    local name="$1"
    local d
    for d in "${PARTS_DIRS[@]}"; do
        if [ -f "$d/$name.img" ]; then
            echo "$d/$name.img"
            return 0
        fi
    done
    return 1
}

TOTAL=0
LPARGS=()
add_partition() {
    local name="$1" img="$2" size
    size=$(stat -c '%s' "$img")
    TOTAL=$((TOTAL + size))
    LPARGS+=(--partition "$name:readonly:$size:$GROUP" --image "$name=$img")
}

add_partition system_a "$SYSTEM"
for name in $STOCK; do
    if img="$(find_part_img "$name")"; then
        add_partition "$name" "$img"
    else
        echo "missing $name.img in: $PARTS_SPEC" 1>&2
        exit 1
    fi
done

"$LPMAKE" \
    --metadata-size "${deviceinfo_super_metadata_size:-65536}" \
    --metadata-slots "${deviceinfo_super_metadata_slots:-2}" \
    --super-name super \
    --device "super:${deviceinfo_super_partition_size}" \
    --group "$GROUP:$TOTAL" \
    "${LPARGS[@]}" \
    --output "$OUT"
