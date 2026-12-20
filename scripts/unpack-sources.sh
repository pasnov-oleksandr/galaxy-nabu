#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/common_functions.sh"
load_deviceinfo

ROOT_DIR="$(repo_root)"
PACKAGES_DIR="${1:-${packages_dir:-${ROOT_DIR}/packages}}"
WORK_DIR="${2:-${work_dir:-${ROOT_DIR}/out/work}}"

mkdir -p "$PACKAGES_DIR" "$WORK_DIR"
ZIPS="$(require_zip_sources "$PACKAGES_DIR")"

echo "=== Unpacking .zip archives from $PACKAGES_DIR -> $WORK_DIR ==="
while IFS= read -r z; do
  [ -n "$z" ] || continue
  base="$(basename "$z" .zip)"
  dest="${WORK_DIR}/${base}"
  mkdir -p "$dest"
  echo "  -> $z -> $dest"
  unzip -q -o "$z" -d "$dest"
done <<< "$ZIPS"
echo "=== Unpack complete ==="
