#!/usr/bin/env bash
set -uo pipefail

GALAXY="/git/galaxy-nabu"
ONEUI="/git/nabu-oneui"
KERNEL_OUT="/git/nabu-ack/out"

OK=0
WARN=0
ERR=0

ok()   { echo "[OK]   $*"; OK=$((OK + 1)); }
warn() { echo "[WARN] $*"; WARN=$((WARN + 1)); }
err()  { echo "[ERR]  $*"; ERR=$((ERR + 1)); }

echo "=== 1. OBECNOSC REPOZYTORIOW ==="
for d in "$GALAXY" "$ONEUI" "$KERNEL_OUT"; do
  [ -d "$d" ] && ok "Jest katalog: $d" || err "Brak katalogu: $d"
done

echo ""
echo "=== 2. STAN GIT (CZYSTOSC / NADMIAROWE PLIKI) ==="
for r in "$GALAXY" "$ONEUI"; do
  if [ -d "$r/.git" ]; then
    dirty="$(git -C "$r" status --short | wc -l)"
    if [ "$dirty" -eq 0 ]; then
      ok "$r: czysty working tree"
    else
      warn "$r: $dirty niezatwierdzonych/niesledzonych plikow:"
      git -C "$r" status --short | sed 's/^/       /'
    fi
  else
    err "$r: brak .git"
  fi
done

echo ""
echo "=== 3. SPRAWDZENIE SKRYPTOW (SKLADNIA + STARE SCIEZKI) ==="
for f in common_functions.sh make-dtboimage.sh make-bootimage.sh make-superimage.sh build-ufdt-apply-overlay.sh; do
  if [ -f "$GALAXY/scripts/$f" ]; then
    if bash -n "$GALAXY/scripts/$f" 2>/dev/null; then
      ok "Składnia OK: scripts/$f"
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
      && ok "Zgodny z nabu-oneui: $f" \
      || warn "Różni się od nabu-oneui: $f"
  fi
done

echo ""
echo "=== 4. KONFIGURACJA I KERNEL (STOP PRZED make-bootimage / make-dtboimage) ==="
if [ -f "$GALAXY/config/deviceinfo" ] && [ -f "$GALAXY/config/kernel_meta.env" ]; then
  ok "Są oba pliki: config/deviceinfo i config/kernel_meta.env"
  K_DEV="$(grep -E '^deviceinfo_kernel_version=' "$GALAXY/config/deviceinfo" | cut -d'"' -f2)"
  K_META="$(grep -E '^KERNEL_RELEASE=' "$GALAXY/config/kernel_meta.env" | cut -d'"' -f2)"
  if [ "$K_DEV" = "$K_META" ] && [ -n "$K_DEV" ]; then
    ok "Spójny kernelrelease: $K_DEV"
  else
    err "Rozjazd kernelrelease: deviceinfo='$K_DEV' vs kernel_meta='$K_META'"
  fi
else
  err "Brak config/deviceinfo lub config/kernel_meta.env"
fi

[ -f "$KERNEL_OUT/arch/arm64/boot/Image" ] \
  && ok "Jest Image w $KERNEL_OUT" \
  || err "Brak Image w $KERNEL_OUT (stop na make-bootimage)"
[ -f "$KERNEL_OUT/arch/arm64/boot/dts/qcom/sm8150-xiaomi-nabu.dtb" ] \
  && ok "Jest DTB sm8150-xiaomi-nabu.dtb" \
  || err "Brak DTB sm8150-xiaomi-nabu.dtb (stop na make-dtboimage / boot)"

echo ""
echo "=== 5. NADMIAROWE / BRAKUJACE ELEMENTY W GALAXY-NABU ==="
[ -f "$GALAXY/scripts/sync_gdrive.sh" ] && ok "Jest scripts/sync_gdrive.sh" || warn "Brak scripts/sync_gdrive.sh"
[ -f "$GALAXY/docs/known-issues.json" ] && (python3 -m json.tool "$GALAXY/docs/known-issues.json" >/dev/null && ok "Poprawny JSON: docs/known-issues.json" || err "Uszkodzony JSON: docs/known-issues.json")
[ -f "$GALAXY/git_login.sh" ] && warn "Nadmiarowy plik: $GALAXY/git_login.sh (nie powinien trafiac do commita)"

echo ""
echo "=== PODSUMOWANIE: OK=$OK | WARN=$WARN | ERR=$ERR ==="
[ "$ERR" -eq 0 ]
