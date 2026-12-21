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

fetch_one() {
  local name="$1" url="$2"
  local dest="${PACKAGES_DIR}/${name}"
  if [ -s "$dest" ]; then
    print_info "Already present: $dest"
    return 0
  fi
  [ -n "$url" ] || { echo "Missing URL for $name" >&2; exit 1; }
  print_info "Downloading $name -> $dest"
  curl -fSL --retry 3 -o "${dest}.part" "$url"
  mv -f "${dest}.part" "$dest"
}

fetch_one "$LINEAGE_ZIP_NAME" "$LINEAGE_ZIP_URL"
fetch_one "$XGSI_ZIP_NAME" "$XGSI_ZIP_URL"
print_header "Sources ready in ${PACKAGES_DIR}"
