#!/bin/sh
# =====================================================================
# carplay-boot-priority/revert.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Restores staged-boot.sh.orig.
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

F=/etc/systemd/system/cgroups/staged-boot.sh
[ -f "$F.orig" ] || { echo "No backup at $F.orig: nothing to revert."; exit 1; }

mount -o remount,rw / || { echo "remount rw failed"; exit 1; }
cat "$F.orig" > "$F" && echo "restored $F from $F.orig"
mount -o remount,ro / 2>/dev/null || true
echo "Done. Original boot order is back from the next boot."
