#!/bin/sh
# =====================================================================
# radio-logos/apply.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Userspace only (no kernel/bootloader).
#
# Copies a stationLogos tree (the repo's assets/stationLogos, sent to the
# NAC by push_and_apply.sh) on top of the factory radio logos. Existing
# logos are never deleted.
#
# Usage:  ./apply.sh [staged-stationLogos-dir]     (default: /tmp/stationLogos)
#
# Backup: /media/datastore/radio/stationLogos.orig.tgz (written once,
#         on the eMMC so it survives reboots).
# Revert: revert.sh
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

SRC="${1:-/tmp/stationLogos}"
RADIO=/media/datastore/radio
LOGOS="$RADIO/stationLogos"
BAK="$RADIO/stationLogos.orig.tgz"
REMOUNT=/usr/bin/ovip-ssw-remount-eMMC.sh

[ -d "$LOGOS" ]   || { echo "$LOGOS not found (unsupported firmware?)"; exit 1; }
[ -x "$REMOUNT" ] || { echo "$REMOUNT not found (unsupported firmware?)"; exit 1; }
[ -d "$SRC" ]     || { echo "Staged dir not found: $SRC"; exit 1; }
[ -n "$(find "$SRC" -name '*.png' | head -n 1)" ] || { echo "No .png in $SRC"; exit 1; }
[ -f "$SRC/PI_Code_List.csv" ] || echo "WARNING: no PI_Code_List.csv in $SRC (CSV left unchanged)."

echo "[*] remount eMMC rw"
"$REMOUNT" RORW || { echo "remount rw failed"; exit 1; }
trap '"$REMOUNT" RWRO >/dev/null 2>&1' EXIT

# One-time backup of the factory tree, only if it fits.
if [ ! -f "$BAK" ]; then
    need=$(du -sk "$LOGOS" | cut -f1)
    free=$(df -k "$RADIO" | tail -n 1 | awk '{print $4}')
    if [ -n "$free" ] && [ "$free" -lt $((need + 1024)) ]; then
        echo "Not enough space for a backup (${free} KiB free, ~${need} KiB needed): aborting."
        exit 1
    fi
    tar czf "$BAK" -C "$RADIO" stationLogos || { rm -f "$BAK"; echo "backup failed: aborting"; exit 1; }
    echo "[*] backup: $BAK"
else
    echo "[*] backup already present: $BAK (kept)"
fi

# Enough room for the staged files? (overestimates: ignores files they replace)
need=$(du -sk "$SRC" | cut -f1)
free=$(df -k "$RADIO" | tail -n 1 | awk '{print $4}')
if [ -n "$free" ] && [ "$free" -lt $((need + 1024)) ]; then
    echo "Not enough space for the new logos (${free} KiB free, ~${need} KiB needed): aborting."
    exit 1
fi

# Copy staged files on top (adds/overwrites, never deletes).
cp -R "$SRC"/. "$LOGOS"/ || { echo "copy failed (revert.sh restores the backup)"; exit 1; }

# Normalise permissions of what we copied only.
( cd "$SRC" && find . -type d ) | while IFS= read -r d; do chmod 755 "$LOGOS/$d"; done
( cd "$SRC" && find . -type f ) | while IFS= read -r f; do chmod 644 "$LOGOS/$f"; echo "    + ${f#./}"; done

sync
echo
echo "Done."
echo "MANDATORY: turn the ignition off, wait until the NAC is fully off (ESP32 LEDs off),"
echo "then turn it back on. Never force a reboot: it can cause a boot loop."
echo "Revert: ./revert.sh"
