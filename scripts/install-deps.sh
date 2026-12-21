#!/usr/bin/env bash
set -euo pipefail

is_termux() {
  [ -n "${TERMUX_VERSION:-}" ] || [ -d "/data/data/com.termux/files/usr" ]
}

echo "=== Detecting environment ==="
if is_termux; then
  echo "[INFO] Detected Termux"
  pkg update -y
  pkg install -y \
    bash coreutils curl file git make python zip unzip \
    erofs-utils rclone android-tools
else
  echo "[INFO] Detected Linux (Debian/Ubuntu)"
  if command -v apt-get >/dev/null 2>&1; then
    apt-get update -y
    apt-get install -y \
      bash coreutils curl file git make python3 python3-pip zip unzip \
      erofs-utils android-sdk-libsparse-utils rclone || true
  else
    echo "[WARN] Unsupported package manager; install base tools manually."
  fi
fi

# Install gdown via pip if missing
if ! command -v gdown >/dev/null 2>&1; then
  echo "[INFO] Installing gdown..."
  if command -v pip3 >/dev/null 2>&1; then
    pip3 install --break-system-packages -U gdown 2>/dev/null || pip3 install -U gdown
  elif command -v pip >/dev/null 2>&1; then
    pip install -U gdown
  else
    echo "[WARN] pip not found; skipping gdown (fetch-sources.sh will fall back to curl)"
  fi
fi

# Check tools that typically require prebuilt binaries or extra repos
echo ""
echo "=== Checking required build tools in PATH ==="
MISSING=0
for tool in zip unzip curl python3 sha256sum stat mkfs.erofs dump.erofs extract.erofs lpmake payload-dumper-go; do
  if command -v "$tool" >/dev/null 2>&1; then
    printf "  [OK]   %-20s -> %s\n" "$tool" "$(command -v "$tool")"
  else
    printf "  [MISS] %-20s\n" "$tool"
    MISSING=1
  fi
done

if [ "$MISSING" -eq 1 ]; then
  echo ""
  echo "[WARN] Some tools are missing from PATH:"
  echo "  - extract.erofs: install from erofs-utils / erofs-tools release"
  echo "  - lpmake:        install from android-sdk / platform-tools / lpunpack_and_lpmake"
  echo "  - payload-dumper-go: install release binary matching your arch (amd64/arm64) into /usr/local/bin or \$PREFIX/bin"
  exit 1
fi

echo "[OK] All required tools are available in PATH."
