#!/bin/sh
# logging-reduction/revert.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Restores the *.orig backups written by apply.sh.
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }
mount -o remount,rw / || { echo "remount rw failed"; exit 1; }
for f in /etc/mms.conf /var/lib/mms/mms.conf /etc/dlt.conf; do
    if [ -f "$f.orig" ]; then
        cp -a "$f.orig" "$f" && echo "restored $f"
    else
        echo "no backup for $f (nothing to do)"
    fi
done
mount -o remount,ro / 2>/dev/null || true
echo "Done. Reboot to apply."
