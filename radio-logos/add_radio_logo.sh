#!/bin/bash
# =====================================================================
# radio-logos/add_radio_logo.sh  -  stage radio-station logos (NAC Wave 2)
# Runs on your Mac (uses sips, built into macOS). Produces a ready-to-copy tree + CSV additions.
# It does NOT touch the head unit; you copy the staging tree on-device
# afterwards and install it with apply.sh (see README.md).
#
# Usage:
#   ./add_radio_logo.sh <CC> <PI> <source-image> ["Label"]
#     CC   = country, 2-letter (FR) or 3-letter (FRA)
#     PI   = RDS PI code, 4 hex chars (e.g. F210). Case-insensitive.
#     src  = any image file (png/jpg/...), will be converted to 256x256 PNG
#     Label= optional text for the CSV "Logo (.png)" column
#
# Example:
#   ./add_radio_logo.sh FR F210 ~/Downloads/radio_nova.png "FR_F210_NOVA"
# =====================================================================
set -euo pipefail

STAGE="$(cd "$(dirname "$0")" && pwd)/logo-staging"
RADIO="$STAGE/media/datastore/radio"
CSV_ADD="$STAGE/csv_additions.csv"          # lines to merge into PI_Code_List.csv
LOGOS="$RADIO/stationLogos"

# ---- CC2 -> CC3 map (countries present in the firmware) ----
cc3_of() { case "$(echo "$1" | tr a-z A-Z)" in
  AL|ALB) echo ALB;; AD|AND) echo AND;; AT|AUT) echo AUT;; BE|BEL) echo BEL;;
  BG|BGR) echo BGR;; BA|BIH) echo BIH;; BY|BLR) echo BLR;; CH|CHE) echo CHE;;
  CY|CYP) echo CYP;; CZ|CZE) echo CZE;; DE|DEU) echo DEU;; DK|DNK) echo DNK;;
  ES|ESP) echo ESP;; EE|EST) echo EST;; FI|FIN) echo FIN;; FR|FRA) echo FRA;;
  GB|GBR) echo GBR;; GR|GRC) echo GRC;; HR|HRV) echo HRV;; HU|HUN) echo HUN;;
  IE|IRL) echo IRL;; IS|ISL) echo ISL;; IT|ITA) echo ITA;; LT|LTU) echo LTU;;
  LU|LUX) echo LUX;; LV|LVA) echo LVA;; MA|MAR) echo MAR;; MD|MDA) echo MDA;;
  MK|MKD) echo MKD;; ME|MNE) echo MNE;; NL|NLD) echo NLD;; NO|NOR) echo NOR;;
  PL|POL) echo POL;; PT|PRT) echo PRT;; RO|ROU) echo ROU;; RU|RUS) echo RUS;;
  RS|SRB) echo SRB;; SK|SVK) echo SVK;; SI|SVN) echo SVN;; SE|SWE) echo SWE;;
  TN|TUN) echo TUN;; TR|TUR) echo TUR;; UA|UKR) echo UKR;;
  *) echo "";; esac; }

[ $# -ge 3 ] || { echo "usage: $0 <CC> <PI> <source-image> [\"Label\"]"; exit 2; }
CC2="$(echo "$1" | tr a-z A-Z)"; PI="$(echo "$2" | tr a-z A-Z)"; SRC="$3"
LABEL="${4:-${CC2}_${PI}}"
CC3="$(cc3_of "$CC2")"
[ -n "$CC3" ] || { echo "Unknown country '$1' (add it to cc3_of)"; exit 2; }
[ -f "$SRC" ] || { echo "Source image not found: $SRC"; exit 2; }
echo "$PI" | grep -Eq '^[0-9A-F]{4}$' || { echo "PI must be 4 hex chars (got '$PI')"; exit 2; }

mkdir -p "$LOGOS/$CC3"
OUT="$LOGOS/$CC3/$PI.png"

# Convert to 256x256 PNG with sips (ships with macOS).
# NOTE: factory logos are 8-bit RGB (no alpha). Prefer an RGB (non-transparent)
# source; if your source has transparency, put it on a background first.
cp "$SRC" "$OUT.tmp.$$"
sips -s format png -z 256 256 "$OUT.tmp.$$" --out "$OUT" >/dev/null
rm -f "$OUT.tmp.$$"
echo "staged image -> $OUT  ($(sips -g pixelWidth -g pixelHeight "$OUT" | tail -2 | tr '\n' ' '))"

# Record a CSV addition (CRLF, matching the file). ID is assigned at merge time.
printf '%s,%s,%s\r\n' "$CC2" "$PI" "$LABEL" >> "$CSV_ADD"
echo "recorded CSV addition: ,$CC2,$PI,$LABEL  (-> $CSV_ADD)"
