#!/usr/bin/env bash
set -euo pipefail
EXT_DIR="${1:-/git/nabu-oneui/workdir/extracted}"
for p in "${EXT_DIR}/system_a/system/build.prop" "${EXT_DIR}/vendor_a/build.prop" "${EXT_DIR}/vendor_a/default.prop" "${EXT_DIR}/odm_a/etc/build.prop"; do
  [ -f "$p" ] || continue
  sed -i -E 's/^ro\.zygote=.*/ro.zygote=zygote64/' "$p"
  sed -i -E 's/^ro\.product\.cpu\.abilist=.*/ro.product.cpu.abilist=arm64-v8a/' "$p"
  sed -i -E 's/^ro\.system\.product\.cpu\.abilist=.*/ro.system.product.cpu.abilist=arm64-v8a/' "$p"
  sed -i -E 's/^ro\.vendor\.product\.cpu\.abilist=.*/ro.vendor.product.cpu.abilist=arm64-v8a/' "$p"
  sed -i -E 's/^ro\.product\.cpu\.abilist32=.*/ro.product.cpu.abilist32=/' "$p"
  sed -i -E 's/^ro\.system\.product\.cpu\.abilist32=.*/ro.system.product.cpu.abilist32=/' "$p"
  sed -i -E 's/^ro\.vendor\.product\.cpu\.abilist32=.*/ro.vendor.product.cpu.abilist32=/' "$p"
done
