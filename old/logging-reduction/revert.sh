#!/bin/sh
# =====================================================================
# logging-reduction/revert.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Restores the *.orig backups written by
# apply.sh, then deletes the mod's leftovers (.orig backups, .new temp
# files). Each backup is only deleted once the restored file is checked
# identical to it.
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

FILES="/etc/mms.conf /var/lib/mms/mms.conf /etc/dlt.conf"

mount -o remount,rw / || { echo "remount rw failed"; exit 1; }
trap 'mount -o remount,ro / 2>/dev/null' EXIT

rc=0
for f in $FILES; do
    if [ -f "$f.orig" ]; then
        if cp -a "$f.orig" "$f" && cmp -s "$f" "$f.orig"; then
            echo "restored $f"
            rm -f "$f.orig" && echo "removed $f.orig"
        else
            echo "restore of $f failed: $f.orig kept"
            rc=1
        fi
    else
        echo "no backup for $f (nothing to restore)"
    fi
    [ -e "$f.new" ] && rm -f "$f.new" && echo "removed $f.new"
done
sync

echo "Done."
echo "MANDATORY: turn the ignition off, wait until the NAC is fully off (ESP32 LEDs off),"
echo "then turn it back on. Never force a reboot: it can cause a boot loop."
exit $rc
