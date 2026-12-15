#!/bin/bash
# Run on your Mac: sends assets/stationLogos to the NAC and installs it with apply.sh.
# Needs NAC_IP set (see ../tools/nac). Then power-cycle the NAC (see README).
# Usage: ./push_and_apply.sh
set -euo pipefail
cd "$(dirname "$0")"
NAC=../tools/nac
SRC=assets

[ -n "${NAC_IP:-}" ] || { echo "Set NAC_IP first (export NAC_IP=192.168.x.y)"; exit 1; }
[ -f "$SRC/stationLogos/PI_Code_List.csv" ] || { echo "Missing $SRC/stationLogos/PI_Code_List.csv"; exit 1; }

echo "[*] sending $(find "$SRC/stationLogos" -type f ! -name '.DS_Store' | wc -l | tr -d ' ') files"
COPYFILE_DISABLE=1 tar czf - --exclude .DS_Store -C "$SRC" stationLogos \
  | "$NAC" 'rm -rf /tmp/stationLogos && tar xzf - -C /tmp && echo "    received: $(find /tmp/stationLogos -type f | wc -l) files"'

echo "[*] installing"
"$NAC" run ./apply.sh /tmp/stationLogos
"$NAC" 'rm -rf /tmp/stationLogos'
echo "[*] done. Now power-cycle the NAC as shown above (ignition off, ESP32 LEDs off, ignition on)."
