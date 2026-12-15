#!/bin/sh
# =====================================================================
# logging-reduction/apply.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Userspace only (no kernel/bootloader).
#
# Safe, reversible logging reductions:
#   A) /etc/mms.conf (+ /var/lib/mms/mms.conf if present, read first by MMS)
#      verbose_level -> warn   (media server spam)
#   B) /etc/dlt.conf   disable offline trace + lower daemon internal level
#
# Backups are written as *.orig (once). Re-runnable (idempotent).
# Revert with revert.sh. Effective after reboot (or service restart).
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

# MMS reads /var/lib/mms/mms.conf FIRST and only falls back to /etc/mms.conf,
# so both are handled (the /var one only if it exists).
MMS_FILES="/etc/mms.conf /var/lib/mms/mms.conf"
DLT=/etc/dlt.conf

echo "[*] remount rootfs rw"
mount -o remount,rw / || { echo "remount rw failed"; exit 1; }

backup() { [ -f "$1.orig" ] || cp -a "$1" "$1.orig"; }

# ---- A) MMS media server verbosity ----
for MMS in $MMS_FILES; do
    [ -f "$MMS" ] || { echo "[A] $MMS: not present (skipped)"; continue; }
    if grep -q '^verbose_level=warn' "$MMS"; then
        echo "[A] $MMS: already warn (skipped)"
        continue
    fi
    backup "$MMS"
    if grep -q '^verbose_level=' "$MMS"; then
        sed 's/^verbose_level=.*/verbose_level=warn/' "$MMS" > "$MMS.new"
    else
        # key absent: MMS would use its built-in default (debug), so add it
        { cat "$MMS"; printf '\nverbose_level=warn\n'; } > "$MMS.new"
    fi
    cat "$MMS.new" > "$MMS" && rm -f "$MMS.new"   # keep owner/permissions
    echo "[A] $MMS: verbose_level -> warn"
done

# ---- B) DLT offline trace off + internal level down ----
if grep -q '^OfflineTraceDirectory = /tmp/dltoffline' "$DLT" 2>/dev/null; then
    backup "$DLT"
    sed -e 's|^OfflineTraceDirectory = /tmp/dltoffline|#OfflineTraceDirectory = /tmp/dltoffline  # disabled (perf)|' \
        -e 's/^LoggingLevel = 6/LoggingLevel = 3/' "$DLT" > "$DLT.new" && mv "$DLT.new" "$DLT"
    echo "[B] $DLT: offline trace OFF, internal LoggingLevel 6->3"
else
    echo "[B] $DLT: already changed or pattern absent (skipped)"
fi

echo "[*] remount rootfs ro (best effort)"
mount -o remount,ro / 2>/dev/null || echo "    (left rw; harmless)"

echo
echo "Done. Reboot the unit to apply (or: systemctl restart mms dlt-daemon)."
echo "Backups: <file>.orig next to each changed file"
