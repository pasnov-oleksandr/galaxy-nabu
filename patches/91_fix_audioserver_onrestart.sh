#!/usr/bin/env bash
set -euo pipefail

EXT_DIR="${1:?Usage: $0 <extracted_dir>}"
RC="${EXT_DIR}/system_a/system/etc/init/audioserver.rc"
[ -f "$RC" ] || exit 0

sed -i -E 's/^([[:space:]]*onrestart restart (vendor\.secaudiohal-aidl|vendor\.audio-hal|vendor\.audio-hal-aidl|vendor\.audio-effect-hal-aidl|vendor\.audio-hal-4-0-msd|audio_proxy_service|audio_parameter_parser_service))/# \1/' "$RC"
echo "[OK] Patched audioserver.rc (commented out onrestart HAL restarts)"
