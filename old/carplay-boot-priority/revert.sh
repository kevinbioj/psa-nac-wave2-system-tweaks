#!/bin/sh
# =====================================================================
# carplay-boot-priority/revert.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Restores staged-boot.sh from its .orig
# backup, then deletes the mod's leftovers (.orig backup, .new temp
# file). The backup is only deleted once the restored file is checked
# identical to it.
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

F=/etc/systemd/system/cgroups/staged-boot.sh

if [ ! -f "$F.orig" ] && [ ! -e "$F.new" ]; then
    if grep -q 'nac-mods: carplay-boot-priority' "$F" 2>/dev/null; then
        echo "WARNING: $F is still modified but $F.orig is gone: cannot restore."
        exit 1
    fi
    echo "Not installed, no leftovers: nothing to do."
    exit 0
fi

mount -o remount,rw / || { echo "remount rw failed"; exit 1; }
trap 'mount -o remount,ro / 2>/dev/null' EXIT

if [ -f "$F.orig" ]; then
    cat "$F.orig" > "$F" || { echo "restore failed: $F.orig kept"; exit 1; }   # keep owner/permissions
    cmp -s "$F" "$F.orig" || { echo "restored file differs from backup: $F.orig kept"; exit 1; }
    echo "restored $F from $F.orig"
    rm -f "$F.orig" && echo "removed $F.orig"
fi
[ -e "$F.new" ] && rm -f "$F.new" && echo "removed $F.new"
sync

echo "Done. Original boot order is back from the next start."
echo "MANDATORY: turn the ignition off, wait until the NAC is fully off (ESP32 LEDs off),"
echo "then turn it back on. Never force a reboot: it can cause a boot loop."
