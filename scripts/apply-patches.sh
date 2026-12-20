#!/usr/bin/env bash
set -euo pipefail

EXT_DIR="$1"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/common_functions.sh"
ROOT_DIR="$(repo_root)"
export EXT_DIR FC_DIR="${ROOT_DIR}/fc"

print_header "Applying critical boot patches to ${EXT_DIR}"
for p in "${ROOT_DIR}"/patches/[0-9][0-9]_*.sh; do
  [ -f "$p" ] || continue
  print_info "Running patch: $(basename "$p")"
  bash "$p" "$EXT_DIR"
done
print_header "All patches applied"
