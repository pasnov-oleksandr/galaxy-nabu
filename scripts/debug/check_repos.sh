#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GALAXY="${GALAXY_DIR:-$(cd "${SCRIPT_DIR}/../.." && pwd)}"
KERNEL_OUT="${KERNEL_OUT:-$(cd "${GALAXY}/.." && pwd)/nabu-ack/out}"

OK=0; WARN=0; ERR=0
ok()   { echo "[OK]   $1"; OK=$((OK+1)); }
warn() { echo "[WARN] $1"; WARN=$((WARN+1)); }
err()  { echo "[ERR]  $1"; ERR=$((ERR+1)); }

echo "=== 1. REPOSITORY PRESENCE ==="
[ -d "$GALAXY" ] && ok "Found directory: $GALAXY" || err "Missing directory: $GALAXY"
[ -d "$KERNEL_OUT" ] && ok "Found optional kernel out: $KERNEL_OUT" || warn "Kernel out not found (will keep base boot kernel): $KERNEL_OUT"

echo ""
echo "=== 2. GIT STATUS ==="
if [ -d "${GALAXY}/.git" ]; then
  dirty="$(git -C "$GALAXY" status --porcelain)"
  if [ -z "$dirty" ]; then
    ok "$GALAXY: clean working tree"
  else
    warn "$GALAXY: uncommitted changes present"
    echo "$dirty"
  fi
fi

echo ""
echo "=== 3. SCRIPT SYNTAX CHECKS ==="
for s in common_functions.sh make-dtboimage.sh make-bootimage.sh make-superimage.sh build-ufdt-apply-overlay.sh; do
  if [ -f "${GALAXY}/scripts/${s}" ]; then
    bash -n "${GALAXY}/scripts/${s}" && ok "Syntax OK: scripts/${s}" || err "Syntax error: scripts/${s}"
  else
    warn "Missing script: scripts/${s}"
  fi
done

echo ""
echo "=== 4. CONFIG CHECK ==="
if [ -f "${GALAXY}/config/deviceinfo" ] && [ -f "${GALAXY}/config/kernel_meta.env" ]; then
  ok "Both files exist: config/deviceinfo and config/kernel_meta.env"
else
  err "Missing config/deviceinfo or config/kernel_meta.env"
fi

if [ -d "$KERNEL_OUT" ]; then
  [ -f "${KERNEL_OUT}/arch/arm64/boot/Image" ] && ok "Found Image in $KERNEL_OUT" || warn "Missing Image in $KERNEL_OUT"
  [ -f "${KERNEL_OUT}/arch/arm64/boot/dts/qcom/sm8150-xiaomi-nabu.dtb" ] && ok "Found DTB sm8150-xiaomi-nabu.dtb" || warn "Missing DTB sm8150-xiaomi-nabu.dtb"
fi

echo ""
echo "=== 5. EXTRA ITEMS ==="
[ -f "${GALAXY}/scripts/sync_gdrive.sh" ] && ok "Found scripts/sync_gdrive.sh" || warn "Missing scripts/sync_gdrive.sh"
if command -v python3 >/dev/null 2>&1 && [ -f "${GALAXY}/docs/known-issues.json" ]; then
  python3 -m json.tool "${GALAXY}/docs/known-issues.json" >/dev/null && ok "Valid JSON: docs/known-issues.json" || err "Invalid JSON: docs/known-issues.json"
fi

echo ""
echo "=== SUMMARY: OK=${OK} | WARN=${WARN} | ERR=${ERR} ==="
[ "$ERR" -eq 0 ]
