#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ARCH="$(uname -m | sed 's/aarch64/arm64/;s/amd64/x86_64/')"
export PATH="${ROOT_DIR}/tools/${ARCH}:${PATH}"
exec "${ROOT_DIR}/scripts/build-images.sh" "$@"
