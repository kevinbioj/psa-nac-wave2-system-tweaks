#!/bin/sh
# =====================================================================
# radio-logos/revert.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT.
#
# Restores the factory stationLogos tree from the backup written by
# apply.sh. The backup is extracted next to the live tree first and only
# swapped in once extraction succeeded.
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

RADIO=/media/datastore/radio
LOGOS="$RADIO/stationLogos"
BAK="$RADIO/stationLogos.orig.tgz"
TMP="$RADIO/.stationLogos.restore"
REMOUNT=/usr/bin/ovip-ssw-remount-eMMC.sh

[ -f "$BAK" ] || { echo "No backup at $BAK: nothing to revert."; exit 1; }

"$REMOUNT" RORW || { echo "remount rw failed"; exit 1; }
trap '"$REMOUNT" RWRO >/dev/null 2>&1' EXIT

rm -rf "$TMP" && mkdir -p "$TMP"
if ! tar xzf "$BAK" -C "$TMP" || [ ! -d "$TMP/stationLogos" ]; then
    rm -rf "$TMP"
    echo "Could not extract $BAK: live logos left untouched."
    exit 1
fi

rm -rf "$LOGOS" && mv "$TMP/stationLogos" "$LOGOS" && rmdir "$TMP"
sync
echo "Restored factory logos from $BAK."
echo "The backup is kept; delete it by hand if you no longer need it."
echo "Reboot the NAC to reload the radio logos."
