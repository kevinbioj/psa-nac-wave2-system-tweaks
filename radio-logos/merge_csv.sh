#!/bin/bash
# Merge staged CSV additions into a copy of the factory PI_Code_List.csv,
# assigning continuing IDs and keeping CRLF line endings.
# Usage: ./merge_csv.sh <original PI_Code_List.csv>
# Output: logo-staging/media/datastore/radio/stationLogos/PI_Code_List.csv (merged)
set -euo pipefail
ORIG="${1:?usage: merge_csv.sh <factory PI_Code_List.csv>}"
STAGE="$(cd "$(dirname "$0")" && pwd)/logo-staging"
ADD="$STAGE/csv_additions.csv"
OUTDIR="$STAGE/media/datastore/radio/stationLogos"
OUT="$OUTDIR/PI_Code_List.csv"
mkdir -p "$OUTDIR"
cp "$ORIG" "$OUT"
# highest existing numeric ID (first column)
last=$(awk -F',' 'NR>1 && $1 ~ /^[0-9]+$/ {if($1>m)m=$1} END{print m+0}' "$OUT")
[ -f "$ADD" ] || { echo "no additions at $ADD"; exit 0; }
# append, numbering from last+1, preserving CRLF
while IFS= read -r line || [ -n "$line" ]; do
  line="${line%$'\r'}"; [ -z "$line" ] && continue
  last=$((last+1))
  printf '%s,%s\r\n' "$last" "$line" >> "$OUT"
done < "$ADD"
echo "merged -> $OUT  (new highest ID = $last)"
