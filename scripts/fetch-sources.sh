#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/common_functions.sh"
ROOT_DIR="$(repo_root)"
SOURCES_ENV="${ROOT_DIR}/config/sources.env"
PACKAGES_DIR="${1:-${ROOT_DIR}/packages}"

[ -f "$SOURCES_ENV" ] || { echo "Missing $SOURCES_ENV" >&2; exit 1; }
source "$SOURCES_ENV"
mkdir -p "$PACKAGES_DIR"

is_valid_zip() {
  [ -s "$1" ] && unzip -tq "$1" >/dev/null 2>&1
}

fetch_one() {
  local name="$1" id="$2" url="$3"
  local dest="${PACKAGES_DIR}/${name}"
  if is_valid_zip "$dest"; then
    print_info "Already present (valid zip): $dest"
    return 0
  fi
  rm -f "$dest" "${dest}.part"

  print_info "Downloading $name -> $dest"
  if command -v gdown >/dev/null 2>&1 && [ -n "$id" ]; then
    gdown --id "$id" -O "${dest}.part"
  else
    [ -n "$url" ] || { echo "Missing URL for $name" >&2; exit 1; }
    curl -fSL --retry 3 -o "${dest}.part" "$url"
  fi

  if ! is_valid_zip "${dest}.part"; then
    echo "[ERROR] Downloaded file is not a valid zip (check Google Drive sharing: 'Anyone with the link'): $name" >&2
    rm -f "${dest}.part"
    exit 1
  fi
  mv -f "${dest}.part" "$dest"
}

fetch_one "$LINEAGE_ZIP_NAME" "${LINEAGE_ZIP_ID:-}" "$LINEAGE_ZIP_URL"
fetch_one "$XGSI_ZIP_NAME" "${XGSI_ZIP_ID:-}" "$XGSI_ZIP_URL"
print_header "Sources ready in ${PACKAGES_DIR}"
