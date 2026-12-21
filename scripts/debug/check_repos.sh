#!/usr/bin/env bash
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GALAXY="${GALAXY_DIR:-$(cd "${SCRIPT_DIR}/../.." && pwd)}"
ONEUI="${NABU_ONEUI_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." ONEUI="${NABU_ONEUI_DIR:-/git/nabu-oneui}"ONEUI="${NABU_ONEUI_DIR:-/git/nabu-oneui}" pwd)/nabu-oneui}"
KERNEL_OUT="${KERNEL_OUT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." KERNEL_OUT="${KERNEL_OUT:-/git/nabu-ack/out}"KERNEL_OUT="${KERNEL_OUT:-/git/nabu-ack/out}" pwd)/nabu-ack/out}"

OK=0
WARN=0
ERR=0

ok()   { echo "[OK]   $*"; OK=$((OK + 1)); }
warn() { echo "[WARN] $*"; WARN=$((WARN + 1)); }
err()  { echo "[ERR]  $*"; ERR=$((ERR + 1)); }

echo "=== 1. REPOSITORY PRESENCE ==="
for d in "$GALAXY" "$ONEUI" "$KERNEL_OUT"; do
  [ -d "$d" ] && ok "Found directory: $d" || err "Brak katalogu: $d"
done

echo ""
echo "=== 2. GIT STATUS (CLEANLINESS / EXTRA FILES) ==="
for r in "$GALAXY" "$ONEUI"; do
  if [ -d "$r/.git" ]; then
    dirty="$(git -C "$r" status --short | wc -l)"
    if [ "$dirty" -eq 0 ]; then
      ok "$r: clean working tree"
    else
      warn "$r: $dirty uncommitted/untracked files:"
      git -C "$r" status --short | sed 's/^/       /'
    fi
  else
    err "$r: brak .git"
  fi
done

echo ""
echo "=== 3. SCRIPT CHECKS (SYNTAX + LEGACY PATHS) ==="
for f in common_functions.sh make-dtboimage.sh make-bootimage.sh make-superimage.sh build-ufdt-apply-overlay.sh; do
  if [ -f "$GALAXY/scripts/$f" ]; then
    if bash -n "$GALAXY/scripts/$f" 2>/dev/null; then
      ok "Syntax OK: scripts/$f"
    else
      err "Błąd składni: scripts/$f (stop na etapie wywołania)"
    fi
    if grep -q 'source "\${HERE}/deviceinfo"' "$GALAXY/scripts/$f"; then
      warn "scripts/$f nadal szuka ./deviceinfo zamiast config/deviceinfo"
    fi
  else
    err "Brak w galaxy-nabu: scripts/$f"
  fi

  if [ -f "$ONEUI/$f" ] && [ -f "$GALAXY/scripts/$f" ]; then
    diff -q "$ONEUI/$f" "$GALAXY/scripts/$f" >/dev/null \
      && ok "Matches nabu-oneui: $f" \
      || warn "Differs from nabu-oneui: $f"
  fi
done

echo ""
echo "=== 4. CONFIG AND KERNEL (PRE-BOOT/DTBO CHECK) ==="
if [ -f "$GALAXY/config/deviceinfo" ] && [ -f "$GALAXY/config/kernel_meta.env" ]; then
  ok "Both files exist: config/deviceinfo i config/kernel_meta.env"
  K_DEV="$(grep -E '^deviceinfo_kernel_version=' "$GALAXY/config/deviceinfo" | cut -d'"' -f2)"
  K_META="$(grep -E '^KERNEL_RELEASE=' "$GALAXY/config/kernel_meta.env" | cut -d'"' -f2)"
  if [ "$K_DEV" = "$K_META" ] && [ -n "$K_DEV" ]; then
    ok "Consistent kernelrelease: $K_DEV"
  else
    err "Rozjazd kernelrelease: deviceinfo='$K_DEV' vs kernel_meta='$K_META'"
  fi
else
  err "Brak config/deviceinfo lub config/kernel_meta.env"
fi

[ -f "$KERNEL_OUT/arch/arm64/boot/Image" ] \
  && ok "Found Image in $KERNEL_OUT" \
  || err "Brak Image w $KERNEL_OUT (stop na make-bootimage)"
[ -f "$KERNEL_OUT/arch/arm64/boot/dts/qcom/sm8150-xiaomi-nabu.dtb" ] \
  && ok "Found DTB sm8150-xiaomi-nabu.dtb" \
  || err "Brak DTB sm8150-xiaomi-nabu.dtb (stop na make-dtboimage / boot)"

echo ""
echo "=== 5. EXTRA / MISSING ITEMS IN GALAXY-NABU ==="
[ -f "$GALAXY/scripts/sync_gdrive.sh" ] && ok "Found scripts/sync_gdrive.sh" || warn "Brak scripts/sync_gdrive.sh"
[ -f "$GALAXY/docs/known-issues.json" ] && (python3 -m json.tool "$GALAXY/docs/known-issues.json" >/dev/null && ok "Valid JSON: docs/known-issues.json" || err "Uszkodzony JSON: docs/known-issues.json")
[ -f "$GALAXY/git_login.sh" ] && warn "Extra file: $GALAXY/git_login.sh (should not be committed)"

echo ""
echo "=== SUMMARY: OK=$OK | WARN=$WARN | ERR=$ERR ==="
[ "$ERR" -eq 0 ]
