#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$(realpath "$0")")"
source ./external_sources.env
source ./deviceinfo

RCLONE_FLAGS=(
  --transfers 8
  --checkers 16
  --drive-chunk-size 128M
  --fast-list
  --progress
)

CMD="${1:-help}"
GIT_REV="$(git rev-parse --short HEAD 2>/dev/null || echo 'nogit')"
VERSION_TAG="${2:-$(date +%Y%m%d-%H%M)-${GIT_REV}}"

case "$CMD" in
  push-repo)
    echo "[SYNC] Wysylanie repo (bez narzedzi/artefaktow) -> ${ONEUI_GDRIVE_REPO}"
    rclone sync . "${ONEUI_GDRIVE_REPO}" \
      --exclude-from .rcloneignore \
      "${RCLONE_FLAGS[@]}"
    ;;
  pull-repo)
    echo "[SYNC] Pobieranie repo z Google Drive -> $(pwd)"
    rclone sync "${ONEUI_GDRIVE_REPO}" . \
      --exclude-from .rcloneignore \
      "${RCLONE_FLAGS[@]}"
    ;;
  push-packages)
    LOCAL_PKG_DIR="${2:-./packages}"
    [ -d "$LOCAL_PKG_DIR" ] || { echo "[BLAD] Brak katalogu: $LOCAL_PKG_DIR" >&2; exit 1; }
    rclone copy "$LOCAL_PKG_DIR" "${ONEUI_GDRIVE_PACKAGES}" "${RCLONE_FLAGS[@]}"
    ;;
  pull-packages)
    LOCAL_PKG_DIR="${2:-./packages}"
    mkdir -p "$LOCAL_PKG_DIR"
    rclone copy "${ONEUI_GDRIVE_PACKAGES}" "$LOCAL_PKG_DIR" "${RCLONE_FLAGS[@]}"
    ;;
  push-release)
    OUT_DIR="./out"
    [ -d "$OUT_DIR" ] || { echo "[BLAD] Brak katalogu $OUT_DIR" >&2; exit 1; }
    DEST="${ONEUI_GDRIVE_RELEASES}/${VERSION_TAG}"
    (cd "$OUT_DIR" && sha256sum * 2>/dev/null > SHA256SUMS || true)
    cat << META > "${OUT_DIR}/release_manifest.env"
VERSION_TAG="${VERSION_TAG}"
GIT_COMMIT="${GIT_REV}"
DEVICE="${deviceinfo_codename}"
KERNEL_VERSION="${deviceinfo_kernel_version}"
BUILD_DATE="$(date -Iseconds)"
META
    rclone copy "$OUT_DIR" "$DEST" "${RCLONE_FLAGS[@]}"
    rclone copyto "${OUT_DIR}/release_manifest.env" "${ONEUI_GDRIVE_RELEASES}/latest_manifest.env"
    echo "[OK] Zapisano wersje: ${DEST}"
    ;;
  list-releases)
    rclone lsd "${ONEUI_GDRIVE_RELEASES}"
    ;;
  *)
    echo "Uzycie: ./sync_gdrive.sh {push-repo|pull-repo|push-packages|pull-packages|push-release|list-releases}"
    ;;
esac
