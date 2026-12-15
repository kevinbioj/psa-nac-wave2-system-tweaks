#!/bin/sh
# =====================================================================
# carplay-boot-priority/apply.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Userspace only (no kernel/bootloader).
#
# At boot, staged-boot.sh starts the HMI apps one after another and
# CarPlay comes 12th. This script moves the CarPlay line up so it starts
# right after media + firewall (which the CarPlay daemon requires).
# Starting CarPlayApplication also starts the CarPlay daemon
# (oip-pi-dipo). The lines are only reordered: none is added or removed.
#
# Backup: staged-boot.sh.orig (written once). Idempotent.
# Effective at next boot. Revert: revert.sh
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

F=/etc/systemd/system/cgroups/staged-boot.sh
MARK="# nac-mods: carplay-boot-priority"
CP_RE='^[[:space:]]*start_service ovip-sys-conn-carplayapplication\.service[[:space:]]*$'
AFTER_RE='^[[:space:]]*start_service oip-pi-dynamicfirewall\.service[[:space:]]*$'

[ -f "$F" ] || { echo "$F not found (unsupported firmware?)"; exit 1; }
if grep -q "$MARK" "$F"; then echo "Already applied, nothing to do."; exit 0; fi

for re in "$CP_RE" "$AFTER_RE"; do
    n=$(grep -Ec "$re" "$F")
    [ "$n" = "1" ] || { echo "Unexpected content in $F (pattern found $n times): aborting, nothing changed."; exit 1; }
done
# The CarPlay line must currently come AFTER the firewall line.
cp_ln=$(grep -En "$CP_RE" "$F" | cut -d: -f1)
fw_ln=$(grep -En "$AFTER_RE" "$F" | cut -d: -f1)
[ "$cp_ln" -gt "$fw_ln" ] || { echo "CarPlay already starts before the firewall: nothing to do."; exit 0; }

echo "[*] remount rootfs rw"
mount -o remount,rw / || { echo "remount rw failed"; exit 1; }
[ -f "$F.orig" ] || cp -a "$F" "$F.orig" || { echo "backup failed"; exit 1; }
echo "[*] backup: $F.orig"

TMP="$F.new"
: > "$TMP"
while IFS= read -r line || [ -n "$line" ]; do
    if printf '%s\n' "$line" | grep -Eq "$CP_RE"; then
        continue                                   # drop it from its old place
    fi
    printf '%s\n' "$line" >> "$TMP"
    if printf '%s\n' "$line" | grep -Eq "$AFTER_RE"; then
        printf '\t\t%s\n' "$MARK" >> "$TMP"
        printf '\t\tstart_service ovip-sys-conn-carplayapplication.service\n' >> "$TMP"
    fi
done < "$F"

sh -n "$TMP" || { rm -f "$TMP"; echo "syntax check failed: nothing changed"; exit 1; }
cat "$TMP" > "$F" && rm -f "$TMP"           # keep owner/permissions of $F
echo "[*] patched $F"

mount -o remount,ro / 2>/dev/null || echo "    (left rw; harmless)"
echo
echo "Done. Takes effect at the next boot."
echo "Revert: ./revert.sh"
