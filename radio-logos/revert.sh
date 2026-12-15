#!/bin/sh
# =====================================================================
# radio-logos/revert.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT.
#
# Restores the factory stationLogos tree from the backup written by
# apply.sh, then deletes the mod's leftovers (the backup itself, any
# half-extracted restore folder, the staged copy in /tmp).
# The backup is extracted next to the live tree first and only swapped in
# once extraction succeeded; it is only deleted once the swap is done.
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

RADIO=/media/datastore/radio
LOGOS="$RADIO/stationLogos"
BAK="$RADIO/stationLogos.orig.tgz"
TMP="$RADIO/.stationLogos.restore"
STAGED=/tmp/stationLogos
REMOUNT=/usr/bin/ovip-ssw-remount-eMMC.sh

rm -rf "$STAGED"

if [ ! -f "$BAK" ] && [ ! -e "$TMP" ]; then
    echo "No backup at $BAK and no leftovers: nothing to do."
    exit 0
fi

"$REMOUNT" RORW || { echo "remount rw failed"; exit 1; }
trap '"$REMOUNT" RWRO >/dev/null 2>&1' EXIT

rm -rf "$TMP"
if [ -f "$BAK" ]; then
    mkdir -p "$TMP"
    if ! tar xzf "$BAK" -C "$TMP" || [ ! -d "$TMP/stationLogos" ]; then
        rm -rf "$TMP"
        echo "Could not extract $BAK: live logos and backup left untouched."
        exit 1
    fi
    rm -rf "$LOGOS" && mv "$TMP/stationLogos" "$LOGOS" \
        || { echo "swap failed: backup kept at $BAK, run revert.sh again"; exit 1; }
    rmdir "$TMP"
    echo "restored factory logos from $BAK"
    rm -f "$BAK" && echo "removed $BAK"
else
    echo "removed leftover $TMP"
fi
sync

echo "Done."
echo "MANDATORY: turn the ignition off, wait until the NAC is fully off (ESP32 LEDs off),"
echo "then turn it back on. Never force a reboot: it can cause a boot loop."
