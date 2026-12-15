#!/bin/sh
# service-trim/revert.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Undoes apply.sh.
#
# Mirrors the hand-rolled mask done by apply.sh on this old systemd:
#   * remove our /dev/null mask symlink in /etc/systemd/system
#   * restore the real unit file we moved aside as <unit>.trim-bak
#   * `systemctl unmask` as a fallback for any unit masked the normal way
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

SVCS="top.service topmem.service ovip-sys-diskfree-statistic.service ovip-core-audio-pulse-monitor.service"

mount -o remount,rw / || { echo "remount rw failed"; exit 1; }

for s in $SVCS; do
    unit="/etc/systemd/system/$s"

    # remove the /dev/null mask link we created
    if [ -L "$unit" ] && [ "$(readlink "$unit")" = "/dev/null" ]; then
        rm -f "$unit" && echo "    $s: removed mask link"
    fi
    # restore the real unit file if we backed one up
    if [ -e "$unit.trim-bak" ]; then
        mv -f "$unit.trim-bak" "$unit" && echo "    $s: restored unit from .trim-bak"
    fi
    # belt-and-braces for anything masked the standard way
    systemctl unmask "$s" 2>/dev/null && echo "unmasked $s" || echo "skip $s"
done

systemctl daemon-reload 2>/dev/null || true

# start the ones that are installed to a target
systemctl start top.service topmem.service ovip-sys-diskfree-statistic.service 2>/dev/null || true

left=$(ls /etc/systemd/system/*.trim-bak 2>/dev/null)
[ -n "$left" ] && echo "WARNING: leftovers not restored: $left"

mount -o remount,ro / 2>/dev/null || true
echo "Done."
echo "MANDATORY: turn the ignition off, wait until the NAC is fully off (ESP32 LEDs off),"
echo "then turn it back on. Never force a reboot: it can cause a boot loop."
