#!/system/bin/sh
#############################################################################
# susfs_check.sh — run this (or via adb) to see what an ordinary app sees.
#
# Every probe below runs as the unprivileged "shell" uid (2000), exactly like a
# normal Android app, so the output is what a root-detection routine would get.
# Root-only side of each check is printed too, for comparison.
#############################################################################

TOOL=/data/adb/susfs/ksu_susfs
pass=0
fail=0

# /data/adb/susfs is itself hidden from unprivileged uids, so the tool can only
# be reached through su. That is fine: the probes below still run as uid 2000.
tool() { su -c "$TOOL $*" 2>/dev/null; }

say() { printf '%-46s %s\n' "$1" "$2"; }
hit() { pass=$((pass + 1)); say "$1" "HIDDEN"; }
miss() { fail=$((fail + 1)); say "$1" "VISIBLE <- leak"; }

echo "kernel  : $(uname -r)"
echo "susfs   : $(tool show version || echo n/a)"
echo

echo "--- what an app sees (shell uid) ---"

if ls /system/bin 2>/dev/null | grep -qx su; then
    miss "/system/bin/su in a directory listing"
else
    hit "/system/bin/su in a directory listing"
fi

if cat /system/bin/su >/dev/null 2>&1; then
    miss "/system/bin/su open()"
else
    hit "/system/bin/su open()"
fi

for p in /data/adb/modules /data/adb/ksu /data/adb/service.d /data/adb/post-fs-data.d; do
    if [ -e "$p" ]; then miss "$p stat()"; else hit "$p stat()"; fi
done

if grep -q '/data/adb' /proc/self/mountinfo 2>/dev/null; then
    miss "/data/adb in /proc/self/mountinfo"
else
    hit "/data/adb in /proc/self/mountinfo"
fi

echo
echo "--- root side (for reference) ---"
echo "su binary   : $(su -c 'ls -l /system/bin/su 2>&1' 2>/dev/null)"
echo "uid via su  : $(su -c id 2>/dev/null)"

echo
echo "result: $pass hidden, $fail leaking"
[ "$fail" -eq 0 ] && echo "OK" || echo "CHECK THE LEAKS ABOVE"
