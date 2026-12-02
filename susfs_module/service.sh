#!/system/bin/sh
#############################################################################
# susfs auto config
#
# Applies SUS_PATH / SUS_MOUNT / TRY_UMOUNT rules on every boot so the
# KernelSU footprint is invisible to ordinary (non-root) processes.
#
# Extra paths: $MODDIR/extra.txt, one per line, '#' starts a comment.
# Debug log:   DEBUG=1 in $MODDIR/config.sh
#############################################################################

MODDIR=${0%/*}
TOOL="$MODDIR/tools/ksu_susfs"
LOG="$MODDIR/susfs.log"
DEBUG=0
[ -f "$MODDIR/config.sh" ] && . "$MODDIR/config.sh"

log() { [ "$DEBUG" = "1" ] && echo "[$(date '+%H:%M:%S')] $*" >>"$LOG"; }

# KSU runs service.sh at late_start, but the susfs syscalls only become live
# once kernel init is done and /data is decrypted, so wait for boot_completed.
i=0
while [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ]; do
    i=$((i + 1))
    [ "$i" -gt 90 ] && { log "boot_completed timeout"; break; }
    sleep 2
done
sleep 3

[ -x "$TOOL" ] || { log "missing tool: $TOOL"; exit 1; }

# Keep the ring buffer quiet for the rest of the session.
"$TOOL" enable_log 0 >/dev/null 2>&1

#############################################################################
# Paths that a root-detection routine stats. SUS_PATH makes them invisible to
# stat/open from non-root processes.
#############################################################################
BUILTIN="
/system/bin/su
/system/xbin/su
/system/bin/ksu_susfs
/data/adb/modules
/data/adb/ksu
/data/adb/ksud
/data/adb/post-fs-data.d
/data/adb/service.d
"

PATHS="$BUILTIN"
if [ -f "$MODDIR/extra.txt" ]; then
    while IFS= read -r line; do
        line=$(echo "$line" | sed 's/#.*//; s/[[:space:]]*$//; s/^[[:space:]]*//')
        [ -n "$line" ] && PATHS="$PATHS
$line"
    done <"$MODDIR/extra.txt"
fi

count=0
fail=0
for p in $PATHS; do
    [ -e "$p" ] || continue
    if out=$("$TOOL" add_sus_path "$p" 2>&1); then
        count=$((count + 1))
    else
        fail=$((fail + 1))
        log "add_sus_path failed: $p :: $out"
    fi
done

# Sus_mount hides the mount entries themselves. Note that /system, /vendor,
# /product, /data/adb/modules, /debug_ramdisk and /sbin must NOT be registered
# for try_umount — KSU umounts those last on its own.
for m in /data/adb/modules /data/adb/ksu; do
    [ -e "$m" ] && "$TOOL" add_sus_mount "$m" >/dev/null 2>&1
done

# Mode 1 = also try to remove it inside the current mount namespace.
"$TOOL" add_try_umount /system/bin/su 1 >/dev/null 2>&1
"$TOOL" run_try_umount >/dev/null 2>&1

log "done: $count applied, $fail failed"
exit 0
