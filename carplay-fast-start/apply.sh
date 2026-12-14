#!/bin/sh
# =====================================================================
# carplay-fast-start/apply.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Userspace only (no kernel/bootloader).
#
# /usr/sbin/atb_up.sh (brings up the CarPlay USB network interface) starts
# with a blind `/bin/sleep 20`. This script replaces that single line, in
# place, with an adaptive wait: continue as soon as the interface is
# queryable, capped at 8 s, plus a 1 s settle margin.
# Nothing else in the file is changed.
#
# Backup: /usr/sbin/atb_up.sh.orig (written once). Idempotent.
# Revert: revert.sh
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

F=/usr/sbin/atb_up.sh
MARK="nac-mods: carplay-fast-start"
SLEEP_RE='^[[:space:]]*/bin/sleep[[:space:]]+20[[:space:]]*;?[[:space:]]*$'

[ -f "$F" ] || { echo "$F not found (unsupported firmware?)"; exit 1; }

if grep -q "$MARK" "$F" || grep -q 'adaptive wait (was: /bin/sleep 20)' "$F"; then
    echo "Already patched, nothing to do."
    exit 0
fi

n=$(grep -Ec "$SLEEP_RE" "$F")
if [ "$n" != "1" ]; then
    echo "Expected exactly one '/bin/sleep 20' line in $F, found $n."
    echo "Unsupported firmware or already modified: aborting, nothing changed."
    exit 1
fi

echo "[*] remount rootfs rw"
mount -o remount,rw / || { echo "remount rw failed"; exit 1; }

[ -f "$F.orig" ] || cp -a "$F" "$F.orig" || { echo "backup failed"; exit 1; }
echo "[*] backup: $F.orig"

# Rebuild the file line by line, swapping only the sleep line.
TMP="$F.new"
: > "$TMP"
while IFS= read -r line || [ -n "$line" ]; do
    if printf '%s\n' "$line" | grep -Eq "$SLEEP_RE"; then
        cat >> "$TMP" <<'EOF'
# --- nac-mods: carplay-fast-start (was: /bin/sleep 20) ---
i=0
while [ $i -lt 8 ]; do
	/sbin/ifconfig "$1" >/dev/null 2>&1 && break
	/bin/sleep 1
	i=$((i+1))
done
/bin/sleep 1
# --- end nac-mods ---
EOF
    else
        printf '%s\n' "$line" >> "$TMP"
    fi
done < "$F"

chmod 755 "$TMP" && mv -f "$TMP" "$F" || { echo "write failed; original kept in $F.orig"; exit 1; }
echo "[*] patched $F"

mount -o remount,ro / 2>/dev/null || echo "    (left rw; harmless)"
echo
echo "Done. Takes effect on the next iPhone connection (no reboot needed)."
echo "Revert: ./revert.sh"
