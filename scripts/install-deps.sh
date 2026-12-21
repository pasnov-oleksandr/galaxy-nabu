#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

is_termux() {
  [ -n "${TERMUX_VERSION:-}" ] || [ -d "/data/data/com.termux/files/usr" ]
}

case "$(uname -m)" in
  x86_64|amd64)  ARCH="x86_64"; GO_ARCH="amd64" ;;
  aarch64|arm64) ARCH="arm64";  GO_ARCH="arm64" ;;
  *) echo "[ERROR] Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

TOOLS_DIR="${ROOT_DIR}/tools/${ARCH}"
mkdir -p "$TOOLS_DIR"
export PATH="${TOOLS_DIR}:${PATH}"

echo "=== Environment: $(is_termux && echo 'Termux' || echo 'Linux') | Arch: ${ARCH} (${GO_ARCH}) ==="
echo "=== Isolated tools dir: ${TOOLS_DIR} ==="

if is_termux; then
  pkg update -y
  pkg install -y bash coreutils curl file git make python zip unzip erofs-utils rclone android-tools
elif command -v apt-get >/dev/null 2>&1; then
  apt-get update -y
  apt-get install -y bash coreutils curl file git make python3 python3-pip zip unzip erofs-utils android-sdk-libsparse-utils rclone || true
else
  echo "[WARN] Unsupported package manager; install base packages manually."
fi

if ! command -v gdown >/dev/null 2>&1; then
  echo "[INFO] Installing gdown..."
  if command -v pip3 >/dev/null 2>&1; then
    pip3 install --break-system-packages -U gdown 2>/dev/null || pip3 install -U gdown
  elif command -v pip >/dev/null 2>&1; then
    pip install -U gdown
  fi
fi

echo ""
echo "=== Tool check (${ARCH}) ==="
MISSING=0
for tool in zip unzip curl python3 sha256sum stat mkfs.erofs dump.erofs extract.erofs lpmake payload-dumper-go; do
  if command -v "$tool" >/dev/null 2>&1; then
    printf "  [OK]   %-20s -> %s\n" "$tool" "$(command -v "$tool")"
  else
    printf "  [MISS] %-20s (place ${ARCH} binary in %s)\n" "$tool" "$TOOLS_DIR"
    MISSING=1
  fi
done

if [ "$MISSING" -eq 1 ]; then
  echo ""
  echo "[WARN] Put missing ${ARCH} (${GO_ARCH}) binaries into ${TOOLS_DIR} so x86_64 and arm64 never collide."
  exit 1
fi

echo "[OK] All required tools for ${ARCH} are ready."
