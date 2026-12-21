#!/usr/bin/env bash
set -euo pipefail

EXT_DIR="${1:?Usage: $0 <extracted_dir>}"
BIN_DIR="${EXT_DIR}/system_a/system/bin"
RC_DIR="${EXT_DIR}/system_a/system/etc/init"
mkdir -p "$BIN_DIR" "$RC_DIR"

# 1. Skrypt obslugujacy dwie sekcje: post_fs_data oraz post_boot
cat << 'SH_EOF' > "${BIN_DIR}/nabu_bpf_fix"
#!/system/bin/sh
MODE="${1:-post_fs_data}"

log_line() {
  MSG="[$(cut -d' ' -f1 /proc/uptime 2>/dev/null)s][nabu_bpf_fix:${MODE}] $*"
  for BASE in /data/media/0/nabu_logs /cache/nabu_logs; do
    if [ -d "$BASE" ] || mkdir -p "$BASE" 2>/dev/null; then
      echo "$MSG" >> "${BASE}/bpf_fix.log" 2>/dev/null || true
    fi
  done
  echo "$MSG" > /dev/kmsg 2>/dev/null || true
  sync
}

run_and_log() {
  DESC="$1"
  shift
  log_line "START: $DESC"
  OUT="$("$@" 2>&1)"
  RC=$?
  for BASE in /data/media/0/nabu_logs /cache/nabu_logs; do
    [ -d "$BASE" ] && [ -n "$OUT" ] && echo "$OUT" >> "${BASE}/bpf_fix.log" 2>/dev/null || true
  done
  log_line "END: $DESC (exit=$RC)"
  sync
}

case "$MODE" in
  post_fs_data)
    log_line "=== SEKCJA 1: post-fs-data ==="
    # Czekaj max 30s na zamontowanie APEX tethering
    i=0
    while [ ! -x /apex/com.android.tethering/bin/netbpfload ] && [ "$i" -lt 30 ]; do
      sleep 1
      i=$((i + 1))
    done

    if [ ! -x /apex/com.android.tethering/bin/netbpfload ]; then
      log_line "ERROR: /apex/com.android.tethering/bin/netbpfload nie pojawil sie po 30s"
      exit 1
    fi

    run_and_log "setprop bpf.progs_loaded 0" setprop bpf.progs_loaded 0
    run_and_log "netbpfload" /apex/com.android.tethering/bin/netbpfload
    run_and_log "setprop bpf.progs_loaded 1" setprop bpf.progs_loaded 1
    run_and_log "stop netd" stop netd
    run_and_log "start netd" start netd
    sleep 5
    run_and_log "ps check (post-fs-data)" sh -c "ps -A | grep -E 'netd|system_server|systemui'"
    ;;

  post_boot)
    log_line "=== SEKCJA 2: post-boot (sys.boot_completed=1) ==="
    run_and_log "ls /sys/fs/bpf/netd_shared" ls -la /sys/fs/bpf/netd_shared
    run_and_log "ps check (post_boot)" sh -c "ps -A | grep -E 'netd|system_server|systemui|binder'"
    run_and_log "dmesg tail (post_boot)" sh -c "dmesg | tail -n 80"
    ;;
esac

exit 0
SH_EOF
chmod 0755 "${BIN_DIR}/nabu_bpf_fix"

# 2. Dwie niezalezne uslugi i triggery init: on post-fs-data oraz on property:sys.boot_completed=1
cat << 'RC_EOF' > "${RC_DIR}/nabu_bpf_fix.rc"
service nabu_bpf_fix_postfs /system/bin/nabu_bpf_fix post_fs_data
    class core
    user root
    group root system log net_admin net_bw_acct net_bw_stats net_raw graphics media_rw
    oneshot
    disabled
    seclabel u:r:su:s0

service nabu_bpf_fix_postboot /system/bin/nabu_bpf_fix post_boot
    class core
    user root
    group root system log net_admin net_bw_acct net_bw_stats net_raw graphics media_rw
    oneshot
    disabled
    seclabel u:r:su:s0

on post-fs-data
    start nabu_bpf_fix_postfs

on property:sys.boot_completed=1
    start nabu_bpf_fix_postboot
RC_EOF
chmod 0644 "${RC_DIR}/nabu_bpf_fix.rc"

# 3. Konteksty SELinux w system.fc (jesli istnieje)
FC_FILE="${FC_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." FC_FILE="${FC_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." FC_FILE="/git/nabu-oneui/fc/system.fc"FC_FILE="/git/nabu-oneui/fc/system.fc" pwd)/fc}/system.fc"FC_FILE="${FC_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." FC_FILE="/git/nabu-oneui/fc/system.fc"FC_FILE="/git/nabu-oneui/fc/system.fc" pwd)/fc}/system.fc" pwd)/fc}/system.fc"
if [ -f "$FC_FILE" ]; then
  grep -q 'nabu_bpf_fix' "$FC_FILE" || cat << 'FC_ADD' >> "$FC_FILE"
/system/bin/nabu_bpf_fix u:object_r:system_file:s0
/system/etc/init/nabu_bpf_fix\.rc u:object_r:system_file:s0
FC_ADD
fi

echo "[OK] Added two nabu_bpf_fix sections (post-fs-data + post-boot -> bpf_fix.log + kmsg)"
