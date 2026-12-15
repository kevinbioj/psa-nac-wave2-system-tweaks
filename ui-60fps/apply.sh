#!/bin/sh
# =====================================================================
# ui-60fps/apply.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Userspace only (no kernel/bootloader).
#
# The HMI compositor is capped at 30 fps by
# /usr/bin/ovip-sys-framerate-reduction.sh, whose default refresh interval
# is 2 (60/2 = 30 fps). This changes ONLY that default to 1 (60 fps).
# The firmware's own reductions are kept:
#   - during start-up  -> 30 fps
#   - reversing camera -> 30 fps
#   - voice recognition -> 10 fps
# Applied immediately (no reboot) and kept across reboots.
#
# Backup: ovip-sys-framerate-reduction.sh.orig (written once). Idempotent.
# Revert: revert.sh
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

F=/usr/bin/ovip-sys-framerate-reduction.sh
MARK="nac-mods: ui-60fps"
FUNC_RE='^calculate_refresh_interval\(\)[[:space:]]*\{'
DEF_RE='^[[:space:]]*newFramerate="2"[[:space:]]*$'

[ -f "$F" ] || { echo "$F not found (unsupported firmware?)"; exit 1; }
if grep -q "$MARK" "$F"; then
    echo "Already applied."
else
    grep -Eq "$FUNC_RE" "$F" || { echo "Unexpected content in $F: aborting, nothing changed."; exit 1; }

    echo "[*] remount rootfs rw"
    mount -o remount,rw / || { echo "remount rw failed"; exit 1; }
    [ -f "$F.orig" ] || cp -a "$F" "$F.orig" || { echo "backup failed"; exit 1; }
    echo "[*] backup: $F.orig"

    # Replace the FIRST newFramerate="2" inside calculate_refresh_interval
    # (the default); the start-up / RVC ones below it stay untouched.
    TMP="$F.new"; : > "$TMP"; infunc=0; done=0
    while IFS= read -r line || [ -n "$line" ]; do
        if printf '%s\n' "$line" | grep -Eq "$FUNC_RE"; then infunc=1; fi
        if [ $infunc = 1 ] && [ $done = 0 ] && printf '%s\n' "$line" | grep -Eq "$DEF_RE"; then
            printf '  newFramerate="1"  # %s (was "2" = 30 fps)\n' "$MARK" >> "$TMP"
            done=1
            continue
        fi
        printf '%s\n' "$line" >> "$TMP"
    done < "$F"

    if [ $done != 1 ] || ! sh -n "$TMP"; then
        rm -f "$TMP"; mount -o remount,ro / 2>/dev/null
        echo "Default line not found or syntax error: aborting, nothing changed."; exit 1
    fi
    cat "$TMP" > "$F" && rm -f "$TMP"        # keep owner/permissions
    echo "[*] patched $F"
    mount -o remount,ro / 2>/dev/null || echo "    (left rw; harmless)"
fi

# Apply now: recompute the rate (keeps any active reduction: speech, RVC...)
if sh "$F" nac-mods end >/dev/null 2>&1; then
    r=$(cat /run/framerate-reduction.txt 2>/dev/null | tr '\n' ' ')
    echo "[*] frame rate recomputed now: ${r:+reduced for: $r}${r:-60 fps}"
fi

echo
echo "Done. Revert: ./revert.sh"
echo "MANDATORY: turn the ignition off, wait until the NAC is fully off (ESP32 LEDs off),"
echo "then turn it back on. Never force a reboot: it can cause a boot loop."
