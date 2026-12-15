#!/bin/sh
# =====================================================================
# carplay-iphone-boost/revert.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Removes the udev rule added by apply.sh.
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

RULE=/etc/udev/rules.d/61-nac-mods-carplay-iphone-boost.rules
[ -f "$RULE" ] || { echo "Rule not installed: nothing to revert."; exit 0; }
grep -q 'nac-mods: carplay-iphone-boost' "$RULE" || { echo "$RULE is not ours: left untouched."; exit 1; }

mount -o remount,rw / || { echo "remount rw failed"; exit 1; }
rm -f "$RULE" && echo "removed $RULE"
udevadm control --reload-rules 2>/dev/null || true
mount -o remount,ro / 2>/dev/null || true
echo "Done."
echo "MANDATORY: turn the ignition off, wait until the NAC is fully off (ESP32 LEDs off),"
echo "then turn it back on. Never force a reboot: it can cause a boot loop."
