#!/usr/bin/env bash
set -euo pipefail

OUT_DIR="${1:-./out}"
[ -d "$OUT_DIR" ] || { echo "[BLAD] Brak katalogu: $OUT_DIR" >&2; exit 1; }

echo "=== Weryfikacja artefaktow w $OUT_DIR ==="
ls -lh "$OUT_DIR"

(
  cd "$OUT_DIR"
  find . -maxdepth 1 -type f ! -name "SHA256SUMS" -exec sha256sum {} + > SHA256SUMS
  cat SHA256SUMS
)
