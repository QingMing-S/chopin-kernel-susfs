#!/system/bin/sh
# KernelSU calls this at install time. Refuse to install on kernels that lack
# susfs so the module never sits there silently doing nothing.
SKIPUNZIP=0

ui_print "- susfs auto config"

if [ -f /sys/kernel/susfs_variant ] || grep -q susfs /proc/version 2>/dev/null; then
    ui_print "- kernel advertises susfs"
else
    ui_print "- warning: this kernel does not look like a susfs build"
fi

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
[ -f "$MODPATH/tools/ksu_susfs" ] && set_perm "$MODPATH/tools/ksu_susfs" 0 0 0755

ui_print "- installed; edit $MODPATH/extra.txt to add paths"
