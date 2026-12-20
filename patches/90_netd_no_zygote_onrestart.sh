#!/usr/bin/env bash
set -euo pipefail
EXT_DIR="${1:-/git/nabu-oneui/workdir/extracted}"
RC="${EXT_DIR}/system_a/system/etc/init/netd.rc"
[ -f "$RC" ] || exit 0
sed -i -E 's/^([[:space:]]*onrestart restart zygote(_secondary)?)/# \1/' "$RC"
