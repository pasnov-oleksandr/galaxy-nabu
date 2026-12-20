#!/usr/bin/env bash
set -euo pipefail

EXT_DIR="${1:-/git/nabu-oneui/workdir/extracted}"

# a) Usuniecie xgsi-usb.rc, zeby nie psul konfiguracji ADB/USB
rm -f "${EXT_DIR}/system_a/system/etc/init/xgsi-usb.rc"

# b) ro.adb.secure=0 w system_a oraz vendor_a
for f in \
  "${EXT_DIR}/vendor_a/default.prop" \
  "${EXT_DIR}/vendor_a/build.prop" \
  "${EXT_DIR}/vendor_a/etc/build.prop" \
  "${EXT_DIR}/system_a/system/build.prop"; do
  [ -f "$f" ] && sed -i 's/^ro\.adb\.secure=.*/ro.adb.secure=0/' "$f"
done

SP="${EXT_DIR}/system_a/system/build.prop"
if [ -f "$SP" ]; then
  grep -q '^ro\.adb\.secure=' "$SP" || echo 'ro.adb.secure=0' >> "$SP"
  sed -i -E '/^(ro\.control_privapp_permissions|ro\.zygote|ro\.dalvik\.vm\.enable_uffd_gc|dalvik\.vm\.usap_pool_enabled|persist\.sys\.usap_pool_enabled|persist\.sys\.disable_rescue|debug\.sf\.latch_unsignaled|debug\.sf\.disable_backpressure|ro\.carrier|ro\.radio\.noril|persist\.radio\.noril|ro\.telephony\.default_network)=/d' "$SP"
  cat << 'PROP_BOOT' >> "$SP"
# === ZGODNOSC Z VENDOREM LINEAGEOS 24.0 (64-BIT) ===
ro.zygote=zygote64
# === STABILNY START SYSTEM_SERVER / ZYGOTE / SF (z HyperOS + dzialajacego XGSI) ===
ro.control_privapp_permissions=disable
ro.dalvik.vm.enable_uffd_gc=false
dalvik.vm.usap_pool_enabled=false
persist.sys.usap_pool_enabled=false
persist.sys.disable_rescue=true
debug.sf.latch_unsignaled=1
# === WIFI-ONLY TABLET ===
ro.carrier=wifi-only
ro.radio.noril=yes
persist.radio.noril=yes
ro.telephony.default_network=0
PROP_BOOT
fi

# c) Wyczysc enable_uffd_gc w product_a i system_ext_a
for PPROP in "${EXT_DIR}/product_a/etc/build.prop" "${EXT_DIR}/system_ext_a/etc/build.prop"; do
  [ -f "$PPROP" ] && sed -i -E '/^ro\.dalvik\.vm\.enable_uffd_gc=/d' "$PPROP"
done

# d) Blokada aktualizacji APEX (z dzialajacego buildu)
mkdir -p "${EXT_DIR}/system_a/system/etc/init"
cat << 'RC_NO_UPD' > "${EXT_DIR}/system_a/system/etc/init/nabu_block_apex_updates.rc"
on post-fs-data
    exec - root root -- /system/bin/rm -rf /data/apex/active /data/apex/sessions /data/apex/decompressed
    mkdir /data/apex/active 0000 root root
    mkdir /data/apex/sessions 0000 root root
RC_NO_UPD
chmod 0644 "${EXT_DIR}/system_a/system/etc/init/nabu_block_apex_updates.rc"
