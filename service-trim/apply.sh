#!/bin/sh
# =====================================================================
# service-trim/apply.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Userspace only (no kernel/bootloader).
#
# Masks pure-diagnostic background loops that only feed DLT and provide
# NO user function. Verified: no hard dependents, not watchdog-supervised.
#   - top.service                         (continuous `top -b` CPU monitor)
#   - topmem.service                      (continuous `top -b` RAM monitor)
#   - ovip-sys-diskfree-statistic.service (while-true df/du loop)
#
# NOT touched here (on purpose): Spy Engineering Mode (semdaemon / sem_hmi_mon,
# recovery+watchdog supervised), diag-* (dealer/telecoding), telematics (eCall),
# and all HMI/app/connectivity services.
#
# Reversible with revert.sh. Effective immediately (+ persists reboot).
#
# NOTE on this old systemd (Linux 3.10, ~2014):
#   * `systemctl --now` is not supported  -> we `systemctl stop` separately.
#   * `systemctl mask` fails with "File exists" for these units: their real
#     unit file lives in /etc/systemd/system, so systemd cannot drop its
#     /dev/null symlink there. We mask by hand instead: move the real file
#     aside as <unit>.trim-bak (revertable), then ln -sf /dev/null in place.
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

SVCS="top.service topmem.service ovip-sys-diskfree-statistic.service"
# Optional (uncomment if you are sure no audio feature uses the level monitor):
# SVCS="$SVCS ovip-core-audio-pulse-monitor.service"

echo "[*] remount rootfs rw"
mount -o remount,rw / || { echo "remount rw failed"; exit 1; }

for s in $SVCS; do
    unit="/etc/systemd/system/$s"

    # 1) stop it now (old systemd has no 'mask --now')
    systemctl stop "$s" 2>/dev/null || true

    # 2) mask it so it stays off across reboots
    if [ -e "$unit" ] && [ ! -L "$unit" ]; then
        mv -f "$unit" "$unit.trim-bak" && echo "    backed up $s -> $unit.trim-bak"
    fi
    if ln -sf /dev/null "$unit"; then
        echo "masked  $s"
    else
        echo "skip/err $s"
    fi
done

systemctl daemon-reload 2>/dev/null || true

mount -o remount,ro / 2>/dev/null || echo "    (left rw; harmless)"
echo
echo "Done. Masked services are stopped now and will stay off across reboots."
echo "Revert: ./revert.sh"
