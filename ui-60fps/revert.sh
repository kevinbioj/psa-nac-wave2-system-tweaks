#!/bin/sh
# =====================================================================
# ui-60fps/revert.sh
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
# RUN ON THE HEAD UNIT, AS ROOT. Restores the stock 30 fps default,
# immediately and for the next boots.
# =====================================================================
set -u
[ "$(id -u)" = "0" ] || { echo "Must run as root"; exit 1; }

F=/usr/bin/ovip-sys-framerate-reduction.sh
[ -f "$F.orig" ] || { echo "No backup at $F.orig: nothing to revert."; exit 1; }

mount -o remount,rw / || { echo "remount rw failed"; exit 1; }
cat "$F.orig" > "$F" && echo "restored $F from $F.orig"
mount -o remount,ro / 2>/dev/null || true

sh "$F" nac-mods end >/dev/null 2>&1 && echo "frame rate recomputed now (stock: 30 fps)"
echo "Done."
