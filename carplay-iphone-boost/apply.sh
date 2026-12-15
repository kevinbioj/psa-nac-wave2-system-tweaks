#!/bin/sh
# =====================================================================
# carplay-iphone-boost/apply.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Userspace only (no kernel/bootloader).
#
# Adds ONE new udev rule (no vendor file is modified): when an Apple
# iPhone/iPad/iPod is present or plugged in WHILE THE NAC IS BOOTING, ask
# the NAC's own boot manager (LUC) for its stock "sk-boost-carplay" profile.
# That profile starts usbmgr, mms, the CarPlay daemon (oip-pi-dipo) and the
# CarPlay app right away, with a CPU boost for 20 s.
#
# Once boot is over (/run/luc_startup_finished), the rule does nothing.
# Idempotent. Revert: revert.sh
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

RULE=/etc/udev/rules.d/61-nac-mods-carplay-iphone-boost.rules
CFG=/etc/systemd/system/cgroups/config/sk-boost-carplay
UNIT=/etc/systemd/system/luc@.service

[ -f "$CFG" ]  || { echo "$CFG not found (unsupported firmware?)"; exit 1; }
[ -f "$UNIT" ] || { echo "$UNIT not found (unsupported firmware?)"; exit 1; }
if [ -f "$RULE" ]; then echo "Already applied, nothing to do."; exit 0; fi

echo "[*] remount rootfs rw"
mount -o remount,rw / || { echo "remount rw failed"; exit 1; }

cat > "$RULE" <<'EOF'
# nac-mods: carplay-iphone-boost
# Apple mobile device (05ac:12xx = iPhone/iPad/iPod, incl. modern 12a8)
# seen during boot -> start + boost the CarPlay chain via the stock LUC
# profile "sk-boost-carplay". Does nothing once boot has finished.
ACTION!="add", GOTO="nac_mods_cp_boost_end"
TEST=="/run/luc_startup_finished", GOTO="nac_mods_cp_boost_end"
SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="05ac", ATTR{idProduct}=="12[0-9a-f][0-9a-f]", RUN+="/usr/bin/systemctl --no-block start luc@sk-boost-carplay.service"
LABEL="nac_mods_cp_boost_end"
EOF
chmod 644 "$RULE"
echo "[*] wrote $RULE"

udevadm control --reload-rules 2>/dev/null || true

mount -o remount,ro / 2>/dev/null || echo "    (left rw; harmless)"
echo
echo "Done. Takes effect at the next boot."
echo "MANDATORY: turn the ignition off, wait until the NAC is fully off (ESP32 LEDs off),"
echo "then turn it back on. Never force a reboot: it can cause a boot loop."
echo "Revert: ./revert.sh"
