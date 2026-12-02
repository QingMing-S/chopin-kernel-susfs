#!/system/bin/sh
#############################################################################
# susfs auto config  —  /data/adb/service.d/susfs_autoconfig.sh
#
# KernelSU runs this at late_start. It is deliberately independent of the
# KernelSU module system: on this device the module image
# (/data/adb/ksu/modules.img) is mounted at post-fs-data and then dropped, so
# /data/adb/modules ends up empty and service.sh inside a module never runs.
# A plain script in service.d is executed reliably every boot.
#
# Tool: %TOOLDIR%/ksu_susfs      Log: enable DEBUG=1 below.
#############################################################################

TOOLDIR=/data/adb/susfs
TOOL="$TOOLDIR/ksu_susfs"
EXTRA="$TOOLDIR/extra.txt"
DEBUG=0

log() { [ "$DEBUG" = "1" ] && echo "[$(date '+%H:%M:%S')] $*" >>"$TOOLDIR/susfs.log"; }

# The susfs prctl commands are only live once kernel init finished and /data is
# decrypted; wait for boot_completed instead of racing it.
i=0
while [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ]; do
    i=$((i + 1))
    [ "$i" -gt 90 ] && { log "boot_completed timeout"; break; }
    sleep 2
done
sleep 3

[ -x "$TOOL" ] || { log "missing tool: $TOOL"; exit 1; }

"$TOOL" enable_log 0 >/dev/null 2>&1

#############################################################################
# Paths a root-detection routine stats. SUS_PATH makes them invisible to
# stat/open from every process that is not root.
#############################################################################
BUILTIN="
/system/bin/su
/system/xbin/su
/data/adb/modules
/data/adb/ksu
/data/adb/post-fs-data.d
/data/adb/service.d
"

PATHS="$BUILTIN"
[ -f "$EXTRA" ] && PATHS="$PATHS
$(sed 's/#.*//; s/[[:space:]]*$//; s/^[[:space:]]*//' "$EXTRA" | grep -v '^$')"

# sus_mount FIRST: it needs a real stat() on the live mount, which the SUS_PATH
# rules applied below would otherwise already hide (that made the second and
# third mount registration fail with "Failed opening file").
for m in /data/adb/modules /data/adb/ksu /debug_ramdisk; do
    [ -e "$m" ] && "$TOOL" add_sus_mount "$m" >/dev/null 2>&1
done

# /data/adb/susfs only ever holds the tool, so registering it for umount keeps
# the whole susfs setup out of mount listings without touching KSU's own paths.
"$TOOL" add_try_umount /data/adb/susfs 1 >/dev/null 2>&1
"$TOOL" run_try_umount >/dev/null 2>&1

count=0
for p in $PATHS; do
    [ -e "$p" ] || continue
    if "$TOOL" add_sus_path "$p" >/dev/null 2>&1; then
        count=$((count + 1))
    else
        log "add_sus_path failed: $p"
    fi
done

log "done: $count path rule(s)"
exit 0
